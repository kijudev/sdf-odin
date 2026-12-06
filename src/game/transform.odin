package game

Transform :: struct {
	pos: Vec3,
	rot: Quat,
}

TRANSFORM_DEFAULT :: Transform {
	rot = QUAT_IDENTITY,
}
