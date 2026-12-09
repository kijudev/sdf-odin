// Mirrors the *_Gpu structs on the Odin side, field for field.

static const uint KIND_SPHERE = 0;
static const uint KIND_BOX = 1;
static const uint KIND_TORUS = 2;
static const uint KIND_CAPSULE = 3;
static const uint KIND_CYLINDER = 4;
static const uint KIND_TERRAIN = 5;

static const uint OP_ADD = 0;
static const uint OP_SUBTRACT = 1;
static const uint OP_INTERSECT = 2;

// Params meaning per kind:
//   sphere:   x = radius
//   box:      xyz = half extents
//   torus:    x = major radius, y = minor radius
//   capsule:  x = half height, y = radius (vertical)
//   cylinder: x = half height, y = radius (vertical)
//   terrain:  none, `patch` points into the terrain patches
struct Edit_Gpu
{
    float3 pos;
    uint kind;
    float4 params;
    float4 rot; // quaternion, xyz imaginary, w real
    float3 color;
    float bound; // radius of a sphere around `pos` that holds the whole primitive
    uint op;
    float k;
    uint patch;
    float color_blend;
    float color_noise;
    float color_noise_scale;
    float color_hue;
    float _pad0;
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

// The bounding box is in local space.
struct Terrain_Patch_Gpu
{
    float3 pos;
    float scale;
    float4 rot;
    float3 bound_center;
    float gain;
    float3 bound_half;
    float falloff;
    float height;
    float depth;
    int octaves;
    int normal_octaves;
    float3 grass;
    float rock_slope;
    float3 rock;
    float snow_height;
    float3 snow;
    uint seed;
    float lod_pixels;
    float _pad0;
    float _pad1;
    float _pad2;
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

static const uint MAX_EDITS = 16;
static const uint MAX_TERRAIN_PATCHES = 16;
static const uint MAX_LIGHTS = 8;

struct Uniforms
{
    float2 resolution;
    float time;
    uint edit_count;
    Camera_Gpu camera;
    Sky_Gpu sky;
    March_Gpu march;
    uint light_count;
    float _pad0;
    float _pad1;
    float _pad2;
    Edit_Gpu edits[MAX_EDITS];
    Terrain_Patch_Gpu terrain_patches[MAX_TERRAIN_PATCHES];
    Light_Gpu lights[MAX_LIGHTS];
};

// SDL3's GPU API pushes uniforms to descriptor set 3, slot 0.
[[vk::binding(0, 3)]]
ConstantBuffer<Uniforms> u;
