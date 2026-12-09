import common;
import scene;
import uniforms;

// Sphere tracing - step forward by the distance to the nearest surface, which is
// always safe. Returns the distance along the ray, -1 on a miss, or 0 when the
// camera starts inside a surface.
float raymarch(float3 ro, float3 rd)
{
    float t = 0.0;

    for (int i = 0; i < u.march.max_steps && t < u.march.max_dist; i++)
    {
        float d = scene_distance(ro + rd * t, pixel_size(t));

        // Far away a pixel covers more of the world, so a hit can be looser.
        if (d < u.march.surf_eps * t)
            return t;
        t += d;
    }

    return -1.0;
}

// The normal is the gradient of the distance. Tetrahedron trick: 4 samples, not 6.
// Spacing grows with distance, so far terrain doesn't shimmer.
float3 calc_normal(float3 p, float t)
{
    const float2 k = float2(1.0, -1.0);
    float e = u.march.normal_eps * max(t, 1.0);
    float o = pixel_size(t);

    return normalize(k.xyy * scene_distance(p + k.xyy * e, o) + k.yyx * scene_distance(p + k.yyx * e, o) +
                     k.yxy * scene_distance(p + k.yxy * e, o) + k.xxx * scene_distance(p + k.xxx * e, o));
}

// Marches towards the light. `d / t` is roughly the angle by which the ray missed
// a surface, the closer the miss the darker the penumbra.
// Returns 0 when fully in shadow, 1 when fully lit.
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
