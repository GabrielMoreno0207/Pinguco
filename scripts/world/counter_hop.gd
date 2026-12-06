class_name CounterHop
extends Interactable
## Com o bar fechado o barman pode pular o balcão para ir ao salão (sinuca, dardos) e voltar.
## Fica na ponta direita do balcão. No salão, uma cerca invisível segura o jogador dentro do
## bar (a praia não tem parede); quando o bar abre, quem estiver no salão volta para trás do
## balcão. Montado por CounterHop.place (chamado no Bar.setup).

## Ponta do balcão onde se pula (todos os pontos têm o balcão no mesmo lugar).
const SPOT := Vector3(3.5, 1.05, 0.0)
## Onde o jogador cai de cada lado.
const BEHIND_Z := -0.85
const FRONT_Z := 0.9
## Limites do salão com o bar fechado (a cerca invisível).
const HALL_X := 5.95
const HALL_FRONT_Z := 6.1

var spawn := Vector3(0, 0.05, -1.1)
var _fence: StaticBody3D
var _sign: Label3D
var _hopping := false


static func place(bar: Node3D, player_spawn: Vector3) -> void:
	var h := CounterHop.new()
	h.name = "PularBalcao"
	h.spawn = player_spawn
	h.setup_shape(Vector3(0.8, 0.35, 0.8), Vector3(0, 0.15, 0))
	bar.add_child(h)
	h.position = SPOT


func _ready() -> void:
	_fence = StaticBody3D.new()
	_fence.name = "CercaSalao"
	_fence.top_level = true
	add_child(_fence)
	for b: Array in [[Vector3(0.1, 3, 6.5), Vector3(-HALL_X, 1.5, 2.9)], [Vector3(0.1, 3, 6.5), Vector3(HALL_X, 1.5, 2.9)],
			[Vector3(12, 3, 0.1), Vector3(0, 1.5, HALL_FRONT_Z)]]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = b[0]
		cs.shape = box
		cs.position = b[1]
		_fence.add_child(cs)
	_sign = Label3D.new()
	_sign.text = "%s\n▼" % tr("PULAR O BALCÃO")
	_sign.font = UiTheme.title_font()
	_sign.font_size = 56
	_sign.pixel_size = 0.0025
	_sign.modulate = UiTheme.CREAM
	_sign.outline_modulate = UiTheme.INK
	_sign.outline_size = 18
	_sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sign.position = Vector3(0, 0.55, 0)
	add_child(_sign)
	GameManager.state_changed.connect(func(_s: GameManager.State) -> void: _sync())
	_sync()


func _sync() -> void:
	var closed := GameManager.is_closed()
	collision_layer = LAYER if closed else 0
	_sign.visible = closed
	_fence.process_mode = Node.PROCESS_MODE_INHERIT if closed else Node.PROCESS_MODE_DISABLED
	_fence.collision_layer = 1 if closed else 0
	# abriu o bar com o barman no salão: volta para trás do balcão
	if GameManager.state == GameManager.State.PLAYING:
		var p := get_tree().get_first_node_in_group("player") as PlayerController
		if p and p.global_position.z > 0.0:
			p.global_position = spawn
			p.velocity = Vector3.ZERO


func get_prompt(player: PlayerController) -> String:
	if not GameManager.is_closed() or _hopping:
		return ""
	return tr("Pular o balcão (ir ao salão)") if player.global_position.z < 0.0 else tr("Pular o balcão (voltar)")


func interact(player: PlayerController) -> void:
	if _hopping:
		return
	_hopping = true
	var from := player.global_position
	var to_z := FRONT_Z if from.z < 0.0 else BEHIND_Z
	var to := Vector3(clampf(from.x, SPOT.x - 0.3, SPOT.x + 0.3), from.y, to_z)
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	AudioManager.play("thud", 1.4, -8.0)
	var tw := player.create_tween()
	tw.tween_method(func(t: float) -> void:
		player.global_position = from.lerp(to, t) + Vector3(0, sin(t * PI) * 1.25, 0), 0.0, 1.0, 0.55) \
		.set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		player.set_physics_process(true)
		AudioManager.play("thud", 0.9, -6.0)
		_hopping = false)
