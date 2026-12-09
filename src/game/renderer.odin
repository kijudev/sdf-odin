package game

import "../../libs/ecs"
import imgui "../../libs/imgui"
import imgui_gpu "../../libs/imgui/imgui_impl_sdlgpu3"
import "core:log"
import "core:math/linalg"
import sdl "vendor:sdl3"

SHADER_SRC :: "shaders/sdf.slang"
MAX_PRIMITIVES :: 16
MAX_TERRAIN_PATCHES :: 16
MAX_LIGHTS :: 8

Light_Gpu :: struct {
	pos_or_dir: Vec3,
	kind:       Light_Kind,
	color:      Color,
	_pad:       f32,
}

#assert(size_of(Light_Gpu) == 32)

Frag_Uniforms :: struct {
	resolution:          Vec2,
	time:                f32,
	smooth_k:            f32,
	camera:              Camera_Gpu,
	sky:                 Sky_Gpu,
	march:               March_Gpu,
	primitive_count:     u32,
	terrain_patch_count: u32,
	light_count:         u32,
	_pad:                f32,
	primitives:          [MAX_PRIMITIVES]Primitive_Gpu,
	terrain_patches:     [MAX_TERRAIN_PATCHES]Terrain_Patch_Gpu,
	lights:              [MAX_LIGHTS]Light_Gpu,
}

Renderer :: struct {
	window:   ^sdl.Window,
	device:   ^sdl.GPUDevice,
	pipeline: ^sdl.GPUGraphicsPipeline,
	watch:    Shader_Watch,
}

renderer_init :: proc(r: ^Renderer, window: ^sdl.Window) {
	r.window = window
	r.device = sdl.CreateGPUDevice({.SPIRV}, ODIN_DEBUG, nil)

	if r.device == nil do log.panicf("SDL_CreateGPUDevice failed: %s", sdl.GetError())
	if !sdl.ClaimWindowForGPUDevice(r.device, window) do log.panicf("SDL_ClaimWindowForGPUDevice failed: %s", sdl.GetError())

	r.watch = {
		path = SHADER_SRC,
	}

	shader_watch_changed(&r.watch)
	renderer_reload_pipeline(r)

	ui_init(r.device, window)
}

renderer_destroy :: proc(r: ^Renderer) {
	if r.device == nil do return
	_ = sdl.WaitForGPUIdle(r.device)
	ui_destroy()

	if r.pipeline != nil do sdl.ReleaseGPUGraphicsPipeline(r.device, r.pipeline)

	sdl.ReleaseWindowFromGPUDevice(r.device, r.window)
	sdl.DestroyGPUDevice(r.device)
}

renderer_reload_pipeline :: proc(r: ^Renderer) {
	vs := shader_compile_and_load(r.device, SHADER_SRC, "vertex_main", .VERTEX, 0)
	if vs == nil do return
	defer sdl.ReleaseGPUShader(r.device, vs)

	fs := shader_compile_and_load(r.device, SHADER_SRC, "fragment_main", .FRAGMENT, 1)
	if fs == nil do return
	defer sdl.ReleaseGPUShader(r.device, fs)

	color_desc := sdl.GPUColorTargetDescription {
		format = sdl.GetGPUSwapchainTextureFormat(r.device, r.window),
	}

	pipeline := sdl.CreateGPUGraphicsPipeline(
		r.device,
		{
			vertex_shader = vs,
			fragment_shader = fs,
			primitive_type = .TRIANGLELIST,
			target_info = {color_target_descriptions = &color_desc, num_color_targets = 1},
		},
	)

	if pipeline == nil {
		log.errorf("SDL_CreateGPUGraphicsPipeline failed: %s", sdl.GetError())
		return
	}

	if r.pipeline != nil do sdl.ReleaseGPUGraphicsPipeline(r.device, r.pipeline)
	r.pipeline = pipeline
	log.info("pipeline reloaded")
}

renderer_draw :: proc(
	r: ^Renderer,
	time: f32,
	camera: Camera_Gpu,
	settings: Settings,
	primitives: []Primitive_Gpu,
	terrain_patches: []Terrain_Patch_Gpu,
	lights: []Light_Gpu,
) {
	cmd := sdl.AcquireGPUCommandBuffer(r.device)
	if cmd == nil {
		log.errorf("SDL_AcquireGPUCommandBuffer failed: %s", sdl.GetError())
		return
	}

	swapchain: ^sdl.GPUTexture
	w, h: u32

	if !sdl.WaitAndAcquireGPUSwapchainTexture(cmd, r.window, &swapchain, &w, &h) {
		log.errorf("SDL_WaitAndAcquireGPUSwapchainTexture failed: %s", sdl.GetError())
	}

	if swapchain != nil {
		uniforms := Frag_Uniforms {
			resolution = {f32(w), f32(h)},
			time       = time,
			camera     = camera,
			sky        = sky_gpu(settings.sky),
			march      = march_gpu(settings.march),
			smooth_k   = settings.blend.smooth_k,
		}

		count := min(len(primitives), MAX_PRIMITIVES)
		copy(uniforms.primitives[:], primitives[:count])
		uniforms.primitive_count = u32(count)

		patch_count := min(len(terrain_patches), MAX_TERRAIN_PATCHES)
		copy(uniforms.terrain_patches[:], terrain_patches[:patch_count])
		uniforms.terrain_patch_count = u32(patch_count)

		light_count := min(len(lights), MAX_LIGHTS)
		copy(uniforms.lights[:], lights[:light_count])
		uniforms.light_count = u32(light_count)

		sdl.PushGPUFragmentUniformData(cmd, 0, &uniforms, size_of(uniforms))

		// Uploads ImGui buffers with a copy pass, so it can't happen inside the render pass.
		draw_data := imgui.GetDrawData()
		imgui_gpu.PrepareDrawData(draw_data, cmd)

		target := sdl.GPUColorTargetInfo {
			texture     = swapchain,
			clear_color = {0.1, 0.0, 0.1, 1.0},
			load_op     = .CLEAR,
			store_op    = .STORE,
		}

		pass := sdl.BeginGPURenderPass(cmd, &target, 1, nil)
		if r.pipeline != nil {
			sdl.BindGPUGraphicsPipeline(pass, r.pipeline)
			sdl.DrawGPUPrimitives(pass, 3, 1, 0, 0) // fullscreen triangle
		}

		imgui_gpu.RenderDrawData(draw_data, cmd, pass)

		sdl.EndGPURenderPass(pass)
	}

	_ = sdl.SubmitGPUCommandBuffer(cmd)
}

// >-------------------------------------------------------------------- Systems

shader_reload_system :: proc(stuff: Stuff) {
	renderer := ecs.write_stash(stuff, .Renderer, Renderer)
	if shader_watch_changed(&renderer.watch) do renderer_reload_pipeline(renderer)
}

// Draws from the first camera, nothing if there is none.
render_system :: proc(stuff: Stuff) {
	_ = ecs.write_stash(stuff, .Ui, Ui)
	imgui.Render()

	camera_query := ecs.query_make(stuff, {.Camera, .Transform}, {})
	if _, ok := ecs.query_iter(&camera_query); !ok do return

	camera := ecs.get_part(&camera_query, .Camera, Camera)
	gpu_camera := Camera_Gpu {
		pos          = ecs.get_part(&camera_query, .Transform, Transform).pos,
		focal_length = camera.focal_length,
		forward      = camera_forward(camera),
		right        = camera_right(camera),
		up           = camera_up(camera),
	}

	primitives: [MAX_PRIMITIVES]Primitive_Gpu
	primitive_count := 0

	primitive_query := ecs.query_make(stuff, {.Primitive, .Transform}, {})
	for _ in ecs.query_iter(&primitive_query) {
		if primitive_count == MAX_PRIMITIVES do break

		primitives[primitive_count] = primitive_gpu(
			ecs.get_part(&primitive_query, .Transform, Transform),
			ecs.get_part(&primitive_query, .Primitive, Primitive),
		)

		primitive_count += 1
	}

	patches: [MAX_TERRAIN_PATCHES]Terrain_Patch_Gpu
	patch_count := 0

	patch_query := ecs.query_make(stuff, {.Terrain_Patch, .Transform}, {})
	for _ in ecs.query_iter(&patch_query) {
		if patch_count == MAX_TERRAIN_PATCHES do break

		patches[patch_count] = terrain_patch_gpu(
			ecs.get_part(&patch_query, .Transform, Transform),
			ecs.get_part(&patch_query, .Terrain_Patch, Terrain_Patch),
		)

		patch_count += 1
	}

	lights: [MAX_LIGHTS]Light_Gpu
	light_count := 0

	light_query := ecs.query_make(stuff, {.Light}, {})
	for thing in ecs.query_iter(&light_query) {
		if light_count == MAX_LIGHTS do break

		light := ecs.get_part(&light_query, .Light, Light)
		pos_or_dir: Vec3

		switch light.kind {
		case .Directional:
			pos_or_dir = linalg.normalize(light.dir)
		case .Point:
			transform, _ := ecs.get_part(stuff, thing, .Transform, Transform)
			pos_or_dir = transform.pos
		}

		lights[light_count] = {
			pos_or_dir = pos_or_dir,
			kind       = light.kind,
			color      = light.color * light.intensity,
		}

		light_count += 1
	}

	renderer_draw(
		ecs.write_stash(stuff, .Renderer, Renderer),
		ecs.get_stash(stuff, .Platform, Platform).t,
		gpu_camera,
		ecs.get_stash(stuff, .Settings, Settings),
		primitives[:primitive_count],
		patches[:patch_count],
		lights[:light_count],
	)
}
