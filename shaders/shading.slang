import march;
import uniforms;

/*
    The sky color in direction `dir`, from the horizon color looking
    sideways to the zenith color looking straight up. The sqrt makes
    the horizon band thin, so most of the sky is the zenith color.
    Below the horizon it stays the horizon color.
*/
float3 sky_gradient(float3 dir)
{
    return lerp(u.sky.horizon, u.sky.zenith, sqrt(saturate(dir.y)));
}

/*
    What a ray that hits nothing sees: the sky, plus every directional
    light as a sun. `s` is the cosine of the angle between the ray and
    the light, 1 when looking straight at it. Raising it to a high
    power keeps only the angles very close to 1, a small sharp disk,
    and a low power keeps a wide soft glow around it.
*/
float3 sky_color(float3 rd)
{
    float3 col = sky_gradient(rd);

    for (uint i = 0; i < u.light_count; i++)
    {
        Light_Gpu l = u.lights[i];
        if (l.kind != LIGHT_DIRECTIONAL)
            continue;

        float s = saturate(dot(rd, l.pos_or_dir));
        col += l.color * (pow(s, u.sky.sun_sharpness) + u.sky.glow_strength * pow(s, u.sky.glow_sharpness));
    }

    return col;
}

/*
    The color of the surface at `p` with normal `n`. Two kinds of light
    add up:

        ambient - light from the sky the normal faces, so shadows get
                  the sky's tint. Faces pointing down see less of the
                  sky, so they get less of it.
        lights  - Lambert's law, `dot(n, to_light)`: a surface facing
                  the light gets all of it, and less the more it turns
                  away. Times the soft shadow, and point lights fade
                  with the square of the distance.

    The sum multiplies the albedo, the surface's own color.
*/
float3 shade(float3 p, float3 n, float3 albedo, float pixel)
{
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
        float shadow = soft_shadow(p + n * 0.01, to_light, light_dist, pixel * u.march.shadow_lod);
        light += l.color * n_dot_l * attenuation * shadow;
    }

    return albedo * light;
}
