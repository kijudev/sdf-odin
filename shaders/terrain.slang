import common;
import noise;
import primitive;
import uniforms;

// Rotating each octave keeps them from lining up on the same grid.
static const float2x2 OCTAVE_ROTATION = float2x2(0.8, -0.6, 0.6, 0.8);

// Noise stacked on itself, each octave has double the frequency and `gain` times
// the amplitude of the previous one. The fractional part of `octaves` fades the
// last one in, so octaves don't pop in and out as the camera moves. Normalized to
// [0, 1], so the patch's bounding box holds every peak.
float fbm(Terrain_Patch_Gpu tp, float2 p, float octaves)
{
    float sum = 0.0;
    float total = 0.0;
    float amp = 0.5;
    int i = 0;

    // The loop length is what the level of detail saves, a branch inside it would get
    // flattened and sample every octave anyway.
    for (; i < int(ceil(octaves)); i++)
    {
        float fade = saturate(octaves - float(i));
        sum += amp * lerp(0.5, value_noise(p, tp.seed), fade);
        total += amp;
        p = mul(OCTAVE_ROTATION, p) * 2.0;
        amp *= tp.gain;
    }

    // Dropped octaves still add their average, so far terrain doesn't sink. Counting them up
    // to the most octaves keeps the range the same at every distance.
    for (; i < max(tp.octaves, tp.normal_octaves); i++)
    {
        sum += amp * 0.5;
        total += amp;
        amp *= tp.gain;
    }

    return sum / total;
}

// Octaves smaller than `lod_pixels` pixels can't be seen and only add shimmer, so they
// are skipped. Gives level of detail for free.
float terrain_octaves(Terrain_Patch_Gpu tp, float pixel, int max_octaves)
{
    float wavelength = 1.0 / tp.scale;
    return clamp(log2(wavelength / (pixel * tp.lod_pixels)), 1.0, float(max_octaves));
}

// Local space. Near the edges the height sinks down to the bottom of the patch, so
// patches end without walls and melt into whatever is next to them.
float terrain_height(Terrain_Patch_Gpu tp, float2 xz, float octaves)
{
    float2 edge = tp.bound_half.xz - abs(xz);
    float mask = smoothstep(0.0, tp.falloff, min(edge.x, edge.y));
    return lerp(-tp.depth, tp.height * fbm(tp, xz * tp.scale, octaves), mask);
}

float terrain_bound(float3 p, Terrain_Patch_Gpu tp)
{
    return sdf_box(to_local(p, tp.pos, tp.rot) - tp.bound_center, tp.bound_half);
}

float sdf_terrain_patch(float3 p, Terrain_Patch_Gpu tp, float pixel)
{
    float3 q = to_local(p, tp.pos, tp.rot);
    float bound = sdf_box(q - tp.bound_center, tp.bound_half);

    // Height above the terrain is not a true distance - on a slope the surface is
    // closer to the side than straight down - so it is scaled down to stay safe.
    float h = terrain_height(tp, q.xz, terrain_octaves(tp, pixel, tp.octaves));
    return max((q.y - h) * u.march.terrain_step, bound);
}

// Grass on flat ground, rock on steep slopes, snow up high. `n` is in world space,
// `q` in the patch's local space.
float3 terrain_color(Terrain_Patch_Gpu tp, float3 q, float3 n)
{
    // `n.y` is 1 on flat ground and goes to 0 as it gets steeper.
    float rock = 1.0 - smoothstep(tp.rock_slope - 0.1, tp.rock_slope + 0.1, n.y);
    float3 col = lerp(tp.grass, tp.rock, rock);

    float snow = smoothstep(tp.snow_height, tp.snow_height + 1.0, q.y) * (1.0 - rock);
    return lerp(col, tp.snow, snow);
}

// Normal of the height field alone, with detail the march never sees. Kept out of
// `calc_normal`, because where the terrain blends with a primitive the detailed
// surface no longer passes through the hit point and the gradient flips.
// Takes and returns world space.
float3 terrain_normal(Terrain_Patch_Gpu tp, float3 p, float t)
{
    float2 xz = to_local(p, tp.pos, tp.rot).xz;
    float e = u.march.normal_eps * max(t, 1.0);
    float o = terrain_octaves(tp, pixel_size(t), tp.normal_octaves);
    float2 dx = float2(e, 0.0);

    float3 n = float3(terrain_height(tp, xz - dx.xy, o) - terrain_height(tp, xz + dx.xy, o), 2.0 * e,
                      terrain_height(tp, xz - dx.yx, o) - terrain_height(tp, xz + dx.yx, o));
    return normalize(quat_rotate(tp.rot, n));
}
