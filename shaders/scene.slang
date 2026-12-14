import common;
import edit;
import noise;
import repeat;
import uniforms;

/*
    What the scene is at a point: the distance to the nearest surface,
    the color the surface would have there, and the gradient of the
    bumps on it in world space, which tilts the normal when shading.
*/
struct Surface
{
    float dist;
    float3 color;
    float3 bump;
};

/*
    The edit's color with noise. `p` and `q` are the point in the world
    and in the edit's space, `c` the nearest copy, and `noise_pos` picks
    which one the noise is sampled at.
*/
float3 edit_color(float3 p, float3 q, Copy c, Edit_Gpu e, float pixel)
{
    float3 nq = noise_pos(e, p, q, c.q);
    return noisy_color(e.color, nq, e.color_noise, e.color_noise_scale, e.color_hue, e.seed + SEED_COLOR, pixel);
}

/*
    The gradient of the edit's bumps, in world space. World noise
    already is, the others are in local space and get rotated out by
    the edit's rotation.
*/
float3 edit_bump(float3 p, float3 q, Copy c, Edit_Gpu e, float pixel)
{
    float3 nq = noise_pos(e, p, q, c.q);
    float3 g = noise_bump(nq, e.normal_noise, e.normal_noise_scale, e.seed + SEED_BUMP, pixel);
    return e.noise_space == NOISE_WORLD ? g : quat_rotate(e.rot, g);
}

/*
    How much of the surface a paint edit covers at `p`, 0 to 1. `d` is
    the distance to the paint's volume and `n` the surface normal.

    The volume fades out over the same width `smin` blends over, so
    `k` softens the edge of the paint like it softens a union.

    The slope is the normal's y: 1 on flat ground, 0 on a wall. It
    fades in from `paint_lo` to `paint_hi`, so flat ground gets the
    paint and steep ground doesn't, or the other way around with
    `paint_steep`. Noise moves the cutoff around, so the edge is ragged
    the way snow lines are instead of following the slope exactly.
*/
float paint_weight(float3 p, float3 q, Copy c, Edit_Gpu e, float d, float3 n, float pixel)
{
    float w = 3.0 * e.k;
    float inside = w > 0.0 ? 1.0 - smoothstep(-w, w, d) : float(d <= 0.0);

    float breakup = 0.0;
    if (e.paint_breakup > 0.0)
    {
        float3 nq = noise_pos(e, p, q, c.q) * e.paint_breakup_scale;
        float octaves = log2(1.0 / (e.paint_breakup_scale * pixel));
        breakup = (fbm3(nq, octaves, DETAIL_OCTAVES, 0.5, e.seed + SEED_PAINT) - 0.5) * e.paint_breakup;
    }

    float slope = smoothstep(e.paint_lo, e.paint_hi, n.y + breakup);
    if (e.paint_steep != 0)
        slope = 1.0 - slope;

    return inside * slope * e.color_blend;
}

/*
    The whole scene at `p`. Edits apply one after another, each
    combining with what the ones before it made:

        add       - smooth union, `smin(scene, edit)`.
        subtract  - smooth `max(scene, -edit)`. The inside of an SDF is
                    negative, so `-edit` is everything outside the edit,
                    and intersecting with that cuts the edit away.
        intersect - smooth `max(scene, edit)`, only where both are.
        paint     - leaves the shape alone and recolors the surface in
                    its volume, where `paint_weight` says. It can also
                    smooth the bumps under it, like snow covers rock.

    `smin` also says how much of the edit is in the blended surface,
    which mixes its color and bumps in. `color_blend` lets an edit
    change the shape without taking over the color.

    `pixel` is the world size of a pixel at `p`, for the level of
    detail. `detail` adds the extra normal octaves to the displacement,
    for normals with detail the march doesn't have to pay for.

    Paint needs the surface normal `n`, which only exists once the
    march is done, so only the `shading` pass looks at paint edits.
    The others skip them before paying for anything.

    The march only reads `dist`, and the compiler drops the color and
    bump work that nothing reads. So the march never pays for them.
*/
Surface scene(float3 p, float pixel, bool detail, bool shading, float3 n)
{
    Surface s = { 1e10, float3(0.0), float3(0.0) };

    for (uint i = 0; i < u.edit_count; i++)
    {
        Edit_Gpu e = u.edits[i];
        if (e.op == OP_PAINT && !shading)
            continue;

        float3 q = to_local(p, e.pos, e.rot);

        int octaves = e.disp_octaves + (detail ? u.march.normal_octaves : 0);
        float d = edit_distance(p, q, e, pixel, octaves);

        // Cutting or painting where nothing reaches changes nothing.
        if ((e.op == OP_SUBTRACT || e.op == OP_PAINT) && d > bound_margin(e.k))
            continue;

        if (e.op == OP_PAINT)
        {
            Copy c = nearest_copy(q, e);
            float w = paint_weight(p, q, c, e, d, n, pixel);
            s.color = lerp(s.color, edit_color(p, q, c, e, pixel), w);
            s.bump = lerp(s.bump, s.bump * e.paint_bump + edit_bump(p, q, c, e, pixel), w);
            continue;
        }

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

        // 0 keeps the color of what was there, 1 takes the edit's. With nothing there yet
        // the edit's color is the only one.
        float paint = s.dist >= 1e10 ? r.y : r.y * e.color_blend;
        Copy c = nearest_copy(q, e);

        s.dist = r.x;
        s.color = lerp(s.color, edit_color(p, q, c, e, pixel), paint);

        // Bumps follow the shape, so a cut takes its tool's bumps whatever `color_blend` says.
        s.bump = lerp(s.bump, edit_bump(p, q, c, e, pixel), r.y);
    }

    return s;
}

float scene_distance(float3 p, float pixel)
{
    return scene(p, pixel, false, false, float3(0.0)).dist;
}

float scene_detail_distance(float3 p, float pixel)
{
    return scene(p, pixel, true, false, float3(0.0)).dist;
}

// What shading needs at a hit, paint included. `n` is the surface normal there.
Surface scene_surface(float3 p, float3 n, float pixel)
{
    return scene(p, pixel, false, true, n);
}
