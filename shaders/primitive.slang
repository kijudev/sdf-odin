import common;
import uniforms;

/*
    The primitives, all centered on the origin of their local space.
    Each returns the signed distance from `p` to its surface: positive
    outside, negative inside, zero on the surface. Most of them are
    the classic Inigo Quilez formulas.
*/

// The distance to the center minus the radius.
float sdf_sphere(float3 p, float r)
{
    return length(p) - r;
}

/*
    `d` is how far `p` is past each face. Outside, the nearest point is
    found by clamping the negative parts away, `length(max(d, 0))`.
    Inside, every part is negative and the nearest face is the one we
    are least past, `max(d.x, d.y, d.z)`. Each term is zero in the
    other case, so adding them covers both.
*/
float sdf_box(float3 p, float3 b)
{
    float3 d = abs(p) - b;
    return length(max(d, 0.0)) + min(max(d.x, max(d.y, d.z)), 0.0);
}

/*
    A torus is a circle swept around the Y axis. `q` is `p` in the 2D
    plane of the circle that passes closest: how far from the ring and
    how high. Then it's the distance to a circle of radius `t.y`.
*/
float sdf_torus(float3 p, float2 t)
{
    float2 q = float2(length(p.xz) - t.x, p.y);
    return length(q) - t.y;
}

/*
    A capsule is every point within `r` of a vertical segment. Moving
    `p` to the nearest point of the segment and measuring from there
    gives a sphere stretched along it.
*/
float sdf_capsule(float3 p, float h, float r)
{
    p.y -= clamp(p.y, -h, h);
    return length(p) - r;
}

// A cylinder is a box in the 2D plane of radius and height, so it's `sdf_box` in 2D.
float sdf_cylinder(float3 p, float h, float r)
{
    float2 d = abs(float2(length(p.xz), p.y)) - float2(r, h);
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
}

// `q` is in the edit's local space. The params per kind are listed next to `Edit_Gpu`.
float sdf_primitive(float3 q, Edit_Gpu e)
{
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
