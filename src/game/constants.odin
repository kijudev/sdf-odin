package game

// >----------------------------------------------------------------------- Math

VEC3_ZERO :: Vec3{0, 0, 0}
VEC3_ONE :: Vec3{1, 1, 1}
VEC3_RIGHT :: Vec3{1, 0, 0}
VEC3_UP :: Vec3{0, 1, 0}
VEC3_FORWARD :: Vec3{0, 0, -1}

QUAT_IDENTITY :: Quat(1)

// >--------------------------------------------------------------------- Camera

CAMERA_DEFAULT_MOVE_SPEED :: 3.0
CAMERA_DEFAULT_FAST_MULT :: 4.0
CAMERA_DEFAULT_SENSITIVITY :: 0.003
CAMERA_DEFAULT_FOCAL_LENGTH :: 1.0
CAMERA_MAX_PITCH :: 1.55

// >------------------------------------------------------------------- Renderer

MAX_EDITS :: 16
MAX_LIGHTS :: 8

// >-------------------------------------------------------------------- Shaders

SHADER_VERTEX :: #load("../../build/shaders/vertex.spv")
SHADER_FRAGMENT :: #load("../../build/shaders/fragment.spv")
