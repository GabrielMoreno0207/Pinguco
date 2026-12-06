class_name LimeGame
extends MinigameScreen
## Corte de limões do bar fechado: os limões são jogados de baixo para cima e o jogador
## corta arrastando o mouse com o botão apertado (o rastro da faca aparece na tela).
## Cada limão cortado vale 1; vários num golpe só dão combo. Limão que cai inteiro custa uma
## vida, e cortar pimenta também (arde o olho). Três vidas; vai ficando mais rápido.

const GRAVITY := 5.2
const LIME_R := 0.055
const CHILI_R := 0.06
const LIVES := 3
const TRAIL_TIME := 0.13

var score := 0
var lives := LIVES
var elapsed := 0.0
var things: Array[Dictionary] = [] # {node, v: Vector3, spin: Vector3, chili: bool, r: float}
var _bits: Array[Dictionary] = [] # metades e respingos caindo: {node, v, spin, life}
var _next_spawn := 0.8
var _half: Vector2 # metade da área visível no plano z = 0 (m)
var _trail: Array[Dictionary] = [] # {p: Vector2, t: float}
var _cutting := false
var _stroke_hits := 0
var _stroke_t := 0.0
var _trail_view: _Trail
var _now := 0.0
var _swish_t := -1.0


func _init() -> void:
	kind = &"limoes"
	title = "CORTA-LIMÃO"
	higher_better = true
	help_text = "Segure o botão e arraste o mouse para cortar · não corte a pimenta!"


func _build() -> void:
	env.background_color = Color(0.2, 0.12, 0.08)
	cam.fov = 50
	cam.position = Vector3(0, 0, 3.2)
	cam.look_at(Vector3.ZERO)
	# parede de tábuas de madeira (fosca e de cor quente, para os limões verdes saltarem)
	var wall := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(14, 7)
	wall.mesh = q
	var wm := StandardMaterial3D.new()
	wm.albedo_texture = _plank_texture()
	wm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	wm.uv1_scale = Vector3(3.5, 1.0, 1)
	wm.roughness = 0.95
	wm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	wall.material_override = wm
	wall.position = Vector3(0, 0.5, -1.0)
	world.add_child(wall)
	# prateleira com potes ao fundo, fora do caminho dos limões (lá em cima, nos cantos)
	for sx: float in [-1.0, 1.0]:
		Mats.box(world, Vector3(1.3, 0.05, 0.22), Vector3(sx * 2.55, 1.1, -0.88), Color(0.3, 0.16, 0.08))
		for k in 3:
			var jar_c: Color = [Color(0.85, 0.55, 0.15), Color(0.55, 0.75, 0.3), Color(0.8, 0.3, 0.2)][k]
			Mats.box(world, Vector3(0.18, 0.26 - k * 0.04, 0.16), Vector3(sx * 2.55 + (k - 1) * 0.36, 1.25 - k * 0.02, -0.86), jar_c)
	# bancada de madeira no pé da tela, com a tábua, uns limões e a faca
	Mats.box(world, Vector3(14, 0.08, 1.2), Vector3(0, -1.3, -0.4), Color(0.55, 0.3, 0.15))
	Mats.box(world, Vector3(14, 0.6, 0.05), Vector3(0, -1.64, 0.2), Color(0.42, 0.22, 0.1))
	var board := (load("res://assets/models/interior/lime_board.glb") as PackedScene).instantiate() as Node3D
	board.position = Vector3(-1.9, -1.26, -0.35)
	board.scale = Vector3.ONE * 2.6
	board.rotation.y = 0.15
	world.add_child(board)
	for i in 5:
		var l := model("minigames/lime_leaf" if i == 2 else "minigames/lime_whole")
		l.scale = Vector3.ONE * 2.0
		l.position = Vector3(1.6 + (i % 3) * 0.2 - (0.1 if i > 2 else 0.0), -1.26 + LIME_R * 1.7 + (0.16 if i > 2 else 0.0), -0.45 + (i % 2) * 0.12)
		l.rotation = Vector3(PI / 2 + randf_range(-0.3, 0.3), randf() * TAU, 0)
		world.add_child(l)
	var half := model("minigames/lime_half")
	half.scale = Vector3.ONE * 2.0
	half.position = Vector3(2.3, -1.26 + 0.11, -0.3)
	half.rotation = Vector3(0.25, 0, 0.1)
	world.add_child(half)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 20, 0)
	sun.light_energy = 0.9
	world.add_child(sun)
	# luz quente no meio, onde os limões voam: o meio claro e os cantos mais escuros
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 0.6, 0.6)
	lamp.omni_range = 4.5
	lamp.light_energy = 1.4
	lamp.light_color = Color(1.0, 0.85, 0.6)
	world.add_child(lamp)
	_trail_view = _Trail.new()
	_trail_view.game = self
	_trail_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_trail_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_trail_view)
	move_child(_trail_view, 2)


## Tábuas verticais com veio (ruído esticado), frestas escuras e tom diferente em cada uma.
func _plank_texture() -> ImageTexture:
	var w := 512
	var h := 512
	var planks := 4
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.02
	noise.fractal_octaves = 3
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var base := Color(0.5, 0.29, 0.15)
	var pw := w / planks
	for x in w:
		var k := x / pw
		var tint: float = [1.0, 0.88, 1.06, 0.94][k]
		var edge := mini(x % pw, pw - 1 - x % pw)
		for y in h:
			# veio: ruído muito esticado na vertical
			var g := noise.get_noise_2d(x * 6.0, y * 0.35 + k * 300.0)
			var c: Color = base * tint
			c = c.lerp(Color(0.33, 0.17, 0.08), clampf(0.5 + g * 0.9, 0.0, 1.0) * 0.55)
			if edge < 3:
				c = c.darkened(0.55 - edge * 0.12)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _start() -> void:
	for t in things:
		t.node.queue_free()
	for b in _bits:
		b.node.queue_free()
	things.clear()
	_bits.clear()
	score = 0
	lives = LIVES
	elapsed = 0.0
	_next_spawn = 0.8
	_update_score()


func _update_score() -> void:
	var hearts := ""
	for i in LIVES:
		hearts += "●" if i < lives else "○"
	set_score(tr("Limões: %d   ·   Vidas: %s") % [score, hearts])


func _visible_half() -> Vector2:
	var h := tan(deg_to_rad(cam.fov / 2.0)) * cam.position.z
	var aspect := float(vp.size.x) / maxf(vp.size.y, 1.0)
	return Vector2(h * aspect, h)


## Joga um limão (ou pimenta) de baixo da tela; os testes usam direto.
func spawn(chili := false, x := INF) -> Dictionary:
	_half = _visible_half()
	var spread := minf(_half.x * 0.7, 2.4)
	var px := x if x != INF else randf_range(-spread, spread)
	var start := Vector3(px, -_half.y - 0.25, randf_range(-0.1, 0.1))
	var apex := randf_range(_half.y * 0.05, _half.y * 0.8)
	var vy := sqrt(2.0 * GRAVITY * (apex - start.y))
	var vx := clampf(-px * randf_range(0.15, 0.4), -1.2, 1.2) + randf_range(-0.3, 0.3)
	var n := model("minigames/chili" if chili else ("minigames/lime_leaf" if randf() < 0.25 else "minigames/lime_whole"))
	n.scale = Vector3.ONE * (2.1 if chili else 2.0)
	n.position = start
	n.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	world.add_child(n)
	var t := {"node": n, "v": Vector3(vx, vy, 0), "spin": Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-3, 3)),
		"chili": chili, "r": (CHILI_R if chili else LIME_R) * n.scale.x}
	things.append(t)
	AudioManager.play("lime_toss", 0.85 + randf() * 0.3, -8.0)
	return t


func _process(delta: float) -> void:
	_now += delta
	# o rastro da faca some sozinho
	while not _trail.is_empty() and _now - _trail[0].t > TRAIL_TIME:
		_trail.pop_front()
	_trail_view.queue_redraw()
	if running:
		elapsed += delta
		_next_spawn -= delta
		if _next_spawn <= 0.0:
			_spawn_wave()
	_move(delta)
	if _cutting:
		_track_knife()
	elif _stroke_hits > 0:
		_end_stroke()


func _spawn_wave() -> void:
	var k := clampf(elapsed / 75.0, 0.0, 1.0)
	_next_spawn = lerpf(1.5, 0.65, k) * randf_range(0.8, 1.2)
	var n := 1 + randi() % (1 + int(k * 3.0))
	for i in n:
		spawn(randf() < lerpf(0.08, 0.22, k) and i > 0 or (n == 1 and randf() < 0.06 * k))


func _move(delta: float) -> void:
	var bottom := -_visible_half().y - 0.5
	for i in range(things.size() - 1, -1, -1):
		var t: Dictionary = things[i]
		t.v.y -= GRAVITY * delta
		var n := t.node as Node3D
		n.position += t.v * delta
		n.rotation += t.spin * delta
		if t.v.y < 0.0 and n.position.y < bottom:
			things.remove_at(i)
			n.queue_free()
			if running and not t.chili:
				lives -= 1
				pop_text(tr("CAIU!"), to_screen(Vector3(n.position.x, -_visible_half().y * 0.8, 0)), UiTheme.RED)
				AudioManager.play("wrong", 0.9, -6.0)
				_update_score()
				_check_end()
	for i in range(_bits.size() - 1, -1, -1):
		var b: Dictionary = _bits[i]
		b.life -= delta
		var n := b.node as Node3D
		if b.has("v"):
			b.v.y -= GRAVITY * delta
			n.position += b.v * delta
			if b.has("axis"):
				# a metade gira no plano da tela (o corte continua de frente)
				n.basis = Basis(Vector3.BACK, b.spin.z * delta) * n.basis
			else:
				n.rotation += b.spin * delta
		if b.life <= 0.0 or n.position.y < bottom - 1.0:
			_bits.remove_at(i)
			n.queue_free()


func _check_end() -> void:
	if lives <= 0 and running:
		finish(tr("ACABOU A FACA!"), tr("%d limões cortados") % score, score)


## Corta tudo que o segmento da tela (de a até b) atravessa. Usado pelo mouse e pelos testes.
func slash(a: Vector2, b: Vector2) -> int:
	var hits := 0
	for i in range(things.size() - 1, -1, -1):
		var t: Dictionary = things[i]
		var n := t.node as Node3D
		var c := to_screen(n.position)
		var rad := to_screen(n.position + Vector3(t.r, 0, 0)).distance_to(c) + 6.0
		var close := Geometry2D.get_closest_point_to_segment(c, a, b)
		if close.distance_to(c) <= rad:
			things.remove_at(i)
			_cut(t, (b - a).normalized())
			hits += 1
	return hits


func _cut(t: Dictionary, dir2: Vector2) -> void:
	var n := t.node as Node3D
	var w := Vector3(dir2.x, -dir2.y, 0).normalized()
	if w.length_squared() < 0.5:
		w = Vector3.RIGHT
	var side := Vector3(-w.y, w.x, 0)
	var at := n.position
	n.queue_free()
	_splash(at, Color(0.9, 0.15, 0.05) if t.chili else Color(0.62, 0.88, 0.25))
	if t.chili:
		lives -= 1
		flash(Color(1, 0.1, 0.05), 0.18, 0.5)
		pop_text(tr("ARDEU O OLHO!"), to_screen(at), UiTheme.RED, 48)
		AudioManager.play("chili_burn")
		AudioManager.play("wrong", 1.0, -6.0)
		_update_score()
		_check_end()
		return
	score += 1
	_stroke_hits += 1
	_stroke_t = 0.0
	AudioManager.play("lime_squish", 0.9 + randf() * 0.25)
	# as duas metades se afastando, com o corte (o miolo com os gomos) virado meio para a
	# câmera, para aparecer
	for s: float in [1.0, -1.0]:
		var h := model("minigames/lime_half")
		h.scale = Vector3.ONE * 2.0
		var up := (-side * s * 0.55 + Vector3.BACK).normalized()
		var right := w - up * w.dot(up)
		right = right.normalized()
		h.basis = Basis(right, up, right.cross(up)).scaled(h.scale)
		h.position = at + side * s * 0.02
		world.add_child(h)
		_bits.append({"node": h, "v": t.v * 0.6 + side * s * 1.1 + Vector3(0, 0.6, 0),
			"spin": Vector3(0, 0, s * randf_range(1.5, 3.5)), "life": 3.0, "axis": true})
	_update_score()


## Respingo: gotinhas de suco voando.
func _splash(at: Vector3, color: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 18
	p.lifetime = 0.7
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.8
	p.gravity = Vector3(0, -GRAVITY, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var sm := SphereMesh.new()
	sm.radius = 0.012
	sm.height = 0.024
	sm.radial_segments = 6
	sm.rings = 3
	p.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = mat
	p.position = at
	world.add_child(p)
	p.emitting = true
	_bits.append({"node": p, "life": 1.0})



func _track_knife() -> void:
	var m := get_local_mouse_position()
	if not _trail.is_empty():
		var last: Vector2 = _trail[-1].p
		if last.distance_to(m) > 3.0 and running:
			slash(last, m)
			# o vento da faca: golpe rápido assobia (um por golpe, não a cada quadro)
			if last.distance_to(m) > 28.0 and _now - _swish_t > 0.22:
				_swish_t = _now
				AudioManager.play("knife_slash", 0.9 + randf() * 0.25, -4.0)
	if _trail.is_empty() or (_trail[-1].p as Vector2).distance_to(m) > 1.0:
		_trail.append({"p": m, "t": _now})
	_stroke_t += get_process_delta_time()
	if _stroke_hits > 0 and _stroke_t > 0.35:
		_end_stroke()


func _end_stroke() -> void:
	if _stroke_hits >= 3:
		score += _stroke_hits
		pop_text(tr("COMBO x%d! +%d") % [_stroke_hits, _stroke_hits], size * Vector2(0.5, 0.35), UiTheme.MUSTARD, 60)
		AudioManager.play("coin", 1.2)
		_update_score()
	_stroke_hits = 0


func _input(event: InputEvent) -> void:
	super(event)
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_cutting = event.pressed
		_trail.clear()
		_stroke_t = 0.0
		if not event.pressed and _stroke_hits > 0:
			_end_stroke()


## O rastro branco da faca (mais grosso na ponta mais nova).
class _Trail:
	extends Control
	var game: LimeGame

	func _draw() -> void:
		var pts: Array[Dictionary] = game._trail
		for i in range(1, pts.size()):
			var k := 1.0 - (game._now - (pts[i].t as float)) / LimeGame.TRAIL_TIME
			if k <= 0.0:
				continue
			# brilho largo por baixo e o fio da faca por cima
			draw_line(pts[i - 1].p, pts[i].p, Color(0.75, 1.0, 0.55, 0.28 * k), 10.0 + 26.0 * k, true)
			draw_line(pts[i - 1].p, pts[i].p, Color(1, 1, 0.95, 0.95 * k), 3.0 + 9.0 * k, true)
