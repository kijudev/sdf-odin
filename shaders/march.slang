import common;
import scene;
import uniforms;

/*
    Sphere tracing. The scene's distance at a point says no surface is
    closer than that in any direction - a sphere around the point that
    is empty. So we can always step forward along the ray by the
    distance without passing through anything. Far from surfaces the
    steps are big, close to them they get small, and when the distance
    drops below the hit threshold we call it a hit.

    The threshold grows with `t`, because far away a pixel covers more
    of the world and a looser hit looks the same.

    Returns the distance along the ray, -1 on a miss, or 0 when the
    camera starts inside a surface.
*/
float raymarch(float3 ro, float3 rd)
{
    float t = 0.0;

    for (int i = 0; i < u.march.max_steps && t < u.march.max_dist; i++)
    {
        float d = scene_distance(ro + rd * t, pixel_size(t));
        if (d < u.march.surf_eps * t)
            return t;
        t += d;
    }

    return -1.0;
}

/*
    The normal is the gradient of the distance - the direction in which
    it grows fastest, which points straight away from the surface.

    The usual way takes 6 samples, a pair along each axis. The
    tetrahedron trick takes 4, at the corners of a tetrahedron:

        (1,-1,-1), (-1,-1,1), (-1,1,-1), (1,1,1)

    Each sample weighted by its corner's direction and summed gives the
    gradient, because the corners' directions cancel out in pairs on
    every axis except the one being measured.

    The spacing grows with distance, so far surfaces don't shimmer. It
    uses the scene with the extra normal octaves, and the whole scene
    instead of one edit, so it stays continuous where edits blend.
*/
float3 calc_normal(float3 p, float t)
{
    const float2 k = float2(1.0, -1.0);
    float e = u.march.normal_eps * max(t, 1.0);
    float o = pixel_size(t);

    return normalize(k.xyy * scene_detail_distance(p + k.xyy * e, o) + k.yyx * scene_detail_distance(p + k.yyx * e, o) +
                     k.yxy * scene_detail_distance(p + k.yxy * e, o) + k.xxx * scene_detail_distance(p + k.xxx * e, o));
}

/*
    Soft shadows for free. We march from the surface towards the light,
    and any hit means full shadow. A ray that misses can still pass
    close to something, and `d / t` is roughly the angle by which it
    missed, seen from the point we shade. The closest miss decides how
    deep in the penumbra we are: a near miss is almost shadowed, and a
    wide one is fully lit. `shadow_k` scales the angle, so higher makes
    sharper edges.

    `pixel` is how big the shadow ray thinks pixels are. Bigger than
    the real ones, so the displacement drops octaves a soft shadow
    couldn't show anyway.

    Returns 0 when fully in shadow, 1 when fully lit.
*/
float soft_shadow(float3 ro, float3 rd, float t_max, float pixel)
{
    float res = 1.0;
    float t = 0.0;

    for (int i = 0; i < u.march.shadow_steps && t < t_max; i++)
    {
        float d = scene_distance(ro + rd * t, pixel);
        if (d < u.march.surf_eps)
            return 0.0;

        res = min(res, u.march.shadow_k * d / max(t, 1e-4));
        t += d;
    }

    return smoothstep(0.0, 1.0, res);
}
