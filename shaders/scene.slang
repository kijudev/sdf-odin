import common;
import primitive;
import terrain;
import uniforms;

struct Surface
{
    float dist;
    float3 color;

    // 0 = primitive, 1 = terrain. Used to pick the color in `fragment_main`.
    float terrain_weight;

    // The patch that makes up most of the terrain here, its normal and colors are used.
    uint terrain_patch;
};

// `pixel` is the world size of a pixel at `p`, for the terrain's level of detail.
Surface scene(float3 p, float pixel)
{
    Surface s = { 1e10, float3(0.0), 0.0, 0 };

    for (uint i = 0; i < u.primitive_count; i++)
    {
        Primitive_Gpu prim = u.primitives[i];

        float d = length(p - prim.pos) - prim.bound;
        if (d <= bound_margin())
            d = sdf_primitive(p, prim);

        float2 r = smin(s.dist, d, u.smooth_k);
        s.dist = r.x;
        s.color = lerp(s.color, prim.color, r.y);
    }

    for (uint i = 0; i < u.terrain_patch_count; i++)
    {
        float2 r = smin(s.dist, sdf_terrain_patch(p, u.terrain_patches[i], pixel), u.smooth_k);
        s.dist = r.x;
        s.terrain_weight = lerp(s.terrain_weight, 1.0, r.y);
        if (r.y > 0.5)
            s.terrain_patch = i;
    }

    return s;
}

float scene_distance(float3 p, float pixel)
{
    return scene(p, pixel).dist;
}
