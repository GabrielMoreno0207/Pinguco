class_name OptionsPanel
extends VBoxContainer
## Opções do jogo, em duas abas: GERAL (volumes, tela, gráficos, língua) e CONTROLES
## (sensibilidade, câmera e troca de teclas). Usado no menu principal e na pausa.
## Mexer num controle já aplica; VOLTAR grava em disco.

signal closed

const LABEL_W := 300

var _first: Control
var _pages := {}  # id -> VBoxContainer
var _tab_buttons := {}  # id -> Button
var _key_buttons := {}  # action -> Button
## Ação esperando a nova tecla (vazio = nenhuma).
var _capturing := &""


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	var t := UiTheme.label("OPÇÕES", 52, UiTheme.INK)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(t)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	add_child(tabs)
	var group := ButtonGroup.new()
	for pair in [[&"general", "GERAL"], [&"controls", "CONTROLES"]]:
		var b := _toggle(pair[1], group, Vector2(190, 44), 22)
		var id: StringName = pair[0]
		b.toggled.connect(func(on: bool) -> void:
			if on:
				AudioManager.play("ui_click")
				_show(id))
		tabs.add_child(b)
		_tab_buttons[id] = b
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 12)
		add_child(page)
		_pages[id] = page
	_build_general(_pages[&"general"])
	_build_controls(_pages[&"controls"])
	var back := UiTheme.button("VOLTAR")
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void:
		AudioManager.play("ui_click")
		_capturing = &""
		Settings.save()
		closed.emit())
	add_child(back)
	(_tab_buttons[&"general"] as Button).button_pressed = true
	_show(&"general")
	Controls.bindings_changed.connect(_refresh_keys)
	Controls.device_changed.connect(_refresh_keys)


func focus_first() -> void:
	_show(&"general")
	(_tab_buttons[&"general"] as Button).button_pressed = true
	if _first:
		_first.grab_focus()


func _show(id: StringName) -> void:
	for k in _pages:
		(_pages[k] as Control).visible = k == id


func _build_general(page: VBoxContainer) -> void:
	_first = _slider(page, "Volume geral", Settings.master, 0.0, 1.0, func(v: float) -> void: Settings.master = v)
	_slider(page, "Música", Settings.music, 0.0, 1.0, func(v: float) -> void: Settings.music = v)
	_slider(page, "Efeitos e vozes", Settings.effects, 0.0, 1.0, func(v: float) -> void: Settings.effects = v)
	_check(page, "Tela cheia", Settings.fullscreen, func(on: bool) -> void: Settings.fullscreen = on)
	_choice_row(page, "Gráficos", ["BAIXA", "MÉDIA", "ALTA"], Settings.quality, func(i: int) -> void:
		Settings.quality = i
		GameManager.apply_quality())
	var restart_note := _note("")
	_choice_row(page, "Renderizador", ["PADRÃO", "COMPATÍVEL"], 1 if Settings.renderer_compat() else 0, func(i: int) -> void:
		Settings.set_renderer_compat(i == 1)
		var now_compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
		restart_note.text = "" if (i == 1) == now_compat else tr("Vale quando o jogo for aberto de novo.")
		restart_note.visible = restart_note.text != "")
	restart_note.visible = false
	page.add_child(restart_note)
	var names: Array = ["AUTOMÁTICO"]
	var current := 0
	for i in Loc.LANGUAGES.size():
		names.append(Loc.LANGUAGES[i][1])
		if Settings.language == Loc.LANGUAGES[i][0]:
			current = i + 1
	_choice_row(page, "Idioma", names, current, func(i: int) -> void:
		Settings.set_language("" if i == 0 else Loc.LANGUAGES[i - 1][0]))


func _build_controls(page: VBoxContainer) -> void:
	_slider(page, "Sensibilidade do mouse", Settings.mouse, 0.2, 3.0, func(v: float) -> void: Settings.mouse = v)
	_slider(page, "Sensibilidade do controle", Settings.stick, 0.2, 3.0, func(v: float) -> void: Settings.stick = v)
	_slider(page, "Campo de visão", Settings.fov, 60.0, 100.0, func(v: float) -> void: Settings.fov = v, "%d°")
	_slider(page, "Balanço da câmera", Settings.shake, 0.0, 1.0, func(v: float) -> void: Settings.shake = v)
	_check(page, "Inverter eixo vertical", Settings.invert_y, func(on: bool) -> void: Settings.invert_y = on)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	page.add_child(grid)
	for pair in Controls.REBINDABLE:
		var action: StringName = pair[0]
		var l := UiTheme.label(pair[1], 19, UiTheme.INK, false)
		l.custom_minimum_size.x = 200
		grid.add_child(l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 34)
		_style_button(b, 18)
		b.pressed.connect(func() -> void:
			AudioManager.play("ui_click")
			_capturing = action
			_refresh_keys())
		grid.add_child(b)
		_key_buttons[action] = b
	var reset := UiTheme.button("RESTAURAR PADRÃO")
	reset.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reset.pressed.connect(func() -> void:
		AudioManager.play("ui_click")
		_capturing = &""
		Controls.reset_defaults())
	page.add_child(reset)
	page.add_child(_note("No controle: L anda, R olha, A interage, X descarta, LB/L3 corre, START pausa."))
	_refresh_keys()


func _refresh_keys() -> void:
	for action: StringName in _key_buttons:
		var b: Button = _key_buttons[action]
		if action == _capturing:
			b.text = tr("aperte uma tecla...")
		else:
			var ev := Controls.primary_event(action)
			b.text = Controls.event_label(ev) if ev else "?"


## Captura a tecla nova; Esc cancela (e não fecha a pausa).
func _input(event: InputEvent) -> void:
	if _capturing == &"" or not is_visible_in_tree():
		return
	var ev: InputEvent = null
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			_capturing = &""
			_refresh_keys()
			get_viewport().set_input_as_handled()
			return
		var k := InputEventKey.new()
		k.physical_keycode = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		ev = k
	elif event is InputEventMouseButton and event.pressed:
		var m := InputEventMouseButton.new()
		m.button_index = event.button_index
		ev = m
	if ev == null:
		return
	get_viewport().set_input_as_handled()
	var action := _capturing
	_capturing = &""
	AudioManager.play("ui_click")
	Controls.rebind(action, ev)


func _note(text: String) -> Label:
	var n := UiTheme.label(text, 15, Color(0.45, 0.3, 0.22), false)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.custom_minimum_size.x = 640
	return n


func _check(page: VBoxContainer, text: String, value: bool, setter: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.text = text
	c.button_pressed = value
	c.add_theme_font_override("font", UiTheme.title_font())
	c.add_theme_font_size_override("font_size", 24)
	for col in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		c.add_theme_color_override(col, UiTheme.INK)
	c.toggled.connect(func(on: bool) -> void:
		AudioManager.play("ui_click")
		setter.call(on)
		Settings.apply())
	page.add_child(c)
	return c


func _slider(page: VBoxContainer, text: String, value: float, lo: float, hi: float, setter: Callable, fmt := "") -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	page.add_child(row)
	var l := UiTheme.label(text, 22, UiTheme.INK)
	l.custom_minimum_size.x = LABEL_W
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 1.0 if fmt != "" else 0.01
	s.value = value
	s.custom_minimum_size = Vector2(300, 32)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := StyleBoxFlat.new()
	track.bg_color = UiTheme.WOOD.lightened(0.3)
	track.set_corner_radius_all(6)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = UiTheme.MUSTARD
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	row.add_child(s)
	var pct := UiTheme.label("", 20, UiTheme.INK, false)
	pct.custom_minimum_size.x = 64
	row.add_child(pct)
	var show := func(v: float) -> void:
		if fmt != "":
			pct.text = fmt % roundi(v)
		else:
			pct.text = "%d%%" % roundi(v * 100.0) if hi <= 1.0 else "%.1fx" % v
	show.call(value)
	s.value_changed.connect(func(v: float) -> void:
		setter.call(v)
		show.call(v)
		Settings.apply())
	return s


## Linha de escolha única (BAIXA / MÉDIA / ALTA, idiomas...): aplica na hora.
func _choice_row(page: VBoxContainer, text: String, names: Array, current: int, on_pick: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)
	var l := UiTheme.label(text, 22, UiTheme.INK)
	l.custom_minimum_size.x = LABEL_W
	row.add_child(l)
	var group := ButtonGroup.new()
	for i in names.size():
		var b := _toggle(names[i], group, Vector2(110, 40), 18)
		b.button_pressed = current == i
		var idx := i
		b.toggled.connect(func(pressed: bool) -> void:
			if pressed:
				AudioManager.play("ui_click")
				on_pick.call(idx))
		row.add_child(b)


func _toggle(text: String, group: ButtonGroup, min_size: Vector2, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_group = group
	b.custom_minimum_size = min_size
	_style_button(b, font_size)
	return b


func _style_button(b: Button, font_size: int) -> void:
	b.add_theme_font_override("font", UiTheme.title_font())
	b.add_theme_font_size_override("font_size", font_size)
	var off := UiTheme.panel(UiTheme.WOOD.lightened(0.45), UiTheme.INK, 8, 2)
	var on := UiTheme.panel(UiTheme.MUSTARD, UiTheme.INK, 8, 3)
	for st in ["normal", "hover", "disabled"]:
		b.add_theme_stylebox_override(st, off)
	b.add_theme_stylebox_override("focus", UiTheme.panel(Color(0, 0, 0, 0), UiTheme.RED, 8, 3, false))
	for st in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, on)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, UiTheme.INK)
