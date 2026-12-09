import common;
import march;
import noise;
import scene;
import shading;
import terrain;
import uniforms;

struct Vertex_Output
{
    float4 pos : SV_Position;
};

// One triangle bigger than the screen. A quad would have a diagonal seam where
// pixels get shaded twice.
[shader("vertex")]
Vertex_Output vertex_main(uint vid: SV_VulkanVertexID)
{
    float2 uv = float2((vid << 1) & 2, vid & 2);
    Vertex_Output o;
    o.pos = float4(uv * 2.0 - 1.0, 0.0, 1.0);
    return o;
}

[shader("fragment")]
float4 fragment_main(Vertex_Output input) : SV_Target
{
    float2 uv = (2.0 * input.pos.xy - u.resolution) / u.resolution.y;
    uv.y = -uv.y;

    Camera_Gpu cam = u.camera;
    float3 ro = cam.pos;
    float3 rd = normalize(uv.x * cam.right + uv.y * cam.up + cam.focal_length * cam.forward);

    float3 sky = sky_color(rd);
    float3 col = sky;

    float t = raymarch(ro, rd);
    if (t == 0.0)
    {
        col = float3(0.0);
    }
    else if (t > 0.0)
    {
        float3 p = ro + rd * t;
        float pixel = pixel_size(t);
        Surface s = scene(p, pixel);
        float3 n = calc_normal(p, t);
        float3 albedo = s.color;

        if (s.terrain_weight > 0.0)
        {
            Edit_Gpu e = u.edits[s.terrain_edit];
            Terrain_Patch_Gpu tp = u.terrain_patches[e.patch];
            if (s.terrain_normal_weight > 0.0)
                n = normalize(lerp(n, terrain_normal(tp, p, t), s.terrain_normal_weight));

            // Terrain color depends on the normal, so it is picked here and not in `scene`.
            float3 q = to_local(p, tp.pos, tp.rot);
            float3 ground = noisy_color(terrain_color(tp, q, n), q, e.color_noise, e.color_noise_scale,
                                        e.color_hue, pixel);
            albedo = lerp(s.color, ground, s.terrain_weight);
        }

        col = shade(p, n, albedo, pixel);

        // Fog hides ~63% of the surface color at `fog_distance`.
        float fog = t / u.sky.fog_distance;
        col = lerp(col, sky, 1.0 - exp(-fog * fog));
    }

    col = pow(col, 1.0 / 2.2);
    return float4(col, 1.0);
}
