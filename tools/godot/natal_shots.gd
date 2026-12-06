extends Node3D
## Fotos da decoração de época nos três pontos (rodar com `-- --natal` ou `--halloween`).
## Godot --audio-driver Dummy --path C:\Pinguco res://tools/godot/natal_shots.tscn -- --natal
## Salva em user://shots/epoca_<ponto>_<vista>.png e fecha.


func _ready() -> void:
	GameManager.set_meta("autotest", true)
	DirAccess.make_dir_recursive_absolute("user://shots")
	if OS.get_cmdline_user_args().has("--fechado"):
		GameManager.set_state(GameManager.State.CLOSED) # mostra as placas dos minijogos
	_run.call_deferred()


func _run() -> void:
	for id: StringName in [&"boteco", &"praia", &"rooftop"]:
		BarProgress.location = id # o Bar.setup lê o ponto atual (alvo de dardos, reformas)
		var bar := Bar.load_location(id)
		add_child(bar)
		bar.setup()
		var cam := Camera3D.new()
		cam.fov = 60
		add_child(cam)
		cam.current = true
		var views := {"pinheiro": [Vector3(-0.8, 1.6, 2.8), Vector3(0.35, 0.8, 5.4)],
			"salao": [Vector3(0, 1.8, 0.6), Vector3(-0.5, 1.6, 5.5)],
			"guirlanda": [Vector3(2.5, 1.8, 1.0), Vector3(5.8, 1.95, 2.4)],
			"balcao": [Vector3(-2.6, 1.6, 1.4), Vector3(-3.55, 1.1, 0.0)],
			"alvo": [Vector3(-2.8, 1.7, 0.9), Vector3(-5.5, 1.3, 0.3)],
			"alvo2": [Vector3(2.8, 1.7, 1.3), Vector3(5.3, 1.3, 1.6)],
			"alvo3": [Vector3(-2.4, 1.7, 2.8), Vector3(-5.2, 1.3, 0.15)]}
		for v: String in views:
			cam.position = views[v][0]
			cam.look_at(views[v][1])
			for k in 8:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("user://shots/epoca_%s_%s.png" % [id, v])
			print("[shot] epoca_%s_%s" % [id, v])
		bar.queue_free()
		cam.queue_free()
		await get_tree().process_frame
	get_tree().quit()
