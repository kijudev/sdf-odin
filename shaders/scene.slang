import common;
import edit;
import noise;
import uniforms;

struct Surface
{
    float dist;
    float3 color;

    // 0 = primitive, 1 = terrain. Used to pick the color in `fragment_main`.
    float terrain_weight;

    // How much of the terrain's detailed normal to use. Apart from `terrain_weight`, so a
    // cut into terrain can keep its colors but take the cut's normal.
    float terrain_normal_weight;

    // The patch that makes up most of the terrain here, its normal and colors are used.
    uint terrain_patch;
};

// Turns the hue by rotating the color around the gray axis, which keeps its brightness
// roughly the same. `angle` is in radians.
float3 hue_rotate(float3 c, float angle)
{
    const float3 k = float3(0.57735, 0.57735, 0.57735);
    float cs = cos(angle);
    return c * cs + cross(k, c) * sin(angle) + k * dot(k, c) * (1.0 - cs);
}

// The edit's color darkened and hue shifted by noise, in local space so it moves with the
// edit. Only shading reads colors, so the march never pays for the noise.
float3 edit_color(float3 p, Edit_Gpu e, float pixel)
{
    if (e.color_noise <= 0.0 && e.color_hue <= 0.0)
        return e.color;

    float3 q = to_local(p, e.pos, e.rot) * e.color_noise_scale;
    float octaves = log2(1.0 / (e.color_noise_scale * pixel));

    // The offset gives the hue its own pattern, apart from the darkening.
    float shade = fbm3(q, octaves);
    float hue = fbm3(q + 31.7, octaves);

    float3 c = hue_rotate(e.color, (hue - 0.5) * e.color_hue * 6.2831853);
    return saturate(c) * lerp(1.0 - e.color_noise, 1.0, shade);
}

// Applies the edits in order. `pixel` is the world size of a pixel at `p`, for the
// terrain's level of detail.
Surface scene(float3 p, float pixel)
{
    Surface s = { 1e10, float3(0.0), 0.0, 0.0, 0 };

    for (uint i = 0; i < u.edit_count; i++)
    {
        Edit_Gpu e = u.edits[i];

        float bound = edit_bound(p, e);
        bool far = bound > bound_margin(e.k);

        // Cutting where nothing reaches changes nothing.
        if (far && e.op == OP_SUBTRACT)
            continue;

        float d = far ? bound : edit_distance(p, e, pixel);

        // `r.y` is how much of the edit is in the surface.
        float2 r;
        switch (e.op)
        {
        case OP_SUBTRACT:
            r = smax(s.dist, -d, e.k);
            break;
        case OP_INTERSECT:
            r = smax(s.dist, d, e.k);
            break;
        default:
            r = smin(s.dist, d, e.k);
            break;
        }

        // A cut is never terrain, it only keeps the terrain's colors as far as
        // `color_blend` lets it.
        float terrain = e.kind == KIND_TERRAIN && e.op != OP_SUBTRACT ? 1.0 : 0.0;

        // 0 keeps the color of what was there, 1 takes the edit's. With nothing there yet
        // the edit's color is the only one.
        float paint = s.dist >= 1e10 ? r.y : r.y * e.color_blend;

        s.dist = r.x;
        s.color = lerp(s.color, edit_color(p, e, pixel), paint);
        s.terrain_weight = lerp(s.terrain_weight, terrain, terrain > 0.0 ? r.y : paint);
        s.terrain_normal_weight = lerp(s.terrain_normal_weight, terrain, r.y);
        if (terrain > 0.0 && r.y > 0.5)
            s.terrain_patch = e.patch;
    }

    return s;
}

float scene_distance(float3 p, float pixel)
{
    return scene(p, pixel).dist;
}
