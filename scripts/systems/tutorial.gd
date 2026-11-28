class_name Tutorial
extends Node
## Primeiro turno guiado. Enquanto ele dura o relógio do bar fica parado, a paciência
## congelada e só entra UM freguês (um tiozão que pede cerveja). Cada passo mostra um
## cartão na tela e uma seta quicando em cima do que usar; o passo avança sozinho quando
## o jogador faz o que foi pedido. No fim o turno normal começa.
## Pode ser pulado pela pausa (PULAR TUTORIAL). Fica salvo em BarProgress.tutorial_done.

signal finished

enum Step { MOVE, WAIT_ORDER, GLASS, PLACE, BOTTLE, POUR, RETURN_BOTTLE, TAKE, DELIVER, INFO_BREATH, INFO_CLUES, INFO_MENU, DONE }

const FIRST_ORDER := &"cerveja"
## Tempo de cada cartão informativo no fim.
const INFO_TIME := 7.0

var bar: Bar
var player: PlayerController
var spawner: CustomerSpawner
var shift: ShiftManager
var order_system: OrderSystem
var challenge: BarChallenge

var step: Step = Step.MOVE
var customer: CustomerController

var _layer: CanvasLayer
var _card: PanelContainer
var _count: Label
var _text: Label
var _arrow: Node3D
var _start_pos := Vector3.ZERO
var _start_yaw := 0.0
var _timer := 0.0
var _station: PrepStation
var _served := false


func start() -> void:
	shift.hold = true
	order_system.frozen = true
	challenge.enabled = false
	_start_pos = player.global_position
	_start_yaw = player.rotation.y
	_build_card()
	_build_arrow()
	order_system.order_closed.connect(_on_order_closed)
	Controls.device_changed.connect(_refresh_text)
	Controls.bindings_changed.connect(_refresh_text)
	Settings.changed.connect(_refresh_text)
	_go(Step.MOVE)


func is_active() -> bool:
	return step != Step.DONE


## Pula o resto: solta o turno normal na hora.
func skip() -> void:
	if step == Step.DONE:
		return
	_finish()


func _process(delta: float) -> void:
	if step == Step.DONE:
		return
	_card.visible = GameManager.is_playing()
	_arrow.visible = _card.visible and _arrow.has_meta("on")
	_animate_arrow(delta)
	if not GameManager.is_playing():
		return
	var h := player.held
	match step:
		Step.MOVE:
			var moved := player.global_position.distance_to(_start_pos) > 1.2
			var looked := absf(angle_difference(player.rotation.y, _start_yaw)) > 0.6
			if moved and looked:
				_go(Step.WAIT_ORDER)
		Step.WAIT_ORDER:
			if customer and customer.current_order() != null:
				_go(Step.GLASS)
		Step.GLASS:
			if h.is_empty_glass() or _glass_station() != null:
				_go(Step.PLACE)
		Step.PLACE:
			_station = _glass_station()
			if _station:
				_go(Step.BOTTLE)
			elif not h.is_empty_glass():
				_go(Step.GLASS)
		Step.BOTTLE:
			if _ready_station():
				_go(Step.RETURN_BOTTLE)
			elif h.is_bottle() and h.beverage.id == FIRST_ORDER:
				_go(Step.POUR)
			elif _glass_station() == null:
				_go(Step.GLASS)
		Step.POUR:
			if _ready_station():
				_station = _ready_station()
				_go(Step.RETURN_BOTTLE if not h.is_empty() else Step.TAKE)
			elif not h.is_bottle():
				_go(Step.BOTTLE)
		Step.RETURN_BOTTLE:
			if h.is_empty():
				_go(Step.TAKE)
		Step.TAKE:
			if h.is_served_glass():
				_go(Step.DELIVER)
			elif _ready_station() == null and not h.is_served_glass():
				_go(Step.GLASS)
		Step.DELIVER:
			if _served:
				_go(Step.INFO_BREATH)
			elif not h.is_served_glass() and _ready_station() == null:
				_go(Step.GLASS)
		Step.INFO_BREATH, Step.INFO_CLUES, Step.INFO_MENU:
			_timer -= delta
			if _timer <= 0.0:
				_go((step + 1) as Step)


func _go(next: Step) -> void:
	step = next
	match step:
		Step.WAIT_ORDER:
			_spawn_customer()
		Step.INFO_BREATH, Step.INFO_CLUES, Step.INFO_MENU:
			_timer = INFO_TIME
		Step.DONE:
			_finish()
			return
	if step >= Step.INFO_BREATH:
		AudioManager.play("ui_click")
	else:
		AudioManager.play("correct")
	_refresh_text()
	_point_at(_target())


func _spawn_customer() -> void:
	var p := CustomerDatabase.get_profile(&"tiozao")
	customer = spawner.spawn(p)
	if customer:
		customer.forced_order = FIRST_ORDER


func _finish() -> void:
	step = Step.DONE
	shift.hold = false
	order_system.frozen = false
	challenge.enabled = not GameManager.has_meta("autotest")
	spawner.start()
	BarProgress.finish_tutorial()
	if _layer:
		_layer.queue_free()
	if _arrow:
		_arrow.queue_free()
	finished.emit()


func _on_order_closed(order: OrderSystem.Order, success: bool) -> void:
	if success and order.customer == customer:
		_served = true


# ------------------------------------------------------------------ alvos

func _glass_station() -> PrepStation:
	for s in bar.prep_stations:
		if s.state == PrepStation.State.GLASS:
			return s
	return null


func _ready_station() -> PrepStation:
	for s in bar.prep_stations:
		if s.state == PrepStation.State.READY:
			return s
	return null


func _nearest(nodes: Array) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for n: Node3D in nodes:
		var d := n.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


func _target() -> Node3D:
	match step:
		Step.GLASS:
			return _nearest(bar.glass_stacks)
		Step.PLACE:
			return _nearest(bar.prep_stations)
		Step.BOTTLE, Step.RETURN_BOTTLE:
			return bar.dispensers.get(FIRST_ORDER)
		Step.POUR, Step.TAKE:
			return _station if _station else _nearest(bar.prep_stations)
		Step.DELIVER, Step.WAIT_ORDER:
			return customer
	return null


# ------------------------------------------------------------------ texto

func _refresh_text() -> void:
	if _text == null or step == Step.DONE:
		return
	var e := Controls.key_label(&"interact")
	var bev := BeverageDatabase.get_beverage(FIRST_ORDER)
	var t := ""
	match step:
		Step.MOVE:
			if Controls.using_pad:
				t = tr("Bem-vindo ao seu bar! Ande com o analógico esquerdo e olhe em volta com o direito.")
			else:
				t = tr("Bem-vindo ao seu bar! Ande com %s e olhe em volta com o mouse.") % Controls.help_move()
		Step.WAIT_ORDER:
			t = tr("Chegou o primeiro freguês. Espere ele sentar no balcão e fazer o pedido.")
		Step.GLASS:
			t = tr("Ele quer %s. Primeiro pegue um COPO na pilha (%s).") % [bev.local_name().to_lower(), e]
		Step.PLACE:
			t = tr("Apoie o copo numa área de PREPARO (%s).") % e
		Step.BOTTLE:
			t = tr("Agora pegue a garrafa de %s (letra %s, igual à do balão do pedido).") % [bev.local_name().to_upper(), bev.letter]
		Step.POUR:
			t = tr("Mire no copo e SEGURE %s até encher.") % e
		Step.RETURN_BOTTLE:
			t = tr("Pronto! Devolva a garrafa no lugar (%s nela) ou aperte %s.") % [e, Controls.key_label(&"discard")]
		Step.TAKE:
			t = tr("Pegue o copo pronto (%s).") % e
		Step.DELIVER:
			t = tr("Mire no freguês e entregue (%s). Copo certo, freguês certo!") % e
		Step.INFO_BREATH:
			t = tr("Isso! Cada dose enche o BAFÔMETRO. Quanto mais bêbado, mais enrolado o pedido e mais ele paga. Sirva até ele CAPOTAR!")
		Step.INFO_CLUES:
			t = tr("Bêbado fala tudo errado: confie nas pistas do balão (COR, LETRA e SÍMBOLO) e no cardápio na parede.")
		Step.INFO_MENU:
			t = tr("Freguês com FOME pede salgado da estufa, e isso corta o porre. Agora o bar abriu de verdade: bom turno!")
	_text.text = t
	_count.text = tr("PRIMEIRO TURNO · %d/%d") % [mini(step + 1, Step.DONE), Step.DONE]


func _build_card() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 4
	add_child(_layer)
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.PAPER, UiTheme.INK, 14, 4))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.anchor_left = 0.0
	_card.anchor_right = 0.0
	_card.anchor_top = 0.3
	_card.anchor_bottom = 0.3
	_card.offset_left = 24
	_card.offset_right = 24 + 430
	_layer.add_child(_card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_card.add_child(v)
	_count = UiTheme.label("", 18, UiTheme.RED)
	v.add_child(_count)
	_text = UiTheme.label("", 21, UiTheme.INK, false)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 400
	v.add_child(_text)
	v.add_child(UiTheme.label("Esc → PULAR TUTORIAL", 14, Color(0.5, 0.4, 0.35), false))


# ------------------------------------------------------------------ seta

func _build_arrow() -> void:
	_arrow = Node3D.new()
	_arrow.name = "TutorialArrow"
	var cone := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.11
	m.bottom_radius = 0.0
	m.height = 0.26
	m.radial_segments = 12
	cone.mesh = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.82, 0.15)
	mat.no_depth_test = true
	mat.render_priority = 10
	cone.material_override = mat
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arrow.add_child(cone)
	bar.add_child(_arrow)
	_arrow.visible = false


func _point_at(target: Node3D) -> void:
	if target == null:
		_arrow.remove_meta("on")
		_arrow.visible = false
		return
	_arrow.set_meta("on", true)
	_arrow.set_meta("target", target)


func _animate_arrow(delta: float) -> void:
	if not _arrow.has_meta("on"):
		return
	var target: Node3D = _arrow.get_meta("target")
	if not is_instance_valid(target):
		_point_at(null)
		return
	var height := 0.55
	var pos := target.global_position
	if target is CustomerController:
		pos = (target as CustomerController).head_position()
		height = 0.45
	var t := Time.get_ticks_msec() / 1000.0
	_arrow.global_position = pos + Vector3(0, height + sin(t * 5.0) * 0.06, 0)
	_arrow.rotate_y(delta * 2.5)
