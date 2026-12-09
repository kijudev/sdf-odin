// Random value in [0, 1] for integer grid coordinates. Integer math gives the
// same result on every GPU, unlike `sin` hashes.
float hash(int2 c, uint seed)
{
    uint2 q = uint2(c) * uint2(1597334673u, 3812015801u);
    uint n = (q.x ^ q.y ^ (seed * 2654435769u)) * 1597334673u;
    return float(n) * (1.0 / 4294967295.0);
}

// Smooth random value in [0, 1] - random values at grid corners, blended.
float value_noise(float2 x, uint seed)
{
    float2 i = floor(x);
    float2 f = x - i;

    // Quintic curve has zero slope at cell edges, so the grid doesn't show.
    float2 w = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);

    int2 c = int2(i);
    float a = hash(c, seed);
    float b = hash(c + int2(1, 0), seed);
    float d = hash(c + int2(0, 1), seed);
    float e = hash(c + int2(1, 1), seed);

    return lerp(lerp(a, b, w.x), lerp(d, e, w.x), w.y);
}

float hash(int3 c)
{
    uint3 q = uint3(c) * uint3(1597334673u, 3812015801u, 2798796415u);
    uint n = (q.x ^ q.y ^ q.z) * 1597334673u;
    return float(n) * (1.0 / 4294967295.0);
}

float value_noise(float3 x)
{
    float3 i = floor(x);
    float3 f = x - i;
    float3 w = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);

    int3 c = int3(i);
    float a = lerp(hash(c), hash(c + int3(1, 0, 0)), w.x);
    float b = lerp(hash(c + int3(0, 1, 0)), hash(c + int3(1, 1, 0)), w.x);
    float d = lerp(hash(c + int3(0, 0, 1)), hash(c + int3(1, 0, 1)), w.x);
    float e = lerp(hash(c + int3(0, 1, 1)), hash(c + int3(1, 1, 1)), w.x);

    return lerp(lerp(a, b, w.y), lerp(d, e, w.y), w.z);
}

static const int FBM3_OCTAVES = 4;

// In [0, 1]. Octaves past `octaves` fade to their average, like the terrain's.
float fbm3(float3 p, float octaves)
{
    float sum = 0.0;
    float total = 0.0;
    float amp = 0.5;

    for (int i = 0; i < FBM3_OCTAVES; i++)
    {
        sum += amp * lerp(0.5, value_noise(p), saturate(octaves - float(i)));
        total += amp;

        // The offset keeps octaves from sharing a grid corner at the origin.
        p = p * 2.0 + 17.13;
        amp *= 0.5;
    }

    return sum / total;
}

// Turns the hue by rotating the color around the gray axis, which keeps its brightness
// roughly the same. `angle` is in radians.
float3 hue_rotate(float3 c, float angle)
{
    const float3 k = float3(0.57735, 0.57735, 0.57735);
    float cs = cos(angle);
    return c * cs + cross(k, c) * sin(angle) + k * dot(k, c) * (1.0 - cs);
}

// `c` darkened by up to `darken` and its hue turned by up to `hue` half turns either way,
// both by noise at `q` with `scale` cells per unit. `pixel` is the world size of a pixel
// there, so octaves smaller than one fade out.
float3 noisy_color(float3 c, float3 q, float darken, float scale, float hue, float pixel)
{
    if (darken <= 0.0 && hue <= 0.0)
        return c;

    q *= scale;
    float octaves = log2(1.0 / (scale * pixel));

    // The offset gives the hue its own pattern, apart from the darkening.
    float shade = fbm3(q, octaves);
    float turn = fbm3(q + 31.7, octaves);

    c = hue_rotate(c, (turn - 0.5) * hue * 6.2831853);
    return saturate(c) * lerp(1.0 - darken, 1.0, shade);
}
