static const uint KIND_SPHERE = 0;
static const uint KIND_BOX = 1;
static const uint KIND_TORUS = 2;
static const uint KIND_CAPSULE = 3;
static const uint KIND_CYLINDER = 4;

// Params meaning per kind:
//   sphere:   x = radius
//   box:      xyz = half extents
//   torus:    x = major radius, y = minor radius
//   capsule:  x = half height, y = radius (vertical)
//   cylinder: x = half height, y = radius (vertical)
struct Primitive_Gpu
{
    float3 pos;
    uint kind;
    float4 params;
    float4 rot; // quaternion, xyz imaginary, w real
    float3 color;
    float _pad;
};

static const uint LIGHT_DIRECTIONAL = 0;
static const uint LIGHT_POINT = 1;

struct Light_Gpu
{
    float3 pos_or_dir;
    uint kind;
    float3 color;
    float _pad;
};

struct Camera_Gpu
{
    float3 pos;
    float focal_length;
    float3 forward;
    float _pad0;
    float3 right;
    float _pad1;
    float3 up;
    float _pad2;
};

struct Terrain_Gpu
{
    float height;
    float scale;
    int octaves;
    float ground_height;
    float3 grass;
    float rock_slope;
    float3 rock;
    float detail_size;
    int detail_octaves;
    float detail_blend;
    float detail_inflate;
    float _pad;
};

struct Sky_Gpu
{
    float3 horizon;
    float fog_distance;
    float3 zenith;
    float ambient;
    float sun_sharpness;
    float glow_strength;
    float glow_sharpness;
    float _pad;
};

struct March_Gpu
{
    int max_steps;
    float max_dist;
    float surf_eps;
    float terrain_step;
    int shadow_steps;
    float shadow_k;
    float normal_eps;
    float _pad;
};

static const uint MAX_PRIMITIVES = 32;
static const uint MAX_LIGHTS = 8;

struct Uniforms
{
    float2 resolution;
    float time;
    float smooth_k;
    Camera_Gpu camera;
    Terrain_Gpu terrain;
    Sky_Gpu sky;
    March_Gpu march;
    uint primitive_count;
    uint light_count;
    float2 _pad;
    Primitive_Gpu primitives[MAX_PRIMITIVES];
    Light_Gpu lights[MAX_LIGHTS];
};

// SDL3's GPU API pushes uniforms to descriptor set 3, slot 0.
[[vk::binding(0, 3)]]
ConstantBuffer<Uniforms> u;

struct Vertex_Output
{
    float4 pos : SV_Position;
};

// One triangle bigger than the screen. A quad would have a diagonal seam where
// pixels get shaded twice.
[shader("vertex")]
Vertex_Output vertex_main(uint vid: SV_VulkanVertexID)
{
    float2 uv = float2((vid << 1) & 2, vid & 2);
    Vertex_Output o;
    o.pos = float4(uv * 2.0 - 1.0, 0.0, 1.0);
    return o;
}

// >------------------------------------------------------------- SDF Primitives

float sdf_sphere(float3 p, float r)
{
    return length(p) - r;
}

float sdf_box(float3 p, float3 b)
{
    float3 d = abs(p) - b;
    return length(max(d, 0.0)) + min(max(d.x, max(d.y, d.z)), 0.0);
}

float sdf_torus(float3 p, float2 t)
{
    float2 q = float2(length(p.xz) - t.x, p.y);
    return length(q) - t.y;
}

float sdf_capsule(float3 p, float h, float r)
{
    p.y -= clamp(p.y, -h, h);
    return length(p) - r;
}

float sdf_cylinder(float3 p, float h, float r)
{
    float2 d = abs(float2(length(p.xz), p.y)) - float2(r, h);
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
}

float3 quat_rotate(float4 q, float3 v)
{
    float3 t = 2.0 * cross(q.xyz, v);
    return v + q.w * t + cross(q.xyz, t);
}

float sdf_primitive(float3 p, Primitive_Gpu prim)
{
    // Rotations preserve distance, so the inverse-rotated point gives an exact SDF.
    float3 q = quat_rotate(float4(-prim.rot.xyz, prim.rot.w), p - prim.pos);
    float4 a = prim.params;

    switch (prim.kind)
    {
    case KIND_SPHERE:
        return sdf_sphere(q, a.x);
    case KIND_BOX:
        return sdf_box(q, a.xyz);
    case KIND_TORUS:
        return sdf_torus(q, a.xy);
    case KIND_CAPSULE:
        return sdf_capsule(q, a.x, a.y);
    case KIND_CYLINDER:
        return sdf_cylinder(q, a.x, a.y);
    default:
        return 1e10;
    }
}

// Smooth minimum. Returns the blended distance and how much of `b` is in it, for
// blending colors.
float2 smin(float a, float b, float k)
{
    k *= 6.0;
    float h = max(k - abs(a - b), 0.0) / k;
    float m = h * h * h * 0.5;
    float s = m * k * (1.0 / 3.0);
    return a < b ? float2(a - s, m) : float2(b - s, 1.0 - m);
}

// >-------------------------------------------------------------------- Terrain

// Random value in [0, 1] for integer grid coordinates. Integer math gives the
// same result on every GPU, unlike `sin` hashes.
float hash(int2 c)
{
    uint2 q = uint2(c) * uint2(1597334673u, 3812015801u);
    uint n = (q.x ^ q.y) * 1597334673u;
    return float(n) * (1.0 / 4294967295.0);
}

float hash(int3 c)
{
    uint3 q = uint3(c) * uint3(1597334673u, 3812015801u, 2798796415u);
    uint n = (q.x ^ q.y ^ q.z) * 1597334673u;
    return float(n) * (1.0 / 4294967295.0);
}

// Smooth random value in [0, 1] - random values at grid corners, blended.
float value_noise(float2 x)
{
    float2 i = floor(x);
    float2 f = x - i;

    // Quintic curve has zero slope at cell edges, so the grid doesn't show.
    float2 w = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);

    int2 c = int2(i);
    float a = hash(c);
    float b = hash(c + int2(1, 0));
    float d = hash(c + int2(0, 1));
    float e = hash(c + int2(1, 1));

    return lerp(lerp(a, b, w.x), lerp(d, e, w.x), w.y);
}

// Rotating each octave keeps them from lining up on the same grid.
static const float2x2 OCTAVE_ROTATION = float2x2(0.8, -0.6, 0.6, 0.8);

// Low frequency heightfield noise for the large hills. Detail comes from `sdf_fbm`.
float hills(float2 p)
{
    float sum = 0.0;
    float amp = 0.5;

    for (int i = 0; i < u.terrain.octaves; i++)
    {
        sum += amp * value_noise(p);
        p = mul(OCTAVE_ROTATION, p) * 2.0;
        amp *= 0.5;
    }

    return sum;
}

float terrain_height(float2 xz)
{
    Terrain_Gpu tr = u.terrain;
    return tr.ground_height + tr.height * hills(xz * tr.scale);
}

float smax(float a, float b, float k)
{
    return -smin(-a, -b, k).x;
}

float sdf_base(float3 p)
{
    float3 fi = floor(p);
    float3 f = p - fi;
    int3 i = int3(fi);

    float d = 1e10;

    for (int k = 0; k < 8; k++)
    {
        // All permutations of the 8 corners of the cube.
        int3 c = int3(k & 1, (k >> 1) & 1, (k >> 2) & 1);
        d = min(d, length(f - float3(c)) - 0.5 * hash(i + c));
    }

    return d;
}

// A rotation times 2.
static const float3x3 FBM_ROTATION = float3x3(0.00, 1.60, 1.20, -1.60, 0.72, -0.96, -1.20, -0.96, 1.28);

float sdf_fbm(float3 p, float d)
{
    Terrain_Gpu t = u.terrain;
    float s = 1.0;

    for (int i = 0; i < t.detail_octaves; i++)
    {
        float n = s * sdf_base(p);
        n = smax(n, d - t.detail_inflate * s, t.detail_blend * s);
        d = smin(n, d, t.detail_blend * s).x;
        p = mul(FBM_ROTATION, p);
        s *= 0.5;
    }

    return d;
}

float sdf_terrain(float3 p)
{
    // Height above the hills is not a true distance - on a slope the surface is
    // closer to the side than straight down - so it is scaled down to stay safe.
    float base = (p.y - terrain_height(p.xz)) * u.march.terrain_step;

    float s = u.terrain.detail_size;
    return s * sdf_fbm(p / s, base / s);
}

// Grass on flat ground, rock on steep slopes and overhangs.
float3 terrain_color(float3 n)
{
    Terrain_Gpu tr = u.terrain;

    // `n.y` is 1 on flat ground and goes to 0 as it gets steeper.
    float rock = 1.0 - smoothstep(tr.rock_slope - 0.1, tr.rock_slope + 0.1, n.y);
    return lerp(tr.grass, tr.rock, rock);
}

// >---------------------------------------------------------------------- Scene

struct Surface
{
    float dist;
    float3 color;

    // 0 = primitive, 1 = terrain. Used to pick the color in `fragment_main`.
    float terrain_weight;
};

Surface scene(float3 p)
{
    Surface s = { 1e10, float3(0.0), 0.0 };

    for (uint i = 0; i < u.primitive_count; i++)
    {
        Primitive_Gpu prim = u.primitives[i];

        float2 r = smin(s.dist, sdf_primitive(p, prim), u.smooth_k);
        s.dist = r.x;
        s.color = lerp(s.color, prim.color, r.y);
    }

    float2 r = smin(s.dist, sdf_terrain(p), u.smooth_k);
    s.dist = r.x;
    s.terrain_weight = r.y;

    return s;
}

float scene_distance(float3 p)
{
    return scene(p).dist;
}

// >------------------------------------------------------------------ Rendering

// Sphere tracing - step forward by the distance to the nearest surface, which is
// always safe. Returns the distance along the ray, -1 on a miss, or 0 when the
// camera starts inside a surface.
float raymarch(float3 ro, float3 rd)
{
    float t = 0.0;

    for (int i = 0; i < u.march.max_steps && t < u.march.max_dist; i++)
    {
        float d = scene_distance(ro + rd * t);

        // Far away a pixel covers more of the world, so a hit can be looser.
        if (d < u.march.surf_eps * t)
            return t;
        t += d;
    }

    return -1.0;
}

// The normal is the gradient of the distance. Tetrahedron trick: 4 samples, not 6.
// Spacing grows with distance, so far terrain doesn't shimmer.
float3 calc_normal(float3 p, float t)
{
    const float2 k = float2(1.0, -1.0);
    float e = u.march.normal_eps * max(t, 1.0);

    return normalize(k.xyy * scene_distance(p + k.xyy * e) + k.yyx * scene_distance(p + k.yyx * e) +
                     k.yxy * scene_distance(p + k.yxy * e) + k.xxx * scene_distance(p + k.xxx * e));
}

// Marches towards the light. `d / t` is roughly the angle by which the ray missed
// a surface, the closer the miss the darker the penumbra.
// Returns 0 when fully in shadow, 1 when fully lit.
float soft_shadow(float3 ro, float3 rd, float t_max)
{
    float res = 1.0;
    float t = 0.0;

    for (int i = 0; i < u.march.shadow_steps && t < t_max; i++)
    {
        float d = scene_distance(ro + rd * t);
        if (d < u.march.surf_eps)
            return 0.0;

        res = min(res, u.march.shadow_k * d / max(t, 1e-4));
        t += d;
    }

    return smoothstep(0.0, 1.0, res);
}

float3 sky_gradient(float3 dir)
{
    // sqrt makes the horizon band thin, so most of the sky is blue.
    return lerp(u.sky.horizon, u.sky.zenith, sqrt(saturate(dir.y)));
}

float3 sky_color(float3 rd)
{
    float3 col = sky_gradient(rd);

    for (uint i = 0; i < u.light_count; i++)
    {
        Light_Gpu l = u.lights[i];
        if (l.kind != LIGHT_DIRECTIONAL)
            continue;

        // 1 when looking straight at the sun. High power = small disk, low = wide glow.
        float s = saturate(dot(rd, l.pos_or_dir));
        col += l.color * (pow(s, u.sky.sun_sharpness) + u.sky.glow_strength * pow(s, u.sky.glow_sharpness));
    }

    return col;
}

float3 shade(float3 p, float3 n, float3 albedo)
{
    // Light from the sky in the direction of the normal, so shadows get a blue
    // tint. Faces pointing down get less of it.
    float3 light = u.sky.ambient * sky_gradient(n) * (0.5 + 0.5 * n.y);

    for (uint i = 0; i < u.light_count; i++)
    {
        Light_Gpu l = u.lights[i];

        float3 to_light = l.pos_or_dir;
        float light_dist = u.march.max_dist;
        float attenuation = 1.0;

        if (l.kind == LIGHT_POINT)
        {
            float3 v = l.pos_or_dir - p;
            light_dist = length(v);
            to_light = v / light_dist;
            attenuation = 1.0 / (1.0 + light_dist * light_dist);
        }

        float n_dot_l = dot(n, to_light);
        if (n_dot_l <= 0.0)
            continue;

        // Starting a bit off the surface, so the ray doesn't hit it right away.
        float shadow = soft_shadow(p + n * 0.01, to_light, light_dist);
        light += l.color * n_dot_l * attenuation * shadow;
    }

    return albedo * light;
}

[shader("fragment")]
float4 fragment_main(Vertex_Output input) : SV_Target
{
    float2 uv = (2.0 * input.pos.xy - u.resolution) / u.resolution.y;
    uv.y = -uv.y;

    Camera_Gpu cam = u.camera;
    float3 ro = cam.pos;
    float3 rd = normalize(uv.x * cam.right + uv.y * cam.up + cam.focal_length * cam.forward);

    float3 sky = sky_color(rd);
    float3 col = sky;

    float t = raymarch(ro, rd);
    if (t == 0.0)
    {
        col = float3(0.0);
    }
    else if (t > 0.0)
    {
        float3 p = ro + rd * t;
        Surface s = scene(p);
        float3 n = calc_normal(p, t);

        // Terrain color depends on the normal, so it is picked here and not in `scene`.
        float3 albedo = lerp(s.color, terrain_color(n), s.terrain_weight);
        col = shade(p, n, albedo);

        // Fog hides ~63% of the surface color at `fog_distance`.
        float fog = t / u.sky.fog_distance;
        col = lerp(col, sky, 1.0 - exp(-fog * fog));
    }

    col = pow(col, 1.0 / 2.2);
    return float4(col, 1.0);
}
