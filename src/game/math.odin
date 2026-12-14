package game

import "core:math"
Vec2 :: [2]f32
Vec3 :: [3]f32
Vec4 :: [4]f32

Color :: distinct [3]f32
Quat :: quaternion128

quat_normalize_or_identity :: proc(q: Quat) -> Quat {
	len_sq := real(q) * real(q) + imag(q) * imag(q) + jmag(q) * jmag(q) + kmag(q) * kmag(q)
	if len_sq < 1e-12 do return QUAT_IDENTITY
	return q * Quat(1 / math.sqrt(len_sq))
}
