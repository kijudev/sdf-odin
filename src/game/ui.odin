package game

import "../../libs/ecs"
import imgui "../../libs/imgui"
import imgui_sdl "../../libs/imgui/imgui_impl_sdl3"
import imgui_gpu "../../libs/imgui/imgui_impl_sdlgpu3"
import sdl "vendor:sdl3"

// >------------------------------------------------------------------- Ui Stash

// ImGui itself is global state, so every ui system writes this stash to stay in order.
Ui :: struct {
	show_demo:      bool,
	wants_keyboard: bool,
}

get_ui :: proc(stuff: Stuff) -> Ui {
	return ecs.get_stash(stuff, .Ui, Ui)
}

ui_init :: proc(device: ^sdl.GPUDevice, window: ^sdl.Window) {
	imgui.CHECKVERSION()
	imgui.CreateContext()
	imgui.StyleColorsDark()

	imgui_sdl.InitForSDLGPU(window)
	init_info := imgui_gpu.InitInfo {
		Device            = device,
		ColorTargetFormat = sdl.GetGPUSwapchainTextureFormat(device, window),
		MSAASamples       = ._1,
	}

	imgui_gpu.Init(&init_info)
}

ui_destroy :: proc() {
	imgui_gpu.Shutdown()
	imgui_sdl.Shutdown()
	imgui.DestroyContext()
}

// >-------------------------------------------------------------------- Systems

// Feeds events to ImGui and drops the ones it captured.
// Stage:  Input.
// Reads:  -.
// Writes: Ui, Events.
ui_begin_system :: proc(stuff: Stuff) {
	ui := ecs.write_stash(stuff, .Ui, Ui)
	list := &ecs.write_stash(stuff, .Events, Events).list
	io := imgui.GetIO()

	kept := 0
	for &ev in list {
		imgui_sdl.ProcessEvent(&ev)

		#partial switch ev.type {
		case .MOUSE_MOTION, .MOUSE_BUTTON_DOWN, .MOUSE_BUTTON_UP, .MOUSE_WHEEL:
			if io.WantCaptureMouse do continue
		case .KEY_DOWN, .KEY_UP, .TEXT_INPUT:
			if io.WantCaptureKeyboard do continue
		}

		list[kept] = ev
		kept += 1
	}

	resize(list, kept)

	imgui_gpu.NewFrame()
	imgui_sdl.NewFrame()
	imgui.NewFrame()

	ui.wants_keyboard = io.WantCaptureKeyboard
}

// Stage:  Update.
// Reads:  -.
// Writes: Ui, Light.
ui_system :: proc(stuff: Stuff) {
	ui := ecs.write_stash(stuff, .Ui, Ui)

	imgui.SetNextWindowPos({10, 10}, .FirstUseEver)
	if imgui.Begin("Scene") {
		io := imgui.GetIO()
		imgui.Text("%.1f fps (%.2f ms)", f64(io.Framerate), f64(1000 / io.Framerate))
		imgui.Checkbox("Demo window", &ui.show_demo)

		imgui.SeparatorText("Lights")
		query := ecs.query_make(stuff, {.Light}, {})
		id: i32
		for _ in ecs.query_iter(&query) {
			light := ecs.write_part(&query, .Light, Light)

			imgui.PushIDInt(id)
			imgui.ColorEdit3(light.kind == .Directional ? "Sun" : "Point", &light.color)
			imgui.SliderFloat("Intensity", &light.intensity, 0, 10)
			imgui.PopID()
			id += 1
		}
	}
	imgui.End()

	if ui.show_demo do imgui.ShowDemoWindow(&ui.show_demo)
}
