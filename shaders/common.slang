import uniforms;

/*
    Rotates the vector `v` by a unit quaternion `q`.
    The vector part is xyz and the scalar part is of course w.
    Since we rely on quats instead of rotation matrices
    we need a way to rotate by one.

    The textbook form is:

        v' = q · (0, v) · q*

    Where q* is the conjugate of q, that is (-x, -y, -z, w).
    Knowing that |q| = 1 (unit quat), we can simplify as follows:

        v' = v + 2w(q × v) + 2q × (q × v)
        t  = 2(q × v)
        v' = v + wt + q × t

    So we get v + wt + cross(q.xyz, t).
*/
float3 quat_rotate(float4 q, float3 v)
{
    float3 t = 2.0 * cross(q.xyz, v);
    return v + q.w * t + cross(q.xyz, t);
}

/*
    We take a point `p` in world-space into a local space
    that has position `pos` and rotation `rot`.
    This is the key SDF trick - we do not move the shape,
    we move the sample point into the shape's frame of reference
    and evaluate it there. Rotation and translations are rigid
    motions so they do not change distances - the SDF stays exact.
*/
float3 to_local(float3 p, float3 pos, float4 rot)
{
    return quat_rotate(float4(-rot.xyz, rot.w), p - pos);
}

/*
    Noise can be sampled in three spaces, and this picks the point
    for the edit's `noise_space`:

        copy  - `cq`, the point in the copy's own space. Every copy of a
                repeated edit gets the same pattern, and it moves and
                scales with the copy.
        edit  - `q`, the point in the edit's local space. The pattern
                moves with the edit, but each copy sits in a different
                part of it, so every copy looks different.
        world - `p`. The pattern stays put while the edit moves, and
                edits with the same noise settings continue each other's
                pattern, so their CSG blends show no seams.

    Without repetition `q` and `cq` are the same point.
*/
float3 noise_pos(Edit_Gpu e, float3 p, float3 q, float3 cq)
{
    switch (e.noise_space)
    {
    case NOISE_WORLD:
        return p;
    case NOISE_EDIT:
        return q;
    default:
        return cq;
    }
}

/*
    `min(a, b)` is the union of two SDF's, and leaves a sharp crease
    where they meet. `smin(a, b)` does the same but interpolates
    nicely in between. This is the smooth CSG effect.
    It returns two values: distance and blend.
    Distance is the smooth interpolated distance, blend
    is the measure of how much of `b` there is in the result.
    0 means all `a`, 1 means all `b`.

    This exact algorithm is a very popular one, and for a good reason.
    Cubic polynomials make very smooth, non-creasing interpolations.

    The important thing to note is that technically two smooth blended
    SDF's are no longer an SDF (the gradient's length is no longer one
    at all points). But this is good enough for raymarching, normals, and
    all things graphics.
*/
float2 smin(float a, float b, float k)
{
    if (k <= 0.0)
        return a < b ? float2(a, 0.0) : float2(b, 1.0);

    k *= 6.0;
    float h = max(k - abs(a - b), 0.0) / k;
    float m = h * h * h * 0.5;
    float s = m * k * (1.0 / 3.0);
    return a < b ? float2(a - s, m) : float2(b - s, 1.0 - m);
}

// See: `smin`.
float2 smax(float a, float b, float k)
{
    float2 r = smin(-a, -b, k);
    return float2(-r.x, r.y);
}

/*
    This is an optimization threshold. Every SDF has a cheap bounding box.
    When a point is far from that box the expensive calculations are skipped,
    and box distance is used instead. This function answers the question of
    how far counts as far enough to be safe: beyond the reach of the smooth
    blend, plus a unit so the march doesn't land right on the box and then
    pay for the full distance anyway.
*/
float bound_margin(float k)
{
    return 6.0 * k + 1.0;
}

/*
    Since we use dynamic LOD in many places, we need to know
    what is the real pixel size of some piece of the scene.
    This is also used for the hit epsilon. The ray marching stops
    when the surface is within about a pixel.

    This essentially returns how big one screen pixel is in world units,
    at the distance `t` along the ray.
*/
float pixel_size(float t)
{
    return 2.0 * t / (u.resolution.y * u.camera.focal_length);
}
