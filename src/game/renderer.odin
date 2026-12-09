package game

import "../../libs/ecs"
import imgui "../../libs/imgui"
import imgui_gpu "../../libs/imgui/imgui_impl_sdlgpu3"
import "core:log"
import "core:math/linalg"
import "core:slice"
import sdl "vendor:sdl3"

MAX_EDITS :: 16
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
	resolution:      Vec2,
	time:            f32,
	edit_count:      u32,
	camera:          Camera_Gpu,
	sky:             Sky_Gpu,
	march:           March_Gpu,
	light_count:     u32,
	_pad:            [3]f32,
	edits:           [MAX_EDITS]Edit_Gpu,
	terrain_patches: [MAX_TERRAIN_PATCHES]Terrain_Patch_Gpu,
	lights:          [MAX_LIGHTS]Light_Gpu,
}

Renderer :: struct {
	window:   ^sdl.Window,
	device:   ^sdl.GPUDevice,
	pipeline: ^sdl.GPUGraphicsPipeline,
}

renderer_init :: proc(r: ^Renderer, window: ^sdl.Window) {
	r.window = window
	r.device = sdl.CreateGPUDevice({.SPIRV}, ODIN_DEBUG, nil)

	if r.device == nil do log.panicf("SDL_CreateGPUDevice failed: %s", sdl.GetError())
	if !sdl.ClaimWindowForGPUDevice(r.device, window) do log.panicf("SDL_ClaimWindowForGPUDevice failed: %s", sdl.GetError())

	renderer_create_pipeline(r)

	ui_init(r.device, window)
}

renderer_destroy :: proc(r: ^Renderer) {
	if r.device == nil do return
	_ = sdl.WaitForGPUIdle(r.device)
	ui_destroy()

	sdl.ReleaseGPUGraphicsPipeline(r.device, r.pipeline)

	sdl.ReleaseWindowFromGPUDevice(r.device, r.window)
	sdl.DestroyGPUDevice(r.device)
}

renderer_create_pipeline :: proc(r: ^Renderer) {
	vs := shader_load(r.device, SHADER_VERTEX, .VERTEX, 0)
	defer sdl.ReleaseGPUShader(r.device, vs)

	fs := shader_load(r.device, SHADER_FRAGMENT, .FRAGMENT, 1)
	defer sdl.ReleaseGPUShader(r.device, fs)

	color_desc := sdl.GPUColorTargetDescription {
		format = sdl.GetGPUSwapchainTextureFormat(r.device, r.window),
	}

	r.pipeline = sdl.CreateGPUGraphicsPipeline(
		r.device,
		{
			vertex_shader = vs,
			fragment_shader = fs,
			primitive_type = .TRIANGLELIST,
			target_info = {color_target_descriptions = &color_desc, num_color_targets = 1},
		},
	)

	if r.pipeline == nil do log.panicf("SDL_CreateGPUGraphicsPipeline failed: %s", sdl.GetError())
}

renderer_draw :: proc(
	r: ^Renderer,
	time: f32,
	camera: Camera_Gpu,
	settings: Settings,
	edits: []Edit_Gpu,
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
		}

		edit_count := min(len(edits), MAX_EDITS)
		copy(uniforms.edits[:], edits[:edit_count])
		uniforms.edit_count = u32(edit_count)

		copy(uniforms.terrain_patches[:], terrain_patches)

		light_count := min(len(lights), MAX_LIGHTS)
		copy(uniforms.lights[:], lights[:light_count])
		uniforms.light_count = u32(light_count)

		sdl.PushGPUFragmentUniformData(cmd, 0, &uniforms, size_of(uniforms))

		// Uploads ImGui buffers with a copy pass, so it can't happen inside the render pass.
		draw_data := imgui.GetDrawData()

		// The window can shrink between ImGui's frame start and here, ImGui would then set a
		// viewport bigger than the swapchain.
		scale := draw_data.FramebufferScale
		draw_data.DisplaySize.x = min(draw_data.DisplaySize.x, f32(w) / scale.x)
		draw_data.DisplaySize.y = min(draw_data.DisplaySize.y, f32(h) / scale.y)

		imgui_gpu.PrepareDrawData(draw_data, cmd)

		target := sdl.GPUColorTargetInfo {
			texture     = swapchain,
			clear_color = {0.1, 0.0, 0.1, 1.0},
			load_op     = .CLEAR,
			store_op    = .STORE,
		}

		pass := sdl.BeginGPURenderPass(cmd, &target, 1, nil)
		sdl.BindGPUGraphicsPipeline(pass, r.pipeline)
		sdl.DrawGPUPrimitives(pass, 3, 1, 0, 0) // fullscreen triangle

		imgui_gpu.RenderDrawData(draw_data, cmd, pass)

		sdl.EndGPURenderPass(pass)
	}

	_ = sdl.SubmitGPUCommandBuffer(cmd)
}

// >-------------------------------------------------------------------- Systems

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

	Sorted_Edit :: struct {
		order:     i32,
		idx:       u32,
		transform: Transform,
		edit:      Edit,
	}

	sorted := make([dynamic]Sorted_Edit, context.temp_allocator)
	edit_query := ecs.query_make(stuff, {.Edit, .Transform}, {})

	for thing in ecs.query_iter(&edit_query) {
		edit := ecs.get_part(&edit_query, .Edit, Edit)
		transform := ecs.get_part(&edit_query, .Transform, Transform)
		append(&sorted, Sorted_Edit{edit.order, u32(thing.idx), transform, edit})
	}

	slice.sort_by(sorted[:], proc(a, b: Sorted_Edit) -> bool {
		return a.order != b.order ? a.order < b.order : a.idx < b.idx
	})

	edits: [MAX_EDITS]Edit_Gpu
	edit_count := 0
	patches: [MAX_TERRAIN_PATCHES]Terrain_Patch_Gpu
	patch_count := 0

	for e in sorted {
		if edit_count == MAX_EDITS do break

		patch, is_terrain := e.edit.primitive.(Terrain_Patch)
		if is_terrain {
			if patch_count == MAX_TERRAIN_PATCHES do continue
			patches[patch_count] = terrain_patch_gpu(e.transform, patch)
		}

		edits[edit_count] = edit_gpu(e.transform, e.edit, u32(patch_count))
		edit_count += 1
		if is_terrain do patch_count += 1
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
		edits[:edit_count],
		patches[:patch_count],
		lights[:light_count],
	)
}
