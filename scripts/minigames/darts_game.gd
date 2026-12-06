class_name DartsGame
extends MinigameScreen
## Dardos do bar fechado: 3 rodadas de 3 dardos, soma dos pontos. A mira segue o mouse mas
## treme (o braço do pinguim já viu umas cervejas); clique lança o dardo, que voa em arco
## até o alvo. Pontuação de alvo de verdade: número do setor, triplo no anel de dentro,
## duplo no de fora, 25 no verde do centro e 50 na mosca.

## Raios dos anéis (m): mosca, 25, triplo (de/até), duplo (de/até). Ver dartboard() em
## tools/blender/model_props.py.
const RINGS := [0.00635, 0.016, 0.099, 0.107, 0.162, 0.170]
## Números a partir do 20 (em cima), no sentido horário.
const NUMBERS := [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5]
const BOARD := Vector3(0, 1.73, 0)
const ROUNDS := 3
const PER_ROUND := 3
## Quanto a mira treme (m no alvo).
const SWAY := 0.022

var score := 0
var thrown := 0
var _t := 0.0
var _aim := Vector2.ZERO
var _flying := false
var _darts: Array[Node3D] = []
var _cross: Control
var _round_label: Label
var _rounds: Array[int] = []
var _hits: Array[int] = []
var _flight_mats: Array[Material] = []
var _chalk_left: Label3D
var _chalk_right: Label3D
## O próximo dardo, parado na frente da câmera apontando para a mira.
var _ready_dart: Node3D
const FLIGHT_COLORS := [Color(0.9, 0.18, 0.14), Color(0.15, 0.4, 0.9), Color(0.1, 0.6, 0.3)]


func _init() -> void:
	kind = &"dardos"
	title = "DARDOS"
	higher_better = true
	help_text = "Mire com o mouse (a mão treme!) · clique para lançar"


## Pontos de um dardo que parou no ponto `p` do alvo (m, x para a direita e y para cima,
## a partir do centro) e o nome da jogada.
static func score_at(p: Vector2) -> Array:
	var r := p.length()
	if r <= RINGS[0]:
		return [50, "MOSCA!"]
	if r <= RINGS[1]:
		return [25, "25"]
	if r > RINGS[5]:
		return [0, "FORA"]
	var a := fposmod(rad_to_deg(atan2(p.x, p.y)) + 9.0, 360.0)
	var n: int = NUMBERS[int(a / 18.0) % 20]
	if r > RINGS[2] and r <= RINGS[3]:
		return [n * 3, "TRIPLO %d" % n]
	if r > RINGS[4]:
		return [n * 2, "DUPLO %d" % n]
	return [n, str(n)]


func _build() -> void:
	env.background_color = Color(0.1, 0.06, 0.05)
	cam.fov = 27
	cam.position = Vector3(0, 1.62, 2.37)
	cam.look_at(BOARD + Vector3(0, -0.03, 0))
	# parede de tábuas atrás do alvo
	for i in 13:
		var c := Color(0.42, 0.24, 0.13).lightened(0.06 * (i % 3))
		Mats.box(world, Vector3(0.24, 3.0, 0.03), Vector3(-1.5 + i * 0.25, 1.5, -0.085), c, false)
	var cabinet := model("minigames/dart_cabinet")
	cabinet.position = BOARD
	world.add_child(cabinet)
	var board := model("minigames/dartboard")
	board.position = BOARD
	world.add_child(board)
	# placar a giz nas lousas das portas abertas
	_chalk_left = _chalk(Vector3(-0.535, 0, 0.083), 0.2618)
	_chalk_right = _chalk(Vector3(0.535, 0, 0.083), -0.2618)
	# arandela quente em cima do armário
	var lamp := OmniLight3D.new()
	lamp.position = BOARD + Vector3(0, 0.55, 0.35)
	lamp.light_color = Color(1, 0.75, 0.45)
	lamp.light_energy = 0.8
	lamp.omni_range = 1.6
	world.add_child(lamp)
	_ready_dart = model("minigames/dart")
	world.add_child(_ready_dart)
	for i in 20:
		var a := PI / 2 - i * TAU / 20
		var l := Label3D.new()
		l.text = str(NUMBERS[i])
		l.font = UiTheme.title_font()
		l.font_size = 64
		l.pixel_size = 0.0006
		l.outline_size = 0
		l.modulate = Color(0.96, 0.92, 0.8)
		l.position = BOARD + Vector3(cos(a), sin(a), 0) * 0.197 + Vector3(0, 0, 0.003)
		world.add_child(l)
	var spot := SpotLight3D.new()
	world.add_child(spot)
	spot.look_at_from_position(BOARD + Vector3(0, 0.9, 1.0), BOARD)
	spot.spot_angle = 30
	spot.light_energy = 3.0
	spot.light_color = Color(1, 0.92, 0.75)
	spot.shadow_enabled = true
	_cross = _Crosshair.new()
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cross)
	_round_label = UiTheme.outlined(UiTheme.label("", 28, UiTheme.CREAM), UiTheme.INK, 8)
	_round_label.position = Vector2(32, 78)
	add_child(_round_label)


func _chalk(offset: Vector3, yaw: float) -> Label3D:
	var l := Label3D.new()
	l.font = UiTheme.body_font()
	l.font_size = 48
	l.pixel_size = 0.00072
	l.outline_size = 0
	l.modulate = Color(0.95, 0.95, 0.9, 0.88)
	l.line_spacing = 6
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.rotation.y = yaw
	l.position = BOARD + offset + Vector3(sin(yaw), 0, cos(yaw)) * 0.019
	world.add_child(l)
	return l


func _update_chalk() -> void:
	var lines := tr("PLACAR") + "
"
	for i in ROUNDS:
		lines += "
%s %d   %s" % [tr("R"), i + 1, str(_rounds[i]) if i < _rounds.size() else "--"]
	lines += "

%s  %d" % [tr("TOTAL"), score]
	_chalk_left.text = lines
	var best: Variant = BarProgress.records.get(kind)
	_chalk_right.text = tr("RECORDE") + "

" + (str(best) if best != null else "--")


func _start() -> void:
	score = 0
	thrown = 0
	_rounds.clear()
	_hits.clear()
	_flying = false
	_clear_darts()
	_update_score()


func _clear_darts() -> void:
	for d in _darts:
		d.queue_free()
	_darts.clear()


func _update_score() -> void:
	set_score(tr("Pontos: %d") % score)
	_update_chalk()
	if thrown >= ROUNDS * PER_ROUND:
		_round_label.text = tr("Fim das rodadas")
		return
	_round_label.text = tr("Rodada %d/%d · dardo %d/%d") % [thrown / PER_ROUND + 1, ROUNDS, thrown % PER_ROUND + 1, PER_ROUND]


## Ponto do alvo onde a mira está agora (mouse + tremida).
func aim_point() -> Vector2:
	var sway := Vector2(sin(_t * 1.7) + 0.5 * sin(_t * 4.3 + 1.0), cos(_t * 1.3) + 0.5 * sin(_t * 3.7)) * SWAY * 0.67
	return _aim + sway


func _process(delta: float) -> void:
	_t += delta
	var hit: Variant = mouse_on_plane(Plane(Vector3.BACK, 0.0))
	if hit != null:
		_aim = Vector2((hit as Vector3).x - BOARD.x, (hit as Vector3).y - BOARD.y)
	var ap := aim_point()
	_cross.visible = running and not _flying
	_cross.position = to_screen(BOARD + Vector3(ap.x, ap.y, 0))
	# o dardo da vez fica na frente da câmera, apontado para a mira e balançando com ela
	_ready_dart.visible = running and not _flying
	if _ready_dart.visible:
		_ready_dart.position = cam.position + Vector3(0.12 + ap.x * 0.15, -0.085 + ap.y * 0.15, -0.42)
		_ready_dart.look_at(BOARD + Vector3(ap.x, ap.y, 0))
		_tint(_ready_dart)


## Lança um dardo no ponto `target` do alvo (o clique chama; os testes também).
func throw_at(target: Vector2) -> void:
	if _flying or not running:
		return
	_flying = true
	var land := target + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 0.004
	var d := model("minigames/dart")
	world.add_child(d)
	_tint(d)
	_darts.append(d)
	var from := _ready_dart.position
	var to := BOARD + Vector3(land.x, land.y, 0.0)
	AudioManager.play("dart_throw", 0.9 + randf() * 0.2, -3.0)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		var p := from.lerp(to, k) + Vector3(0, sin(k * PI) * 0.18, 0)
		d.position = p
		# aponta para onde está indo (o -z do dardo é a ponta)
		var k2 := minf(k + 0.05, 1.0)
		var ahead := from.lerp(to, k2) + Vector3(0, sin(k2 * PI) * 0.18, 0)
		if k < 0.95:
			d.look_at(ahead), 0.0, 1.0, 0.32)
	tw.tween_callback(func() -> void: _landed(d, land))


func _landed(d: Node3D, p: Vector2) -> void:
	# a ponta entra 1,2 cm no alvo (fora dele, fica espetada na parede de tábuas)
	var res := score_at(p)
	var pts: int = res[0]
	d.position = BOARD + Vector3(p.x, p.y, -0.012 if p.length() < 0.225 else -0.05)
	d.rotation = Vector3(deg_to_rad(randf_range(-8, -3)), deg_to_rad(randf_range(-6, 6)), 0)
	AudioManager.play("dart_hit", 1.0 if p.length() < 0.225 else 0.7)
	score += pts
	_hits.append(pts)
	thrown += 1
	var col := UiTheme.GREEN if pts >= 40 else (UiTheme.MUSTARD if pts > 0 else UiTheme.RED)
	pop_text("%s  +%d" % [tr(res[1]), pts] if pts > 0 else tr("FORA!"), to_screen(d.position) + Vector2(0, -40), col,
		56 if pts >= 50 else 40)
	if pts == 50:
		AudioManager.play("correct", 1.2)
	if thrown % PER_ROUND == 0:
		var sum := 0
		for k in range(thrown - PER_ROUND, thrown):
			sum += _hits[k]
		_rounds.append(sum)
	_update_score()
	var tw := create_tween()
	tw.tween_interval(0.45)
	if thrown >= ROUNDS * PER_ROUND:
		tw.tween_callback(func() -> void:
			_flying = false
			finish(tr("FIM DAS RODADAS!"), tr("%d pontos") % score, score))
	elif thrown % PER_ROUND == 0:
		# fim da rodada: tira os dardos do alvo
		tw.tween_interval(0.6)
		tw.tween_callback(func() -> void:
			_clear_darts()
			_flying = false
			pop_text(tr("RODADA %d") % (thrown / PER_ROUND + 1), size / 2.0, UiTheme.CREAM, 60))
	else:
		tw.tween_callback(func() -> void: _flying = false)


func _input(event: InputEvent) -> void:
	super(event)
	if running and event is InputEventMouseButton and event.pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		throw_at(aim_point())


## Penas na cor da rodada (vermelho, azul, verde).
func _tint(d: Node3D) -> void:
	var f := d.get_node_or_null("flight") as MeshInstance3D
	if f:
		var i := mini(thrown / PER_ROUND, ROUNDS - 1)
		if _flight_mats.is_empty():
			for c: Color in FLIGHT_COLORS:
				_flight_mats.append(Mats.toon(c, false))
		if f.material_override != _flight_mats[i]:
			f.material_override = _flight_mats[i]


## Mira redonda desenhada na tela.
class _Crosshair:
	extends Control

	func _draw() -> void:
		draw_arc(Vector2.ZERO, 16, 0, TAU, 32, Color(1, 1, 1, 0.9), 3.0, true)
		draw_arc(Vector2.ZERO, 16, 0, TAU, 32, Color(0, 0, 0, 0.5), 1.0, true)
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(d * 8, d * 24, Color(1, 1, 1, 0.9), 2.5, true)
		draw_circle(Vector2.ZERO, 2.5, Color(1, 0.2, 0.15))
