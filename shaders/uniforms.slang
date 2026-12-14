/*
    Everything the CPU sends each frame. These structs mirror the
    *_Gpu structs on the Odin side field for field, so any change here
    has to be made there too. The constant buffer uses std140 layout:
    a float3 or int3 starts on a 16 byte boundary, which is why the
    small fields are packed right after them and padding fills the rest.
*/

static const uint KIND_SPHERE = 0;
static const uint KIND_BOX = 1;
static const uint KIND_TORUS = 2;
static const uint KIND_CAPSULE = 3;
static const uint KIND_CYLINDER = 4;

static const uint OP_ADD = 0;
static const uint OP_SUBTRACT = 1;
static const uint OP_INTERSECT = 2;
static const uint OP_PAINT = 3;

static const uint DISP_NONE = 0;
static const uint DISP_HEIGHT = 1;
static const uint DISP_VOLUME = 2;

static const uint NOISE_COPY = 0;
static const uint NOISE_EDIT = 1;
static const uint NOISE_WORLD = 2;

/*
    An edit has one seed for everything random about it. Each use
    adds its own offset, so the patterns don't repeat each other.
    The hash mixes the seed well, so neighboring seeds are as
    different as any two.
*/
static const uint SEED_COLOR = 0; // and +1 for the hue
static const uint SEED_BUMP = 2;
static const uint SEED_DISP = 3;
static const uint SEED_REPEAT = 4; // and up to +4, one per random thing about a copy
static const uint SEED_PAINT = 9;

/*
    Params meaning per kind:
      sphere:   x = radius
      box:      xyz = half extents
      torus:    x = major radius, y = minor radius
      capsule:  x = half height, y = radius (vertical)
      cylinder: x = half height, y = radius (vertical)

    `bound_half` is a box around the origin, in local space, that holds
    one copy of the edit with its displacement.

    The paint fields only matter for paint edits. `paint_lo` and
    `paint_hi` are the normal's y where the slope fades from not
    painted to painted, see `paint_weight`.
*/
struct Edit_Gpu
{
    float3 pos;
    uint kind;
    float4 params;
    float4 rot; // quaternion, xyz imaginary, w real
    float3 color;
    uint op;
    float3 bound_half;
    float k;
    float color_blend;
    float color_noise;
    float color_noise_scale;
    float color_hue;
    float normal_noise;
    float normal_noise_scale;
    uint noise_space;
    uint seed;
    uint disp_kind;
    float disp_amount;
    float disp_scale;
    float disp_gain;
    int disp_octaves;
    float disp_falloff;
    float disp_step;
    float rep_jitter;
    int3 rep_count;
    float rep_density;
    float3 rep_spacing;
    float rep_offset;
    float rep_clump;
    float paint_lo;
    float paint_hi;
    float paint_breakup;
    float paint_breakup_scale;
    float paint_bump;
    uint paint_steep;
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
    float shadow_lod;
    int shadow_steps;
    float shadow_k;
    float normal_eps;
    float lod_pixels;
    int normal_octaves;
    float _pad0;
    float _pad1;
    float _pad2;
};

static const uint MAX_EDITS = 16;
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
    Light_Gpu lights[MAX_LIGHTS];
};

// SDL3's GPU API pushes uniforms to descriptor set 3, slot 0.
[[vk::binding(0, 3)]]
ConstantBuffer<Uniforms> u;
