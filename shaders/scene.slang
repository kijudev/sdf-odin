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
    The whole scene at `p`. Edits apply one after another, each
    combining with what the ones before it made:

        add       - smooth union, `smin(scene, edit)`.
        subtract  - smooth `max(scene, -edit)`. The inside of an SDF is
                    negative, so `-edit` is everything outside the edit,
                    and intersecting with that cuts the edit away.
        intersect - smooth `max(scene, edit)`, only where both are.

    `smin` also says how much of the edit is in the blended surface,
    which mixes its color and bumps in. `color_blend` lets an edit
    change the shape without taking over the color.

    `pixel` is the world size of a pixel at `p`, for the level of
    detail. `detail` adds the extra normal octaves to the displacement,
    for normals with detail the march doesn't have to pay for.

    The march only reads `dist`, and the compiler drops the color and
    bump work that nothing reads. So the march never pays for them.
*/
Surface scene(float3 p, float pixel, bool detail)
{
    Surface s = { 1e10, float3(0.0), float3(0.0) };

    for (uint i = 0; i < u.edit_count; i++)
    {
        Edit_Gpu e = u.edits[i];
        float3 q = to_local(p, e.pos, e.rot);

        int octaves = e.disp_octaves + (detail ? u.march.normal_octaves : 0);
        float d = edit_distance(p, q, e, pixel, octaves);

        // Cutting where nothing reaches changes nothing.
        if (e.op == OP_SUBTRACT && d > bound_margin(e.k))
            continue;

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
    return scene(p, pixel, false).dist;
}

float scene_detail_distance(float3 p, float pixel)
{
    return scene(p, pixel, true).dist;
}
