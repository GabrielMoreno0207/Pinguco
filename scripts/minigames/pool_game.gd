class_name PoolGame
extends MinigameScreen
## Sinuca do bar fechado: limpar a mesa (10 bolas em triângulo) com o menor número de
## tacadas. Sem mãos na tela: só o taco, que gira em volta da bola branca seguindo o mouse,
## recua enquanto o botão está apertado (força vai e volta) e bate quando solta.
## Física própria no plano da mesa (bolas iguais, choque elástico, tabelas, caçapas);
## a mesa é o pool_table.glb (sem as bolas e o taco que vêm desenhados nele).

const R := 0.03
## Altura do centro das bolas (pano em 0.8 + 0.08, ver tools/blender/model_props.py).
const BALL_Y := 0.91
## Onde o centro da bola bate na tabela.
const LIM := Vector2(0.885 - R, 0.435 - R)
## Caçapas: centro e raio do buraco (os mesmos de POOL_POCKETS em tools/blender/model_props.py).
const POCKETS := [Vector2(-0.92, -0.47), Vector2(0.92, -0.47), Vector2(-0.92, 0.47), Vector2(0.92, 0.47),
	Vector2(0.0, -0.49), Vector2(0.0, 0.49)]
const POCKET_R := [0.068, 0.068, 0.068, 0.068, 0.064, 0.064]
## Onde as borrachas acabam (a boca das caçapas): perto do canto e no meio das compridas
## não há tabela, e a bola segue para o buraco.
const CORNER_MOUTH := 0.12
const SIDE_MOUTH := 0.066
const FRICTION := 0.55
const MAX_SPEED := 4.2
const CUSHION := 0.72
const CUE_START := Vector2(-0.5, 0.0)
const COLORS := [Color(1.0, 0.8, 0.1), Color(0.15, 0.3, 0.85), Color(0.85, 0.12, 0.1), Color(0.45, 0.15, 0.6),
	Color(1.0, 0.5, 0.1), Color(0.1, 0.55, 0.25), Color(0.5, 0.1, 0.12), Color(0.08, 0.08, 0.08),
	Color(1.0, 0.9, 0.45), Color(0.45, 0.6, 1.0)]

var balls: Array[Dictionary] = [] # {node, p: Vector2, v: Vector2, in: bool, cue: bool}
var shots := 0
var fouls := 0
var power := 0.0
var _charging := false
var _charge_t := 0.0
var _striking := false
var _aim := Vector2.RIGHT
var _cue_pivot: Node3D
var _cue: Node3D
var _ghost: MeshInstance3D
var _guide: MeshInstance3D
var _bar: ProgressBar
var _was_moving := false
var _potted_this_shot := 0
var _scratch := false
var _tray: _Tray


func _init() -> void:
	kind = &"sinuca"
	title = "SINUCA"
	higher_better = false
	help_text = "Mire com o mouse · segure o botão para dar força e solte para tacar"


func _build() -> void:
	env.background_color = Color(0.12, 0.07, 0.05)
	cam.fov = 48
	cam.position = Vector3(0, 2.35, 1.05)
	cam.look_at(Vector3(0, 0.8, 0.08))
	var table := model("props/pool_table")
	for n in ["ball_black", "ball_blue", "ball_green", "ball_maroon", "ball_orange", "ball_purple", "ball_red",
			"ball_white", "ball_yellow", "cue", "cue_butt"]:
		var c := table.get_node_or_null(n) as Node3D
		if c:
			c.visible = false
	world.add_child(table)
	_build_room()
	_cue_pivot = Node3D.new()
	world.add_child(_cue_pivot)
	_cue = model("minigames/pool_cue")
	_cue_pivot.add_child(_cue)
	_cue.rotation.x = deg_to_rad(-7) # o cabo um pouco levantado, como de verdade
	_ghost = MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = R
	gm.height = 2 * R
	_ghost.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.albedo_color = Color(1, 1, 1, 0.3)
	_ghost.material_override = gmat
	world.add_child(_ghost)
	_guide = MeshInstance3D.new()
	_guide.mesh = ImmediateMesh.new()
	_guide.material_override = gmat
	world.add_child(_guide)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(420, 26)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.offset_left = -210
	_bar.offset_right = 210
	_bar.offset_top = -96
	_bar.offset_bottom = -70
	_bar.max_value = 1.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiTheme.MUSTARD
	_bar.add_theme_stylebox_override("fill", fill)
	add_child(_bar)


## O salão em volta: piso de tábuas, tapete, parede com lambri e o suporte de tacos, o giz
## na tabela e a luz quente da luminária em cima do pano (o resto fica na penumbra).
func _build_room() -> void:
	env.ambient_light_energy = 0.32
	for i in 26:
		var shade := Color(0.3, 0.16, 0.08).lightened(0.05 * ((i * 7) % 3))
		Mats.box(world, Vector3(0.29, 0.02, 9.0), Vector3(-3.75 + i * 0.3, -0.01, 0), shade, false)
	Mats.box(world, Vector3(3.3, 0.012, 2.3), Vector3(0, 0.006, 0), Color(0.42, 0.08, 0.07), false)
	Mats.box(world, Vector3(3.1, 0.014, 2.1), Vector3(0, 0.008, 0), Color(0.58, 0.14, 0.1), false)
	Mats.box(world, Vector3(9, 3.2, 0.1), Vector3(0, 1.6, -1.75), Color(0.78, 0.5, 0.22), false)
	Mats.box(world, Vector3(9, 0.95, 0.05), Vector3(0, 0.475, -1.68), Color(0.32, 0.16, 0.07))
	Mats.box(world, Vector3(9, 0.05, 0.08), Vector3(0, 0.97, -1.66), Color(0.24, 0.11, 0.05))
	# suporte de tacos na parede, com quatro tacos em pé
	Mats.box(world, Vector3(0.7, 0.06, 0.08), Vector3(1.4, 1.42, -1.64), Color(0.24, 0.11, 0.05))
	Mats.box(world, Vector3(0.7, 0.06, 0.12), Vector3(1.4, 0.05, -1.6), Color(0.24, 0.11, 0.05))
	for i in 4:
		var c := model("minigames/pool_cue")
		c.position = Vector3(1.16 + i * 0.16, 1.47, -1.6)
		c.rotation = Vector3(PI / 2 - 0.02, 0, (i - 1.5) * 0.02)
		world.add_child(c)
	var chalk := model("minigames/chalk")
	chalk.position = Vector3(0.42, 0.925, -0.535)
	chalk.rotation.y = 0.4
	world.add_child(chalk)
	var lamp := SpotLight3D.new()
	world.add_child(lamp)
	lamp.look_at_from_position(Vector3(0, 2.2, 0), Vector3(0, 0, 0), Vector3.FORWARD)
	lamp.spot_angle = 48
	lamp.spot_attenuation = 0.6
	lamp.spot_range = 4.0
	lamp.light_energy = 5.0
	lamp.light_color = Color(1, 0.88, 0.62)
	lamp.shadow_enabled = true
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 1.6, 1.4)
	fill.light_energy = 0.5
	fill.omni_range = 4.0
	fill.light_color = Color(1, 0.8, 0.6)
	world.add_child(fill)
	_tray = _Tray.new()
	_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_tray.position.y = 92
	add_child(_tray)


func _start() -> void:
	_tray.potted.clear()
	_tray.queue_redraw()
	for b in balls:
		b.node.queue_free()
	balls.clear()
	shots = 0
	fouls = 0
	_striking = false
	_charging = false
	# triângulo de 4 fileiras com a bola preta no meio da terceira
	var k := 0
	var order := [1, 2, 3, 4, 8, 5, 6, 7, 9, 10]
	for row in 4:
		for j in row + 1:
			var p := Vector2(0.42 + row * R * 1.75, (j - row / 2.0) * R * 2.05)
			_add_ball(p, order[k])
			k += 1
	_add_ball(CUE_START, 0)
	_update_score()


## Bola número n (0 = branca), virada ao acaso (o número aparece em ângulos diferentes).
func _add_ball(p: Vector2, n: int) -> void:
	var node := model("minigames/pool_ball_%d" % n)
	node.position = Vector3(p.x, BALL_Y, p.y)
	node.basis = Basis(Quaternion.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU)))
	world.add_child(node)
	balls.append({"node": node, "p": p, "v": Vector2.ZERO, "in": false, "cue": n == 0, "n": n, "last": p})


func cue_ball() -> Dictionary:
	for b in balls:
		if b.cue:
			return b
	return {}


func moving() -> bool:
	for b in balls:
		if not b.in and b.v.length_squared() > 0.0:
			return true
	return false


func left() -> int:
	var n := 0
	for b in balls:
		if not b.cue and not b.in:
			n += 1
	return n


func _update_score() -> void:
	set_score(tr("Tacadas: %d   ·   Faltam %d") % [shots + fouls, left()])


## Taca a bola branca na direção `dir` com força 0..1 (o mouse chama; os testes também).
func shoot(dir: Vector2, strength: float) -> void:
	var cb := cue_ball()
	if cb.is_empty() or moving():
		return
	cb.v = dir.normalized() * MAX_SPEED * clampf(strength, 0.05, 1.0)
	shots += 1
	_potted_this_shot = 0
	_scratch = false
	_was_moving = true
	AudioManager.play("pool_cue", 0.9 + strength * 0.2, linear_to_db(0.45 + 0.55 * strength))
	_update_score()


func _process(delta: float) -> void:
	if not running:
		_bar.visible = false
		return
	var steps := 8
	for i in steps:
		_step(delta / steps)
	for b in balls:
		if not b.in:
			var node := b.node as Node3D
			# rola de verdade: gira em volta do eixo deitado, perpendicular ao caminho
			var moved: Vector2 = b.p - b.last
			var dist := moved.length()
			if dist > 0.00001:
				var axis := Vector3(moved.y, 0, -moved.x) / dist
				node.basis = Basis(axis, dist / R) * node.basis
				node.basis = node.basis.orthonormalized()
			node.position = Vector3(b.p.x, BALL_Y, b.p.y)
			b.last = b.p
	var now_moving := moving()
	if _was_moving and not now_moving:
		_was_moving = false
		_end_of_shot()
	_update_cue(delta, now_moving)


func _step(dt: float) -> void:
	for b in balls:
		if b.in:
			continue
		var sp: float = b.v.length()
		if sp > 0.0:
			sp = maxf(sp - FRICTION * dt, 0.0)
			b.v = b.v.normalized() * sp if sp > 0.004 else Vector2.ZERO
		b.p += b.v * dt
	# bola com bola: choque elástico de massas iguais
	for i in balls.size():
		var a: Dictionary = balls[i]
		if a.in:
			continue
		for j in range(i + 1, balls.size()):
			var c: Dictionary = balls[j]
			if c.in:
				continue
			var d: Vector2 = c.p - a.p
			var dist := d.length()
			if dist < 2 * R and dist > 0.0:
				var n := d / dist
				var push := (2 * R - dist) * 0.5
				a.p -= n * push
				c.p += n * push
				var rel: float = (a.v - c.v).dot(n)
				if rel > 0.0:
					var imp := n * rel * 0.96
					a.v -= imp
					c.v += imp
					if rel > 0.15:
						AudioManager.play("pool_clack", 0.92 + randf() * 0.16, linear_to_db(clampf(rel / 2.5, 0.06, 1.0)))
	# caçapas e tabelas
	for b in balls:
		if b.in:
			continue
		var best := -1
		var best_d := INF
		for k in POCKETS.size():
			var dd: float = b.p.distance_to(POCKETS[k])
			if dd < best_d:
				best_d = dd
				best = k
		# entra quando o centro passa da borda do buraco (ou já saiu da mesa pela boca)
		if best_d < POCKET_R[best] - R * 0.2 or absf(b.p.x) > 0.93 or absf(b.p.y) > 0.5:
			_pot(b, POCKETS[best])
			continue
		var in_corner_x := absf(b.p.y) > 0.47 - CORNER_MOUTH # na boca do canto, sem tabela curta
		var in_mouth_z := absf(b.p.x) > 0.92 - CORNER_MOUTH or absf(b.p.x) < SIDE_MOUTH
		for axis in 2:
			if (axis == 0 and in_corner_x) or (axis == 1 and in_mouth_z):
				continue
			if absf(b.p[axis]) > LIM[axis]:
				b.p[axis] = signf(b.p[axis]) * LIM[axis]
				if signf(b.v[axis]) == signf(b.p[axis]):
					b.v[axis] = -b.v[axis] * CUSHION
					if absf(b.v[axis]) > 0.2:
						AudioManager.play("pool_cushion", 0.9 + randf() * 0.2, linear_to_db(clampf(absf(b.v[axis]) / 2.5, 0.08, 0.9)))


func _pot(b: Dictionary, pocket: Vector2) -> void:
	b.in = true
	b.v = Vector2.ZERO
	var n := b.node as Node3D
	var tw := create_tween()
	tw.tween_property(n, "position", Vector3(pocket.x, BALL_Y - 0.02, pocket.y), 0.1)
	tw.tween_property(n, "position:y", BALL_Y - 0.12, 0.15)
	tw.tween_callback(func() -> void: n.visible = false)
	AudioManager.play("pool_pocket", 0.95 + randf() * 0.1)
	if b.cue:
		_scratch = true
	else:
		_potted_this_shot += 1
		_tray.potted.append(b.n)
		_tray.queue_redraw()
		pop_text(tr("CAÇAPA!"), to_screen(Vector3(pocket.x, BALL_Y, pocket.y)), UiTheme.GREEN)


func _end_of_shot() -> void:
	if _scratch:
		# branca na caçapa: falta (+1 tacada) e ela volta para a marca
		fouls += 1
		flash(Color(1, 0.3, 0.2), 0.25)
		pop_text(tr("FALTA! +1 tacada"), size / 2.0, UiTheme.RED, 48)
		var cb := cue_ball()
		cb.in = false
		cb.v = Vector2.ZERO
		cb.p = _free_spot(CUE_START)
		cb.last = cb.p
		(cb.node as Node3D).visible = true
		(cb.node as Node3D).position = Vector3(cb.p.x, BALL_Y, cb.p.y)
	elif _potted_this_shot >= 2:
		pop_text(tr("DUAS DE UMA VEZ!") if _potted_this_shot == 2 else tr("%d DE UMA VEZ!") % _potted_this_shot,
			size / 2.0, UiTheme.MUSTARD, 52)
	_update_score()
	if left() == 0:
		var total := shots + fouls
		finish(tr("MESA LIMPA!"), tr("%d tacadas") % total, total)


func _free_spot(want: Vector2) -> Vector2:
	var p := want
	for tries in 40:
		var ok := true
		for b in balls:
			if not b.in and not b.cue and b.p.distance_to(p) < 2.2 * R:
				ok = false
		if ok:
			return p
		p = want + Vector2(randf_range(-0.2, 0.2), randf_range(-0.3, 0.3))
	return p


func _update_cue(delta: float, now_moving: bool) -> void:
	var cb := cue_ball()
	var show: bool = not now_moving and not cb.is_empty() and not cb.in
	_cue_pivot.visible = show or _striking
	_ghost.visible = show
	_guide.visible = show
	_bar.visible = show and _charging
	if not show:
		return
	var at := Vector3(cb.p.x, BALL_Y, cb.p.y)
	if not _striking and not _charging:
		var hit: Variant = mouse_on_plane(Plane(Vector3.UP, BALL_Y))
		if hit != null:
			var d: Vector2 = Vector2((hit as Vector3).x, (hit as Vector3).z) - cb.p
			if d.length() > 0.02:
				_aim = d.normalized()
	if _charging:
		_charge_t += delta
		power = pingpong(_charge_t / 1.1, 1.0)
		_bar.value = power
	_cue_pivot.position = at
	_cue_pivot.look_at(at + Vector3(_aim.x, 0, _aim.y))
	if not _striking:
		_cue.position = Vector3(0, 0.0, 0.02 + (power * 0.22 if _charging else 0.0))
	_draw_guide(cb.p)


## Linha de mira até a primeira bola (com a bola-fantasma onde a branca encosta) ou tabela.
func _draw_guide(from: Vector2) -> void:
	var best := 3.0
	for b in balls:
		if b.in or b.cue:
			continue
		var rel: Vector2 = b.p - from
		var along := rel.dot(_aim)
		if along <= 0.0:
			continue
		var off2 := rel.length_squared() - along * along
		var rr := 4 * R * R
		if off2 < rr:
			best = minf(best, along - sqrt(rr - off2))
	for axis in 2:
		if absf(_aim[axis]) > 0.001:
			var t := (signf(_aim[axis]) * LIM[axis] - from[axis]) / _aim[axis]
			best = minf(best, t)
	var end := from + _aim * best
	_ghost.position = Vector3(end.x, BALL_Y, end.y)
	var im := _guide.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var seg := 0.03
	var t := 0.04
	while t < best - R:
		var a := from + _aim * t
		var b := from + _aim * minf(t + seg, best - R)
		im.surface_add_vertex(Vector3(a.x, BALL_Y, a.y))
		im.surface_add_vertex(Vector3(b.x, BALL_Y, b.y))
		t += seg * 2.0
	im.surface_end()


func _strike() -> void:
	_charging = false
	_striking = true
	var strength := maxf(power, 0.05)
	var tw := create_tween()
	tw.tween_property(_cue, "position:z", -0.005, 0.07).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: shoot(_aim, strength))
	tw.tween_property(_cue, "position:z", 0.05, 0.25).set_delay(0.1)
	tw.tween_callback(func() -> void:
		_striking = false
		power = 0.0)


func _input(event: InputEvent) -> void:
	super(event)
	if not running or moving() or _striking:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_charging = true
			_charge_t = 0.0
			power = 0.0
		elif _charging:
			_strike()


## As bolas já encaçapadas, numa fileira embaixo do título (como na canaleta da mesa).
class _Tray:
	extends Control
	var potted: Array[int] = []

	func _draw() -> void:
		var r := 17.0
		var w := potted.size() * (2 * r + 8)
		var font := UiTheme.body_font()
		for i in potted.size():
			var n := potted[i]
			var c := Vector2(-w / 2.0 + r + i * (2 * r + 8), r)
			var col: Color = PoolGame.COLORS[n - 1]
			draw_circle(c + Vector2(2, 3), r, Color(0, 0, 0, 0.35))
			draw_circle(c, r, Color(0.97, 0.96, 0.9) if n >= 9 else col)
			if n >= 9:
				draw_rect(Rect2(c.x - r * 0.95, c.y - r * 0.55, r * 1.9, r * 1.1), col)
			draw_circle(c, r * 0.5, Color(0.97, 0.96, 0.9))
			draw_arc(c, r, 0, TAU, 24, UiTheme.INK, 2.5, true)
			var t := str(n)
			var sz := font.get_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, -1, 14)
			draw_string(font, c + Vector2(-sz.x / 2.0, 5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiTheme.INK)
