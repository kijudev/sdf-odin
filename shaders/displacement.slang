import noise;
import uniforms;

/*
    How many displacement octaves are worth sampling at a point where
    a pixel is `pixel` world units big. Every octave halves the size of
    the bumps, so after log2(wavelength / pixel) octaves they are
    smaller than a pixel. Those can't be seen and only shimmer, so they
    are skipped - level of detail for free. `lod_pixels` moves where
    the cut happens.
*/
float displacement_octaves(Edit_Gpu e, float pixel, int max_octaves)
{
    float wavelength = 1.0 / e.disp_scale;
    return clamp(log2(wavelength / (pixel * u.march.lod_pixels)), 1.0, float(max_octaves));
}

/*
    How far the surface moves out at `q`, in the copy's own space.
    Subtracting this from the primitive's distance pushes the surface
    out where it's positive and in where it's negative. The noise is
    sampled at `nq`, see `noise_pos`.

    Height - 2D noise over the XZ plane, so it only pushes up. Made for
    a heightfield on top of a box. The bounds were grown by the
    amount, so the primitive's footprint is the bounds minus that, and
    `falloff` fades the bumps out towards its edges, so the sides of
    the box stay flat.

    Volume - 3D noise centered on zero, so it pushes in and out
    everywhere. Made for rocks and blobs.

    Both normalize the noise over the most octaves anything samples,
    the normal's, so the shape stays the same when the march uses
    fewer.
*/
float displacement(Edit_Gpu e, float3 q, float3 nq, float octaves)
{
    int max_octaves = e.disp_octaves + u.march.normal_octaves;
    uint seed = e.seed + SEED_DISP;

    if (e.disp_kind == DISP_HEIGHT)
    {
        float2 footprint = e.bound_half.xz - e.disp_amount;
        float2 edge = footprint - abs(q.xz);
        float mask = e.disp_falloff > 0.0 ? smoothstep(0.0, e.disp_falloff, min(edge.x, edge.y)) : 1.0;

        float n = fbm2(nq.xz * e.disp_scale, octaves, max_octaves, e.disp_gain, seed);
        return e.disp_amount * mask * n;
    }

    float n = fbm3(nq * e.disp_scale, octaves, max_octaves, e.disp_gain, seed);
    return e.disp_amount * (n - 0.5);
}
