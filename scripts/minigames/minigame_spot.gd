class_name MinigameSpot
extends Interactable
## Onde se começa um minijogo com o bar fechado: a mesa de sinuca, o alvo de dardos na
## parede, a tábua de limões da bancada e a mesa de pôquer (rooftop). No expediente não
## responde (tem freguês esperando).
## Montado por MinigameSpot.place_all (chamado no Bar.setup).

const NAMES := {&"sinuca": "Jogar sinuca", &"dardos": "Jogar dardos", &"limoes": "Cortar limões (minijogo)",
	&"poquer": "Jogar pôquer"}
## Alvo de dardos de cada ponto: posição do centro, para onde ele olha (giro em y) e se fica
## num pedestal (onde não há parede boa: a praia é aberta e o rooftop tem parapeito de vidro).
const DARTBOARD := {
	&"boteco": [Vector3(-5.95, 1.73, 3.1), PI / 2, false], # parede do salão, ao lado do placar
	&"praia": [Vector3(-5.2, 1.73, 0.15), PI / 2, true],
	&"rooftop": [Vector3(5.3, 1.73, 1.6), -PI / 2, true],
}

## Placa que flutua sobre o ponto com o bar fechado, para achar o minijogo de longe.
const SIGNS := {&"sinuca": "SINUCA", &"dardos": "DARDOS", &"limoes": "CORTA-LIMÃO", &"poquer": "PÔQUER"}
## Altura da placa acima do ponto (em metros, no mundo).
const SIGN_UP := {&"sinuca": 1.25, &"dardos": 0.5, &"limoes": 0.55, &"poquer": 1.3}

var kind: StringName
var _sign: Label3D
var _sign_y := 0.0
var _t := 0.0


static func place_all(bar: Node3D, location: StringName) -> void:
	var table := bar.get_node_or_null("Salao/Sinuca/PoolTable") as Node3D
	if table:
		_make(bar, &"sinuca", table, Vector3(2.3, 0.6, 1.4), Vector3(0, 0.75, 0))
		_rack_balls(table)
	var poker := bar.get_node_or_null("Salao/Poquer/PokerTable") as Node3D
	if poker:
		_make(bar, &"poquer", poker, Vector3(1.95, 0.5, 1.25), Vector3(0, 0.55, 0))
	var limes := bar.get_node_or_null("Bancada/LimeBoard") as Node3D
	if limes:
		_make(bar, &"limoes", limes, Vector3(0.42, 0.15, 0.3), Vector3(0, 0.05, 0))
	if DARTBOARD.has(location):
		var spot: Array = DARTBOARD[location]
		var board := (load("res://assets/models/minigames/dartboard.glb") as PackedScene).instantiate() as Node3D
		board.name = "AlvoDardos"
		board.position = spot[0]
		board.rotation.y = spot[1]
		board.add_to_group(&"dinamico") # fica fora da junção de malhas: acende ao mirar
		board.add_child((load("res://assets/models/minigames/dart_cabinet.glb") as PackedScene).instantiate())
		if spot[2]:
			board.add_child((load("res://assets/models/minigames/dart_stand.glb") as PackedScene).instantiate())
		var decor := bar.get_node_or_null("Decoracao")
		(decor if decor else bar).add_child(board)
		_make(bar, &"dardos", board, Vector3(0.5, 0.5, 0.12), Vector3.ZERO)


## Troca as bolas lisas do modelo da mesa pelas numeradas (PoolBall), arrumadas no
## triângulo como no começo da partida, e a branca na marca. Mesmas medidas do PoolGame.
static func _rack_balls(table: Node3D) -> void:
	for c in table.get_children():
		if String(c.name).begins_with("ball_"):
			(c as Node3D).visible = false
	var order := [1, 2, 3, 4, 8, 5, 6, 7, 9, 10]
	var k := 0
	for row in 4:
		for j in row + 1:
			var b := PoolBall.make(order[k], PoolGame.R)
			b.position = Vector3(0.42 + row * PoolGame.R * 1.75, PoolGame.BALL_Y, (j - row / 2.0) * PoolGame.R * 2.05)
			b.rotation = Vector3(0, randf() * TAU, 0)
			table.add_child(b)
			k += 1
	var cue := PoolBall.make(0, PoolGame.R)
	cue.position = Vector3(PoolGame.CUE_START.x, PoolGame.BALL_Y, PoolGame.CUE_START.y)
	table.add_child(cue)


static func _make(bar: Node3D, kind: StringName, target: Node3D, box: Vector3, offset: Vector3) -> void:
	var s := MinigameSpot.new()
	s.kind = kind
	s.name = "Minijogo_" + String(kind)
	s.setup_shape(box, offset)
	s.highlight_root = target
	target.get_parent().add_child(s)
	s.transform = target.transform


func _ready() -> void:
	# no expediente o ponto nem existe para a mira (a tábua de limões fica no meio do preparo)
	GameManager.state_changed.connect(func(_s: GameManager.State) -> void: _sync())
	_sign = Label3D.new()
	_sign.text = "%s
▼" % tr(SIGNS[kind])
	_sign.font = UiTheme.title_font()
	_sign.font_size = 72
	_sign.pixel_size = 0.0028
	_sign.modulate = UiTheme.MUSTARD
	_sign.outline_modulate = UiTheme.INK
	_sign.outline_size = 22
	_sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sign.no_depth_test = true # aparece mesmo atrás de parede/mesa, como um marcador
	_sign.fixed_size = false
	_sign.top_level = true
	add_child(_sign)
	_sync()
	_place_sign.call_deferred() # o bar pode ainda não estar na árvore (Bar.setup)


func _place_sign() -> void:
	if not is_inside_tree():
		return
	var target := highlight_root if highlight_root else self
	var at := target.global_position
	_sign_y = at.y + float(SIGN_UP[kind])
	_sign.global_position = Vector3(at.x, _sign_y, at.z)


func _sync() -> void:
	var closed := GameManager.is_closed()
	collision_layer = LAYER if closed or GameManager.state == GameManager.State.MINIGAME else 0
	if _sign:
		_sign.visible = closed
		set_process(closed)


func _process(delta: float) -> void:
	_t += delta
	if _sign_y == 0.0:
		return
	_sign.global_position.y = _sign_y + sin(_t * 2.6) * 0.05


func get_prompt(_player: PlayerController) -> String:
	return NAMES[kind] if GameManager.is_closed() else ""


func interact(_player: PlayerController) -> void:
	AudioManager.play("ui_click")
	GameManager.minigame_requested.emit(kind)
