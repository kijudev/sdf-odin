import common;
import march;
import scene;
import shading;
import uniforms;

struct Vertex_Output
{
    float4 pos : SV_Position;
};

/*
    The whole image is drawn by the fragment shader, the vertex shader
    only has to cover the screen. One triangle bigger than the screen
    does that from 3 vertices with no vertex buffer: the vertex index
    0, 1, 2 becomes uv (0,0), (2,0), (0,2), and the part outside the
    screen is clipped away. A quad would have a diagonal seam where
    pixels get shaded twice.
*/
[shader("vertex")]
Vertex_Output vertex_main(uint vid: SV_VulkanVertexID)
{
    float2 uv = float2((vid << 1) & 2, vid & 2);
    Vertex_Output o;
    o.pos = float4(uv * 2.0 - 1.0, 0.0, 1.0);
    return o;
}

/*
    One ray per pixel. `uv` is the pixel's position on the screen,
    -1 to 1 vertically and wider horizontally to keep the aspect, and
    the ray goes from the camera through that point of a screen
    `focal_length` in front of it.

    On a hit we shade the surface, tilt its normal by the bumps and
    fade it into the sky with distance. Last the color goes from linear
    light to the gamma the display expects.
*/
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
        float3 n = calc_normal(p, t);
        Surface s = scene_surface(p, n, pixel);
        float3 albedo = s.color;

        // Only the part of the bump gradient along the surface tilts the normal, the part
        // along the normal would just make it longer.
        n = normalize(n - (s.bump - dot(s.bump, n) * n));

        col = shade(p, n, albedo, pixel);

        // Fog hides ~63% of the surface color at `fog_distance`.
        float fog = t / u.sky.fog_distance;
        col = lerp(col, sky, 1.0 - exp(-fog * fog));
    }

    col = pow(col, 1.0 / 2.2);
    return float4(col, 1.0);
}
