import common;
import edit;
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
        s.color = lerp(s.color, e.color, paint);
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
