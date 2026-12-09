import uniforms;

float3 quat_rotate(float4 q, float3 v)
{
    float3 t = 2.0 * cross(q.xyz, v);
    return v + q.w * t + cross(q.xyz, t);
}

float3 to_local(float3 p, float3 pos, float4 rot)
{
    return quat_rotate(float4(-rot.xyz, rot.w), p - pos);
}

// Smooth minimum. Returns the blended distance and how much of `b` is in it, for
// blending colors.
float2 smin(float a, float b, float k)
{
    k *= 6.0;
    float h = max(k - abs(a - b), 0.0) / k;
    float m = h * h * h * 0.5;
    float s = m * k * (1.0 / 3.0);
    return a < b ? float2(a - s, m) : float2(b - s, 1.0 - m);
}

// Beyond this a bounding volume's distance stands in for the shape's. Far enough that
// `smin` doesn't blend with it and a ray never counts it as a hit.
float bound_margin()
{
    return 6.0 * u.smooth_k + 1.0;
}

// World size of a pixel at distance `t` along a ray.
float pixel_size(float t)
{
    return 2.0 * t / (u.resolution.y * u.camera.focal_length);
}
