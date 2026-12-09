import march;
import uniforms;

float3 sky_gradient(float3 dir)
{
    // sqrt makes the horizon band thin, so most of the sky is blue.
    return lerp(u.sky.horizon, u.sky.zenith, sqrt(saturate(dir.y)));
}

float3 sky_color(float3 rd)
{
    float3 col = sky_gradient(rd);

    for (uint i = 0; i < u.light_count; i++)
    {
        Light_Gpu l = u.lights[i];
        if (l.kind != LIGHT_DIRECTIONAL)
            continue;

        // 1 when looking straight at the sun. High power = small disk, low = wide glow.
        float s = saturate(dot(rd, l.pos_or_dir));
        col += l.color * (pow(s, u.sky.sun_sharpness) + u.sky.glow_strength * pow(s, u.sky.glow_sharpness));
    }

    return col;
}

float3 shade(float3 p, float3 n, float3 albedo, float pixel)
{
    // Light from the sky in the direction of the normal, so shadows get a blue
    // tint. Faces pointing down get less of it.
    float3 light = u.sky.ambient * sky_gradient(n) * (0.5 + 0.5 * n.y);

    for (uint i = 0; i < u.light_count; i++)
    {
        Light_Gpu l = u.lights[i];

        float3 to_light = l.pos_or_dir;
        float light_dist = u.march.max_dist;
        float attenuation = 1.0;

        if (l.kind == LIGHT_POINT)
        {
            float3 v = l.pos_or_dir - p;
            light_dist = length(v);
            to_light = v / light_dist;
            attenuation = 1.0 / (1.0 + light_dist * light_dist);
        }

        float n_dot_l = dot(n, to_light);
        if (n_dot_l <= 0.0)
            continue;

        // Starting a bit off the surface, so the ray doesn't hit it right away.
        float shadow = soft_shadow(p + n * 0.01, to_light, light_dist, pixel);
        light += l.color * n_dot_l * attenuation * shadow;
    }

    return albedo * light;
}
