package game

import "core:log"
import sdl "vendor:sdl3"

shader_load :: proc(
	device: ^sdl.GPUDevice,
	code: []byte,
	stage: sdl.GPUShaderStage,
	num_uniform_buffers: u32,
) -> ^sdl.GPUShader {
	shader := sdl.CreateGPUShader(
		device,
		{
			code_size = len(code),
			code = raw_data(code),
			entrypoint = "main",
			format = {.SPIRV},
			stage = stage,
			num_uniform_buffers = num_uniform_buffers,
		},
	)

	if shader == nil do log.panicf("SDL_CreateGPUShader failed: %s", sdl.GetError())
	return shader
}
