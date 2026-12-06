class_name MinigameScreen
extends Control
## Base dos minijogos do bar fechado (sinuca, dardos, limões): ocupa a tela inteira com um
## mundo 3D só dele (SubViewport), um placar em cima, a ajuda embaixo e o cartão de fim de
## jogo com o recorde (BarProgress.records). Esc sai a qualquer hora; Espaço joga de novo.
## As subclasses montam a cena em _build(), começam a partida em _start() e chamam
## finish() no fim. O jogo fica pausado por baixo (GameManager.State.MINIGAME).

signal closed

## Chave do recorde no save (&"sinuca", &"dardos", &"limoes").
var kind: StringName
var title := ""
## true = recorde é o maior placar (dardos, limões); false = o menor (tacadas na sinuca).
var higher_better := true
var help_text := ""

var vp: SubViewport
## Raiz 3D do minijogo (os Mats.box/sphere pedem um Node3D).
var world: Node3D
var cam: Camera3D
var env: Environment
var running := false
var _holder: SubViewportContainer
var _score: Label
var _help: Label
var _card: PanelContainer
var _card_title: Label
var _card_text: Label
var _card_record: Label
var _flash: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_holder = SubViewportContainer.new()
	_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_holder.stretch = true
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.handle_input_locally = false
	_holder.add_child(vp)
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.1, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.92, 0.8)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	vp.add_child(we)
	world = Node3D.new()
	vp.add_child(world)
	cam = Camera3D.new()
	vp.add_child(cam)
	cam.current = true
	# vinheta: escurece as bordas e puxa o olho para o meio
	var vig := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0))
	grad.set_color(1, Color(0.02, 0.01, 0.0, 0.62))
	grad.add_point(0.55, Color(0, 0, 0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 1.05)
	gt.width = 256
	gt.height = 256
	vig.texture = gt
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vig)
	_flash = ColorRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 0.2, 0.1, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_build_hud()
	_build()
	start()


func _build_hud() -> void:
	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 30
	top.offset_right = -30
	top.offset_top = 18
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var t := UiTheme.outlined(UiTheme.label(title, 44, UiTheme.MUSTARD), UiTheme.INK, 10)
	top.add_child(t)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	_score = UiTheme.outlined(UiTheme.label("", 36, UiTheme.CREAM), UiTheme.INK, 10)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_score)
	_help = UiTheme.outlined(UiTheme.label(help_text + "   ·   " + tr("Esc: sair"), 22, UiTheme.CREAM, false), UiTheme.INK, 6)
	_help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_help.offset_top = -50
	_help.offset_bottom = -16
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_help)
	# cartão de fim de jogo
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_card = PanelContainer.new()
	var sb := UiTheme.panel(UiTheme.CREAM, UiTheme.INK, 22, 6)
	for side in ["left", "right", "top", "bottom"]:
		sb.set("content_margin_" + side, 30)
	_card.add_theme_stylebox_override("panel", sb)
	_card.custom_minimum_size.x = 520
	center.add_child(_card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_card.add_child(v)
	_card_title = UiTheme.label("", 46, UiTheme.RED)
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_card_title)
	_card_text = UiTheme.label("", 30, UiTheme.INK)
	_card_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_card_text)
	_card_record = UiTheme.label("", 24, UiTheme.INK.lightened(0.2), false)
	_card_record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_card_record)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	v.add_child(row)
	var again := UiTheme.button(tr("DE NOVO  [Espaço]"), 24)
	again.pressed.connect(start)
	row.add_child(again)
	var out := UiTheme.button(tr("SAIR  [Esc]"), 24)
	out.pressed.connect(close)
	row.add_child(out)
	_card.visible = false


## Começa (ou recomeça) a partida.
func start() -> void:
	_card.visible = false
	running = true
	_start()


## Fim da partida: guarda o recorde e mostra o cartão.
func finish(headline: String, result_text: String, value: int) -> void:
	running = false
	var old: Variant = BarProgress.records.get(kind)
	var is_new := BarProgress.submit_record(kind, value, higher_better)
	_card_title.text = headline
	_card_text.text = result_text
	if is_new and old != null:
		_card_record.text = tr("NOVO RECORDE! (antes: %d)") % int(old)
		_card_record.add_theme_color_override("font_color", UiTheme.GREEN)
		AudioManager.play("correct", 1.1)
	elif is_new:
		_card_record.text = tr("Primeiro recorde: %d") % value
		_card_record.add_theme_color_override("font_color", UiTheme.GREEN)
		AudioManager.play("correct")
	else:
		_card_record.text = tr("Recorde: %d") % int(old)
		_card_record.remove_theme_color_override("font_color")
	_card.visible = true
	_card.pivot_offset = _card.size / 2.0
	_card.scale = Vector2(0.6, 0.6)
	create_tween().tween_property(_card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close() -> void:
	running = false
	closed.emit()
	queue_free()


func set_score(text: String) -> void:
	_score.text = text


## Tela piscando (pimenta no olho, bola branca na caçapa).
func flash(color: Color, strength := 0.45, time := 0.5) -> void:
	_flash.color = Color(color, strength)
	create_tween().tween_property(_flash, "color:a", 0.0, time)


## Texto que sobe e some na tela (pontos, "COMBO!").
func pop_text(text: String, screen_pos: Vector2, color := UiTheme.MUSTARD, size := 40) -> void:
	var l := UiTheme.outlined(UiTheme.label(text, size, color), UiTheme.INK, 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	l.reset_size()
	l.position = screen_pos - l.size / 2.0
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 70, 0.8).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.35)
	tw.tween_callback(l.queue_free)


## Mouse na tela do minijogo (mesmas coordenadas do SubViewport).
func mouse_pos() -> Vector2:
	return _holder.get_local_mouse_position() * Vector2(vp.size) / _holder.size


## Onde o raio do mouse cruza um plano do mundo do minijogo.
func mouse_on_plane(plane: Plane) -> Variant:
	var m := mouse_pos()
	return plane.intersects_ray(cam.project_ray_origin(m), cam.project_ray_normal(m))


## Ponto do mundo na tela do minijogo (em pixels da tela do jogo).
func to_screen(p: Vector3) -> Vector2:
	return cam.unproject_position(p) * _holder.size / Vector2(vp.size)


func model(path: String) -> Node3D:
	var ps := load("res://assets/models/" + path + ".glb") as PackedScene
	var n: Node3D = ps.instantiate() if ps else Node3D.new()
	Mats.canonicalize(n)
	return n


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close()
		elif (event as InputEventKey).keycode == KEY_SPACE and not running:
			get_viewport().set_input_as_handled()
			start()


# ------------------------------------------------------------------ para as subclasses

func _build() -> void:
	pass


func _start() -> void:
	pass
