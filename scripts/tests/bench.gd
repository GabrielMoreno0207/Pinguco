extends Node
## Benchmark de desempenho: mede FPS (sem vsync) em cada qualidade gráfica, de frente para
## o salão com fregueses e olhando as prateleiras.
##   godot --path pinguco -- --bench
##   godot --path pinguco --rendering-method gl_compatibility -- --bench   (compara)

func _ready() -> void:
	_run.call_deferred()


func _fps(label: String) -> void:
	await get_tree().create_timer(2.5).timeout
	if OS.get_cmdline_user_args().has("--shots"):
		DirAccess.make_dir_recursive_absolute("user://shots")
		var file := "user://shots/bench_%s_%s.png" % [RenderingServer.get_current_rendering_method(), label.replace(" ", "_")]
		get_viewport().get_texture().get_image().save_png(file)
	print("BENCH %-30s FPS=%d gpu=%.2fms prims=%d draws=%d proc=%.1fms meshes=%d" % [label, Engine.get_frames_per_second(),
		RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		get_tree().root.find_children("*", "MeshInstance3D", true, false).size()])


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var main := get_parent()
	main._start_shift()
	for i in 4:
		main.spawner.spawn()
	print("BENCH renderer=%s low_end=%s tela=%s gpu=%s" % [RenderingServer.get_current_rendering_method(), GameManager.low_end,
		get_viewport().get_visible_rect().size, RenderingServer.get_video_adapter_name()])
	for q in 3:
		Settings.quality = q
		GameManager.apply_quality()
		main.player.rotation.y = PI
		await _fps("q%d salão" % q)
		main.player.rotation.y = 0
		await _fps("q%d prateleiras" % q)
	get_tree().quit()
