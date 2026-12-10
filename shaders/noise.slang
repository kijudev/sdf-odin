/*
    A random value in [0, 1] for integer grid coordinates `c`.
    Every coordinate is multiplied by a different large odd number,
    which scatters neighboring cells far apart in the 32 bit range,
    and xor mixes them with the seed. The final multiply spreads the
    bits once more so the low ones are as random as the high ones.

    Integer math gives the same result on every GPU, unlike the
    popular `fract(sin(x) * 43758.5)` hashes, whose precision depends
    on how the GPU implements `sin`.
*/
float hash(int2 c, uint seed)
{
    uint2 q = uint2(c) * uint2(1597334673u, 3812015801u);
    uint n = (q.x ^ q.y ^ (seed * 2654435769u)) * 1597334673u;
    return float(n) * (1.0 / 4294967295.0);
}

// See: `hash`.
float hash(int3 c, uint seed)
{
    uint3 q = uint3(c) * uint3(1597334673u, 3812015801u, 2798796415u);
    uint n = (q.x ^ q.y ^ q.z ^ (seed * 2654435769u)) * 1597334673u;
    return float(n) * (1.0 / 4294967295.0);
}

/*
    Value noise - a smooth random value in [0, 1]. Every integer grid
    corner gets a random value from `hash`, and points in between blend
    the corners of their cell.

    A straight linear blend would show the grid as creases, because the
    slope jumps at every cell edge. The quintic curve

        w = 6f^5 - 15f^4 + 10f^3

    has zero first and second derivatives at 0 and 1, so neighboring
    cells meet smoothly and the grid disappears.
*/
float value_noise(float2 x, uint seed)
{
    float2 i = floor(x);
    float2 f = x - i;
    float2 w = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);

    int2 c = int2(i);
    float a = hash(c, seed);
    float b = hash(c + int2(1, 0), seed);
    float d = hash(c + int2(0, 1), seed);
    float e = hash(c + int2(1, 1), seed);

    return lerp(lerp(a, b, w.x), lerp(d, e, w.x), w.y);
}

// See: `value_noise`. 8 corners instead of 4.
float value_noise(float3 x, uint seed)
{
    float3 i = floor(x);
    float3 f = x - i;
    float3 w = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);

    int3 c = int3(i);
    float a = lerp(hash(c, seed), hash(c + int3(1, 0, 0), seed), w.x);
    float b = lerp(hash(c + int3(0, 1, 0), seed), hash(c + int3(1, 1, 0), seed), w.x);
    float d = lerp(hash(c + int3(0, 0, 1), seed), hash(c + int3(1, 0, 1), seed), w.x);
    float e = lerp(hash(c + int3(0, 1, 1), seed), hash(c + int3(1, 1, 1), seed), w.x);

    return lerp(lerp(a, b, w.y), lerp(d, e, w.y), w.z);
}

/*
    The sum of the amplitudes of `n` octaves, which fbm divides by to
    stay in [0, 1]. The first octave has amplitude 0.5 and each next
    one `gain` times the previous, a geometric series:

        0.5 + 0.5g + 0.5g² + ... = 0.5 (1 - gⁿ) / (1 - g)

    At g = 1 the formula divides by zero, but then every octave is just
    0.5.
*/
float fbm_total(int n, float gain)
{
    if (abs(1.0 - gain) < 1e-4)
        return 0.5 * float(n);
    return 0.5 * (1.0 - pow(gain, float(n))) / (1.0 - gain);
}

/*
    Fractal Brownian motion - noise stacked on itself. Each octave has
    double the frequency and `gain` times the amplitude of the previous
    one, so big shapes get smaller and smaller detail on top. Natural
    things like hills and rocks look like this.

    `octaves` is how many to sample, the level of detail. Its fractional
    part fades the last one in, so octaves don't pop in and out as the
    camera moves. The result is normalized as if all `max_octaves` were
    there: an octave that isn't sampled counts as its average, 0.5. So
    the range is the same at every distance, bounds hold every peak, and
    far surfaces don't sink when detail drops.

    That is why we sum each octave's distance from 0.5 - the octaves
    we skip add exactly nothing, and the sum only needs one loop:

        fbm = 0.5 + Σ amp · (noise - 0.5) / total

    Only sampled octaves loop, the loop length is what the level of
    detail saves. A branch inside it would get flattened and sample
    every octave anyway.

    Rotating each octave keeps them from lining up on the same grid.
*/
static const float2x2 OCTAVE_ROTATION = float2x2(0.8, -0.6, 0.6, 0.8);

float fbm2(float2 p, float octaves, int max_octaves, float gain, uint seed)
{
    float sum = 0.0;
    float amp = 0.5;

    for (int i = 0; i < min(int(ceil(octaves)), max_octaves); i++)
    {
        sum += amp * (value_noise(p, seed) - 0.5) * saturate(octaves - float(i));
        p = mul(OCTAVE_ROTATION, p) * 2.0;
        amp *= gain;
    }

    return 0.5 + sum / max(fbm_total(max_octaves, gain), 1e-6);
}

// See: `fbm2`. A rotation in 3D costs more, so an offset moves each octave off the others'
// grid corners instead.
float fbm3(float3 p, float octaves, int max_octaves, float gain, uint seed)
{
    float sum = 0.0;
    float amp = 0.5;

    for (int i = 0; i < min(int(ceil(octaves)), max_octaves); i++)
    {
        sum += amp * (value_noise(p, seed) - 0.5) * saturate(octaves - float(i));
        p = p * 2.0 + 17.13;
        amp *= gain;
    }

    return 0.5 + sum / max(fbm_total(max_octaves, gain), 1e-6);
}

// Octaves of color and bump noise.
static const int DETAIL_OCTAVES = 4;

/*
    Turns the hue of `c` by `angle` radians. Hue is the angle around
    the gray axis (1, 1, 1) of the RGB cube, so we rotate the color
    around that axis with Rodrigues' rotation formula:

        c' = c cos θ + (k × c) sin θ + k (k · c)(1 - cos θ)

    where k is the unit gray axis. The part of `c` along the axis, its
    brightness, doesn't change.
*/
float3 hue_rotate(float3 c, float angle)
{
    const float3 k = float3(0.57735, 0.57735, 0.57735);
    float cs = cos(angle);
    return c * cs + cross(k, c) * sin(angle) + k * dot(k, c) * (1.0 - cs);
}

/*
    `c` darkened by up to `darken` and its hue turned by up to `hue`
    half turns either way, both by noise at `q` with `scale` cells per
    unit. The darkening and the hue use different seeds, so they make
    separate patterns.

    `pixel` is the world size of a pixel there. An octave whose cells
    are smaller than a pixel would only shimmer, so the octave count is
    how many halvings of the cell size fit before reaching one pixel.
*/
float3 noisy_color(float3 c, float3 q, float darken, float scale, float hue, uint seed, float pixel)
{
    if (darken <= 0.0 && hue <= 0.0)
        return c;

    q *= scale;
    float octaves = log2(1.0 / (scale * pixel));

    float shade = fbm3(q, octaves, DETAIL_OCTAVES, 0.5, seed);
    float turn = fbm3(q, octaves, DETAIL_OCTAVES, 0.5, seed + 1);

    c = hue_rotate(c, (turn - 0.5) * hue * 6.2831853);
    return saturate(c) * lerp(1.0 - darken, 1.0, shade);
}

/*
    The gradient of bumps `height` tall made of noise at `q`, with
    `scale` cells per unit, in the space of `q`. Shading tilts the
    normal by it, so the surface looks rough while the shape the march
    sees stays smooth and cheap.

    Same tetrahedron trick as `calc_normal`: 4 samples at the corners
    of a tetrahedron, each weighted by its direction, sum to
    4 · eps · gradient.
*/
float3 noise_bump(float3 q, float height, float scale, uint seed, float pixel)
{
    if (height <= 0.0)
        return float3(0.0);

    q *= scale;
    float octaves = log2(1.0 / (scale * pixel));

    // A fraction of the smallest octave's cell, so the finest bumps still show.
    const float eps = 0.02;
    const float2 k = float2(1.0, -1.0);

    float3 g = k.xyy * fbm3(q + k.xyy * eps, octaves, DETAIL_OCTAVES, 0.5, seed) +
               k.yyx * fbm3(q + k.yyx * eps, octaves, DETAIL_OCTAVES, 0.5, seed) +
               k.yxy * fbm3(q + k.yxy * eps, octaves, DETAIL_OCTAVES, 0.5, seed) +
               k.xxx * fbm3(q + k.xxx * eps, octaves, DETAIL_OCTAVES, 0.5, seed);

    // Back from noise cells to world units.
    return g * (height * scale / (4.0 * eps));
}
