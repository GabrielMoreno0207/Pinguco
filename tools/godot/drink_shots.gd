extends Node3D
## Fotos dos fregueses sentados no balcão: descanso e o gole (copo na mão).
## Rodar: Godot --audio-driver Dummy --path C:\Pinguco res://tools/godot/drink_shots.tscn
## Salva em user://shots/drink_*.png e fecha.

var cam: Camera3D
var shot_dir := "user://shots"
var customers: Array[CustomerController] = []


func _ready() -> void:
	GameManager.set_meta("autotest", true)
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.3, 0.22, 0.18)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.7, 0.55)
	env.ambient_light_energy = 0.5
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 25, 0)
	sun.light_energy = 1.1
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 40
	add_child(cam)
	# balcão com as medidas do jogo: tampo em COUNTER_TOP, beirada em COUNTER_EDGE_Z
	var depth := 0.6
	Mats.box(self, Vector3(6.0, 0.05, depth), Vector3(0, Bar.COUNTER_TOP - 0.025, Bar.COUNTER_EDGE_Z - depth / 2.0), Color(0.55, 0.3, 0.15), false)
	Mats.box(self, Vector3(6.0, Bar.COUNTER_TOP - 0.05, 0.1), Vector3(0, (Bar.COUNTER_TOP - 0.05) / 2.0, Bar.COUNTER_EDGE_Z - 0.1), Color(0.4, 0.22, 0.12), false)
	var orders := OrderSystem.new()
	add_child(orders)
	var profiles := CustomerDatabase.all()
	for i in profiles.size():
		var s := Seat.new()
		s.index = i
		s.position = Vector3((i - (profiles.size() - 1) / 2.0) * 0.9, 0, Bar.SEAT_Z)
		# o que fica no balcão em cada lugar (como em scenes/bars/*.tscn, Lugares/LugarN)
		for prop: Array in [["peanut_bowl", Vector3(-0.3, 1.09, 0.28)], ["napkin_holder", Vector3(0.3, 1.09, 0.3)]]:
			var ps: PackedScene = load("res://assets/models/interior/%s.glb" % prop[0])
			if ps:
				var pn := ps.instantiate() as Node3D
				pn.position = Vector3(s.position.x, 0, 0) + prop[1]
				add_child(pn)
		var c := CustomerController.new()
		c.setup(profiles[i], "Teste %d" % i, s, orders, [] as Array[Vector3], [] as Array[Vector3])
		add_child(c)
		c.set_process(false)
		c.global_position = s.position
		c._seated = true
		c._sit_blend = 1.0
		c.state = CustomerController.State.THINKING
		customers.append(c)
	_run.call_deferred()


func _pose(drink_t: float) -> void:
	for f in 50:
		for c in customers:
			c._drink_anim = drink_t
			c._animate(1.0 / 60.0)
		await get_tree().process_frame


func _views(tag: String) -> void:
	for i in customers.size():
		var c := customers[i]
		for o in customers:
			o.visible = o == c
		var p := c.global_position + Vector3(0, 1.3, -0.1)
		cam.position = p + Vector3(1.5, 0.1, 0.0)
		cam.look_at(p)
		await _shot("drink_%s_%d_lado" % [tag, i])
		cam.position = p + Vector3(0.7, 0.3, -1.4)
		cam.look_at(p)
		await _shot("drink_%s_%d_frente" % [tag, i])
	for o in customers:
		o.visible = true


func _run() -> void:
	if OS.get_cmdline_user_args().has("--roupa"):
		await _clothes()
		get_tree().quit()
		return
	await _pose(0.0)
	for c in customers:
		var r := c.rig
		for h: Node3D in [r.hand_l, r.hand_r]:
			var tip := h.global_transform * Vector3(0, -0.1, 0)
			print("%s %s pulso dy=%.3f dz=%.3f ponta dy=%.3f dz=%.3f" % [c.profile.body, h.name,
				h.global_position.y - Bar.COUNTER_TOP, h.global_position.z - Bar.COUNTER_EDGE_Z,
				tip.y - Bar.COUNTER_TOP, tip.z - Bar.COUNTER_EDGE_Z])
			print("   vão palma-tampo=%.3f  x no lugar=%.3f" % [_lowest(h) - Bar.COUNTER_TOP, h.global_position.x - c.global_position.x])
	cam.position = Vector3(0, 1.9, 3.6)
	cam.look_at(Vector3(0, 1.2, 0))
	await _shot("drink_descanso_geral")
	await _views("descanso")
	var bev := BeverageDatabase.get_beverage(&"cerveja")
	for c in customers:
		c._start_drink(bev)
	for t: float in [0.05, 0.3, 0.95]:
		await _pose(t)
		await _views("gole%02d" % roundi(t * 100))
	get_tree().quit()


## Modo --roupa: um painel por freguês (user://shots/roupa_<i>.png) com 4 estados
## (descanso, falando, feliz, gole) nas linhas e 3 vistas de perto nas colunas (frente,
## lado, costas), para procurar pele atravessando, peças soltas e manchas piscando.
func _clothes() -> void:
	var bev := BeverageDatabase.get_beverage(&"cerveja")
	var tile := Vector2i(640, 400)
	for i in customers.size():
		var c := customers[i]
		for o in customers:
			o.visible = o == c
		var sheet := Image.create(tile.x * 3, tile.y * 4, false, Image.FORMAT_RGB8)
		for row in 4:
			c.state = CustomerController.State.ORDERING if row == 1 else CustomerController.State.THINKING
			c._talk = 3.0 if row == 1 else 0.0
			c._happy = 1.0 if row == 2 else 0.0
			if row == 3:
				c._start_drink(bev)
			await _pose(0.95 if row == 3 else 0.0)
			var p := c.rig.torso.global_position + Vector3(0, 0.38, 0)
			var cams := [p + Vector3(0.25, 0.12, -1.35), p + Vector3(1.35, 0.1, 0.05), p + Vector3(-0.6, 0.2, 1.2)]
			for col in 3:
				cam.position = cams[col]
				cam.look_at(p)
				for k in 3:
					await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				var w := img.get_width()
				var h := img.get_height()
				var cw := mini(w, h * tile.x / tile.y)
				img = img.get_region(Rect2i((w - cw) / 2, 0, cw, h))
				img.resize(tile.x, tile.y)
				sheet.blit_rect(img, Rect2i(Vector2i.ZERO, tile), Vector2i(col * tile.x, row * tile.y))
			if row == 3:
				c._finish_drink()
				c.state = CustomerController.State.THINKING
		sheet.save_png(shot_dir.path_join("roupa_%d.png" % i))
		print("[shot] roupa_%d (%s)" % [i, c.profile.body])


## Ponto mais baixo (y do mundo) das malhas presas na mão.
func _lowest(h: Node3D) -> float:
	var low := INF
	for m: Node in h.get_children():
		if m is MeshInstance3D:
			var mesh := (m as MeshInstance3D).mesh
			for si in mesh.get_surface_count():
				for v: Vector3 in mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
					low = minf(low, ((m as Node3D).global_transform * v).y)
	return low


func _shot(file: String) -> void:
	for k in 3:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot_dir.path_join(file + ".png"))
	print("[shot] ", file)
