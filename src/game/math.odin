package game

import "core:math"

Vec2 :: [2]f32
Vec3 :: [3]f32
Vec4 :: [4]f32

Color :: distinct [3]f32
Quat :: quaternion128

VEC3_ZERO :: Vec3{0, 0, 0}
VEC3_ONE :: Vec3{1, 1, 1}
VEC3_RIGHT :: Vec3{1, 0, 0}
VEC3_UP :: Vec3{0, 1, 0}
VEC3_FORWARD :: Vec3{0, 0, -1}

QUAT_IDENTITY :: Quat(1)

// A zero or drifted quaternion would collapse or scale the SDF.
quat_normalize_or_identity :: proc(q: Quat) -> Quat {
	len_sq := real(q) * real(q) + imag(q) * imag(q) + jmag(q) * jmag(q) + kmag(q) * kmag(q)
	if len_sq < 1e-12 do return QUAT_IDENTITY
	return q * Quat(1 / math.sqrt(len_sq))
}
