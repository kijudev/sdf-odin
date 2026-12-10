import common;
import displacement;
import primitive;
import repeat;
import uniforms;

/*
    The distance to one copy of the edit, or a cheaper number when
    the exact one can't matter:

        - The copy's box is at least `best` away. The caller already
          has something at least as close, so this copy can't win.
        - The box is further than `bound_margin`. Then the box distance
          is close enough, and it is never more than the real one, so
          the march stays safe.

    Otherwise it's the primitive, scaled with the copy, minus the
    displacement. Displacement adds slope to the surface, so the
    distance can overestimate, and `disp_step` shortens it to stay
    safe. `octaves` is the most displacement octaves to sample.
*/
float copy_distance(float3 p, float3 q, Copy c, Edit_Gpu e, float pixel, int octaves, float best)
{
    float b = copy_bound(c, e);
    if (b >= best || b > bound_margin(e.k))
        return b;

    float d = sdf_primitive(c.q, e) * c.scale;
    if (e.disp_kind == DISP_NONE)
        return d;

    float h = displacement(e, c.q, noise_pos(e, p, q, c.q), displacement_octaves(e, pixel, octaves));
    return (d - h * c.scale) * e.disp_step;
}

/*
    The distance from the world point `p` to the edit, `q` is the same
    point in the edit's local space. `pixel` is the world size of a
    pixel at `p`, for the displacement's level of detail.

    Without repetition it's just the one copy. With it, it's the
    nearest of the copies in the 2x2x2 block, starting from the walls
    of the block, which nothing outside can beat (see `repeat_floor`).
    Each copy only pays for the exact distance when it could beat the
    nearest so far.
*/
float edit_distance(float3 p, float3 q, Edit_Gpu e, float pixel, int octaves)
{
    if (!repeated(e))
        return copy_distance(p, q, { q, 1.0 }, e, pixel, octaves, 1e10);

    Grid g = grid_at(q, e);
    float d = repeat_floor(g, e);
    for (uint i = 0; i < 8; i++)
    {
        Copy c;
        if (repeat_copy(g, e, i, c))
            d = min(d, copy_distance(p, q, c, e, pixel, octaves, d));
    }
    return d;
}
