import common;
import uniforms;

float sdf_sphere(float3 p, float r)
{
    return length(p) - r;
}

float sdf_box(float3 p, float3 b)
{
    float3 d = abs(p) - b;
    return length(max(d, 0.0)) + min(max(d.x, max(d.y, d.z)), 0.0);
}

float sdf_torus(float3 p, float2 t)
{
    float2 q = float2(length(p.xz) - t.x, p.y);
    return length(q) - t.y;
}

float sdf_capsule(float3 p, float h, float r)
{
    p.y -= clamp(p.y, -h, h);
    return length(p) - r;
}

float sdf_cylinder(float3 p, float h, float r)
{
    float2 d = abs(float2(length(p.xz), p.y)) - float2(r, h);
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
}

// Every kind but terrain.
float sdf_primitive(float3 p, Edit_Gpu e)
{
    // Rotations preserve distance, so the inverse-rotated point gives an exact SDF.
    float3 q = to_local(p, e.pos, e.rot);
    float4 a = e.params;

    switch (e.kind)
    {
    case KIND_SPHERE:
        return sdf_sphere(q, a.x);
    case KIND_BOX:
        return sdf_box(q, a.xyz);
    case KIND_TORUS:
        return sdf_torus(q, a.xy);
    case KIND_CAPSULE:
        return sdf_capsule(q, a.x, a.y);
    case KIND_CYLINDER:
        return sdf_cylinder(q, a.x, a.y);
    default:
        return 1e10;
    }
}
