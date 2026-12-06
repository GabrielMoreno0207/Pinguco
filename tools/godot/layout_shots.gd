extends Node3D
## Fotos do salão de cada ponto, com o bar fechado (placas dos minijogos à vista), para
## revisar o layout. Rodar como cena:
## Godot --audio-driver Dummy --path C:\Pinguco res://tools/godot/layout_shots.tscn [-- --so=boteco]
## Salva em user://shots/layout_<ponto>_<vista>.png e fecha.

const VIEWS := {
	"geral": [Vector3(0.0, 2.6, 5.2), Vector3(0.0, 1.0, -0.5)],
	"esq": [Vector3(3.5, 2.0, 4.8), Vector3(-5.0, 1.2, 1.0)],
	"dir": [Vector3(-3.5, 2.0, 4.8), Vector3(5.0, 1.2, 1.0)],
	"fundo": [Vector3(0.0, 1.7, 1.4), Vector3(0.0, 1.6, -3.0)],
	"porta": [Vector3(0.0, 1.8, 0.8), Vector3(0.0, 1.4, 6.0)],
	"sinuca": [Vector3(0.5, 2.2, 2.2), Vector3(3.0, 0.8, 3.5)],
	"cima": [Vector3(0.0, 9.0, 2.0), Vector3(0.0, 0.0, 2.01)],
}
## Closes do boteco (só com --closes).
const CLOSES := {
	"tacos": [Vector3(-2.6, 1.4, 4.9), Vector3(-2.6, 1.25, 6.2)],
	"trofeus": [Vector3(4.4, 1.8, 3.55), Vector3(6.0, 1.75, 3.55)],
	"dardos": [Vector3(-3.6, 1.7, 2.6), Vector3(-6.0, 1.6, 2.6)],
	"bolas": [Vector3(-1.75, 1.45, 4.35), Vector3(-2.2, 0.9, 4.1)],
}


func _ready() -> void:
	GameManager.set_meta("autotest", true)
	SignFit.debug = true
	DirAccess.make_dir_recursive_absolute("user://shots")
	GameManager.set_state(GameManager.State.CLOSED)
	_run.call_deferred()


func _run() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="):
			only = a.substr(5)
	for id: StringName in [&"boteco", &"praia", &"rooftop"]:
		if only != "" and String(id) != only:
			continue
		BarProgress.location = id
		var bar := Bar.load_location(id)
		add_child(bar)
		bar.setup()
		var cam := Camera3D.new()
		cam.fov = 70
		add_child(cam)
		cam.current = true
		var views: Dictionary = CLOSES if OS.get_cmdline_user_args().has("--closes") else VIEWS
		for v: String in views:
			cam.position = views[v][0]
			cam.look_at(views[v][1], Vector3.FORWARD if v == "cima" else Vector3.UP)
			# de cima: ortográfica, com o plano de corte abaixo do teto (planta do salão)
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL if v == "cima" else Camera3D.PROJECTION_PERSPECTIVE
			cam.size = 10.5
			cam.near = 6.3 if v == "cima" else 0.05
			for k in 8:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("user://shots/layout_%s_%s.png" % [id, v])
			print("[shot] layout_%s_%s" % [id, v])
		bar.queue_free()
		cam.queue_free()
		await get_tree().process_frame
	get_tree().quit()
