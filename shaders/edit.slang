import primitive;
import terrain;
import uniforms;

// A distance that is never more than the edit's, and cheap.
float edit_bound(float3 p, Edit_Gpu e)
{
    if (e.kind == KIND_TERRAIN)
        return terrain_bound(p, u.terrain_patches[e.patch]);

    return length(p - e.pos) - e.bound;
}

// `pixel` is the world size of a pixel at `p`, for the terrain's level of detail.
float edit_distance(float3 p, Edit_Gpu e, float pixel)
{
    if (e.kind == KIND_TERRAIN)
        return sdf_terrain_patch(p, u.terrain_patches[e.patch], pixel);

    return sdf_primitive(p, e);
}
