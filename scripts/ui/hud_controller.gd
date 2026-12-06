class_name HUDController
extends CanvasLayer
## Interface do jogo. Escuta sinais do GameManager / ShiftManager / InteractionSystem;
## só os balões e o texto flutuante acompanham a câmera por frame.

signal start_requested
signal restart_requested
signal resume_requested
## Fim de turno → bar fechado (recolher o caixa, investir, arrumar as bebidas).
signal close_requested
## Menu → entrar no bar fechado sem abrir o turno.
signal arrange_requested
signal reset_requested
## Pausa → volta pro menu principal.
signal menu_requested
## Caderninho → mudar o bar para o próximo ponto.
signal move_requested
## O jogador pegou uma das três garrafas do expediente (índice 0..2).
signal perk_chosen(index: int)
## PULAR TUTORIAL na pausa.
signal skip_tutorial_requested

var _root: Control
var _money: Label
var _served: Label
var _passed: Label
var _score: Label
var _clock: Label
var _time_bar: ProgressBar
var _stars: StarRow
var _crosshair: Crosshair
var _prompt_panel: PanelContainer
var _prompt: Label
var _hint: Label
var _held_panel: PanelContainer
var _held_chip: BeverageChip
var _held_label: Label
var _customer_panel: PanelContainer
var _cust_name: Label
var _cust_type: Label
var _cust_stage: Label
var _cust_last: Label
var _cust_hunger: Label
var _meter: DrunkMeter
var _bubbles: Control
var _toasts: Control
var _banner: PanelContainer
var _banner_title: Label
var _banner_msg: Label
var _menu: MainMenu
var _pause: Control
var _results: Control
var _results_body: VBoxContainer
var _results_reason: Label
var _shop: Control
var _shop_bank: Label
var _shop_list: VBoxContainer
var _shop_tab := &"service"
var _shop_tabs: Dictionary = {} # tab id -> Button
var _options_screen: Control
var _options_panel: OptionsPanel
var _closed_note: PanelContainer
var _closed_title: Label
var _closed_cash: Label
var _until: Label
var _closed_place: Label
var _prompt_key: Label
var _discard_help: Label
var _pause_restart: Button
var _pause_skip: Button
## main liga enquanto o primeiro turno guiado está rodando.
var tutorial_active := false
var _focused_customer: CustomerController
var _hud_layer: Control
var _cust_cache := ""
var _menu_fade: ColorRect
var _player: PlayerController
var _perk_screen: PerkScreen
var _perk_list: VBoxContainer
var _absinto_fx: AbsintoFx


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_bubbles = _full_rect_layer()
	_toasts = _full_rect_layer()
	_hud_layer = _full_rect_layer()
	_build_top_bar()
	_build_center()
	_build_held()
	_build_customer_panel()
	_build_banner()
	_build_perks()
	# corte preto entre os planos da câmera do menu (fica atrás dos botões)
	_menu_fade = ColorRect.new()
	_menu_fade.color = Color(0, 0, 0, 0)
	_menu_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_menu_fade)
	_build_menu()
	_build_pause()
	_build_results()
	_build_shop()
	_build_closed_note()
	_build_options_screen()
	GameManager.stats_changed.connect(_on_stats_changed)
	BarProgress.changed.connect(_on_progress_changed)
	GameManager.feedback.connect(_on_feedback)
	GameManager.customer_passed_out.connect(_on_passed_out)
	GameManager.reputation_changed.connect(_on_reputation)
	GameManager.state_changed.connect(_on_state_changed)
	_on_stats_changed(GameManager.stats)
	_on_reputation(GameManager.reputation)
	_on_state_changed(GameManager.state)


func _full_rect_layer() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(c)
	return c


# ------------------------------------------------------------------ construção

func _build_top_bar() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	_hud_layer.add_child(margin)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)

	# placa de madeira: dinheiro e contadores
	var plaque := PanelContainer.new()
	plaque.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.WOOD, UiTheme.INK, 12, 4))
	row.add_child(plaque)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 0)
	plaque.add_child(pv)
	_money = UiTheme.outlined(UiTheme.label("R$ 0,00", 38, UiTheme.MUSTARD), UiTheme.INK, 8)
	pv.add_child(_money)
	var counters := HBoxContainer.new()
	counters.add_theme_constant_override("separation", 16)
	pv.add_child(counters)
	_served = UiTheme.label("Atendidos 0", 18, UiTheme.CREAM, false)
	_passed = UiTheme.label("Capotados 0", 18, UiTheme.CREAM, false)
	counters.add_child(_served)
	counters.add_child(_passed)
	_score = UiTheme.label("Acertos 0 · Erros 0", 16, UiTheme.CREAM.darkened(0.15), false)
	pv.add_child(_score)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)

	# quadro-negro do relógio
	var board := PanelContainer.new()
	board.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.CHALK, UiTheme.WOOD, 8, 6))
	row.add_child(board)
	var bv := VBoxContainer.new()
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	board.add_child(bv)
	_clock = UiTheme.label("18:00", 40, Color(0.95, 0.95, 0.9))
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(_clock)
	_time_bar = ProgressBar.new()
	_time_bar.show_percentage = false
	_time_bar.custom_minimum_size = Vector2(170, 10)
	_time_bar.max_value = 1.0
	_time_bar.value = 1.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiTheme.MUSTARD
	fill.set_corner_radius_all(5)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.35)
	bg.set_corner_radius_all(5)
	_time_bar.add_theme_stylebox_override("fill", fill)
	_time_bar.add_theme_stylebox_override("background", bg)
	bv.add_child(_time_bar)
	_until = UiTheme.label("fecha às 02:00", 14, Color(0.8, 0.85, 0.8), false)
	_until.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(_until)

	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer2)

	var rep := PanelContainer.new()
	rep.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.WOOD, UiTheme.INK, 12, 4))
	row.add_child(rep)
	var rv := VBoxContainer.new()
	rep.add_child(rv)
	rv.add_child(UiTheme.label("Fama do bar", 16, UiTheme.CREAM, false))
	_stars = StarRow.new()
	rv.add_child(_stars)


func _build_center() -> void:
	_crosshair = Crosshair.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_hud_layer.add_child(_crosshair)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.PAPER, UiTheme.INK, 10, 3))
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_prompt_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_prompt_panel.add_child(h)
	var key := UiTheme.label("E", 22, UiTheme.PAPER)
	_prompt_key = key
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.custom_minimum_size = Vector2(34, 34)
	var key_bg := PanelContainer.new()
	var ksb := UiTheme.panel(UiTheme.INK, UiTheme.INK, 8, 0, false)
	ksb.content_margin_left = 4
	ksb.content_margin_right = 4
	ksb.content_margin_top = 0
	ksb.content_margin_bottom = 0
	key_bg.add_theme_stylebox_override("panel", ksb)
	key_bg.add_child(key)
	h.add_child(key_bg)
	_prompt = UiTheme.label("", 24, UiTheme.INK)
	h.add_child(_prompt)
	_prompt_panel.visible = false

	_hint = UiTheme.outlined(UiTheme.label("", 20, UiTheme.CREAM, false), UiTheme.INK, 6)
	_hint.set_anchors_preset(Control.PRESET_CENTER)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_layer.add_child(_hint)


func _build_held() -> void:
	_held_panel = PanelContainer.new()
	_held_panel.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.PAPER, UiTheme.INK, 12, 3))
	_held_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_held_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_held_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hud_layer.add_child(_held_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_held_panel.add_child(h)
	_held_chip = BeverageChip.new()
	_held_chip.custom_minimum_size = Vector2(52, 52)
	h.add_child(_held_chip)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	h.add_child(v)
	v.add_child(UiTheme.label("Na mão", 15, Color(0.45, 0.3, 0.22), false))
	_held_label = UiTheme.label("", 24, UiTheme.INK)
	v.add_child(_held_label)
	_discard_help = UiTheme.label("", 13, Color(0.5, 0.4, 0.35), false)
	v.add_child(_discard_help)
	_held_panel.visible = false
	_refresh_keys()
	Controls.device_changed.connect(_refresh_keys)
	Controls.bindings_changed.connect(_refresh_keys)
	Settings.changed.connect(_refresh_keys)


## Tecla/botão mostrados nos avisos: segue a troca de teclas, o controle e a língua.
func _refresh_keys() -> void:
	_prompt_key.text = Controls.key_label(&"interact")
	_discard_help.text = tr("%s: descartar") % Controls.key_label(&"discard")


func _build_customer_panel() -> void:
	_customer_panel = PanelContainer.new()
	_customer_panel.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.PAPER, UiTheme.INK, 12, 3))
	_customer_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_customer_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hud_layer.add_child(_customer_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	_customer_panel.add_child(v)
	_cust_name = UiTheme.label("", 26, UiTheme.INK)
	v.add_child(_cust_name)
	_cust_type = UiTheme.label("", 15, Color(0.45, 0.3, 0.22), false)
	v.add_child(_cust_type)
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 8)
	v.add_child(mrow)
	mrow.add_child(UiTheme.label("Bafômetro", 15, UiTheme.INK, false))
	_meter = DrunkMeter.new()
	_meter.custom_minimum_size = Vector2(200, 22)
	mrow.add_child(_meter)
	_cust_stage = UiTheme.label("", 20, UiTheme.INK)
	v.add_child(_cust_stage)
	_cust_last = UiTheme.label("", 15, Color(0.45, 0.3, 0.22), false)
	v.add_child(_cust_last)
	_cust_hunger = UiTheme.label("", 15, Color(0.45, 0.3, 0.22), false)
	v.add_child(_cust_hunger)
	_customer_panel.visible = false


func _build_banner() -> void:
	_banner = PanelContainer.new()
	_banner.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.MUSTARD, UiTheme.INK, 18, 5))
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hud_layer.add_child(_banner)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.add_child(v)
	_banner_title = UiTheme.outlined(UiTheme.label("CAPOTOU!", 54, UiTheme.RED), UiTheme.INK, 10)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_banner_title)
	_banner_msg = UiTheme.label("", 24, UiTheme.INK, false)
	_banner_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_banner_msg)
	_banner.visible = false


## Garrafas do expediente: a lista das que já foram pegas (à esquerda), a animação do
## absinto e a tela de escolha (ver ShiftPerks, PerkScreen e AbsintoFx).
func _build_perks() -> void:
	_absinto_fx = AbsintoFx.new()
	_hud_layer.add_child(_absinto_fx)
	_hud_layer.move_child(_absinto_fx, 0)
	_perk_list = VBoxContainer.new()
	_perk_list.add_theme_constant_override("separation", 2)
	_perk_list.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_perk_list.position = Vector2(26, 150)
	_perk_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_perk_list)
	_perk_screen = PerkScreen.new()
	_root.add_child(_perk_screen)
	_perk_screen.chosen.connect(func(i: int) -> void: perk_chosen.emit(i))


func show_perk_offer(options: Array, mystery := false) -> void:
	_perk_screen.show_offer(options, mystery)


## A garrafa escolhida entra na lista e o efeito aparece escrito na tela.
func on_perk_picked(perk: Dictionary) -> void:
	var rare: bool = perk.get("rare", false)
	var color := AbsintoFx.NEON if rare else (Color(0.55, 0.95, 0.5) if perk.good else Color(1.0, 0.5, 0.45))
	var l := UiTheme.outlined(UiTheme.label(("+ " if perk.good else "– ") + tr(String(perk.name)), 20, color), UiTheme.INK, 6)
	_perk_list.add_child(l)
	if not rare:
		show_banner(tr(String(perk.name)).to_upper(), tr(perk.desc))
		_banner_title.add_theme_color_override("font_color", UiTheme.GREEN if perk.good else UiTheme.RED)
		AudioManager.play("correct" if perk.good else "wrong", 1.0, -3.0)


func start_absinto(_seconds: float) -> void:
	_absinto_fx.start()


func end_absinto() -> void:
	_absinto_fx.stop()


func _screen_base(bg_alpha := 0.72) -> Control:
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(screen)
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.04, 0.03, bg_alpha)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(dim)
	return screen


func _center_card(screen: Control, min_w := 640.0) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(center)
	var card := PanelContainer.new()
	var sb := UiTheme.panel(UiTheme.CREAM, UiTheme.INK, 22, 6)
	sb.content_margin_left = 40
	sb.content_margin_right = 40
	sb.content_margin_top = 28
	sb.content_margin_bottom = 28
	sb.shadow_offset = Vector2(10, 12)
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size.x = min_w
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)
	return v


func set_menu_fade(a: float) -> void:
	_menu_fade.color.a = a if GameManager.state == GameManager.State.MENU else 0.0


func _build_menu() -> void:
	_menu = MainMenu.new()
	_root.add_child(_menu)
	_menu.start_requested.connect(func() -> void: start_requested.emit())
	_menu.arrange_requested.connect(func() -> void: arrange_requested.emit())
	_menu.new_game_requested.connect(func() -> void: reset_requested.emit())


func _build_pause() -> void:
	_pause = _screen_base()
	var v := _center_card(_pause, 480)
	var t := UiTheme.label("PAUSA PRO CAFEZINHO", 44, UiTheme.INK)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var resume := UiTheme.button("VOLTAR AO BALCÃO")
	resume.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	resume.pressed.connect(func() -> void: resume_requested.emit())
	v.add_child(resume)
	_pause_skip = UiTheme.button("PULAR TUTORIAL")
	_pause_skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pause_skip.pressed.connect(func() -> void:
		AudioManager.play("ui_click")
		tutorial_active = false
		skip_tutorial_requested.emit()
		resume_requested.emit())
	v.add_child(_pause_skip)
	_pause_restart = UiTheme.button("RECOMEÇAR TURNO")
	_pause_restart.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pause_restart.pressed.connect(func() -> void: restart_requested.emit())
	v.add_child(_pause_restart)
	var opts := UiTheme.button("OPÇÕES")
	opts.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	opts.pressed.connect(func() -> void:
		AudioManager.play("ui_click")
		_pause.visible = false
		_options_screen.visible = true
		_options_panel.call_deferred("focus_first"))
	v.add_child(opts)
	var to_menu := UiTheme.button("MENU PRINCIPAL")
	to_menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	to_menu.pressed.connect(func() -> void:
		AudioManager.play("ui_click")
		menu_requested.emit())
	v.add_child(to_menu)
	var quit := UiTheme.button("SAIR DO JOGO")
	quit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	quit.pressed.connect(func() -> void: get_tree().quit())
	v.add_child(quit)
	_pause.set_meta("focus", resume)
	_pause.visible = false


func _build_results() -> void:
	_results = _screen_base(0.6)
	var v := _center_card(_results, 620)
	var t := UiTheme.outlined(UiTheme.label("FIM DO TURNO", 64, UiTheme.MUSTARD), UiTheme.INK, 12)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_results_reason = UiTheme.label("", 20, UiTheme.RED, false)
	_results_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_results_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_results_reason)
	_results_body = VBoxContainer.new()
	_results_body.add_theme_constant_override("separation", 4)
	v.add_child(_results_body)
	var close := UiTheme.button("FECHAR O CAIXA")
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func() -> void:
		AudioManager.play("ui_click")
		close_requested.emit())
	v.add_child(close)
	var again := UiTheme.button("ABRIR O PRÓXIMO TURNO", 22)
	again.custom_minimum_size = Vector2(280, 48)
	again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	again.pressed.connect(func() -> void: restart_requested.emit())
	v.add_child(again)
	var note := UiTheme.label("A féria fica guardada na caixa registradora até você recolher.", 15, Color(0.45, 0.3, 0.22), false)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(note)
	_results.set_meta("focus", close)
	_results.visible = false


func _build_shop() -> void:
	_shop = _screen_base(0.6)
	var v := _center_card(_shop, 820)
	var t := UiTheme.outlined(UiTheme.label("CADERNINHO DO BAR", 52, UiTheme.MUSTARD), UiTheme.INK, 12)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_shop_bank = UiTheme.label("", 32, UiTheme.GREEN)
	_shop_bank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_shop_bank)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	v.add_child(tabs)
	for tab: Array in [[&"service", "ATENDIMENTO"], [&"reform", "REFORMAS"], [&"move", "MUDAR DE PONTO"]]:
		var b := UiTheme.button(tab[1], 20)
		b.custom_minimum_size = Vector2(230, 44)
		b.toggle_mode = true
		b.add_theme_stylebox_override("normal", UiTheme.panel(UiTheme.CREAM.darkened(0.1), UiTheme.INK, 12, 3, false))
		b.add_theme_stylebox_override("pressed", UiTheme.panel(UiTheme.MUSTARD, UiTheme.INK, 12, 3))
		var id: StringName = tab[0]
		b.pressed.connect(func() -> void:
			AudioManager.play("ui_click")
			_shop_tab = id
			_refresh_shop())
		tabs.add_child(b)
		_shop_tabs[id] = b
	_shop_list = VBoxContainer.new()
	_shop_list.add_theme_constant_override("separation", 10)
	_shop_list.custom_minimum_size.y = 430
	v.add_child(_shop_list)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 18)
	v.add_child(buttons)
	var back := UiTheme.button("VOLTAR PRO BAR")
	back.pressed.connect(func() -> void:
		AudioManager.play("ui_click")
		GameManager.set_state(GameManager.State.CLOSED))
	buttons.add_child(back)
	var open := UiTheme.button("ABRIR O BAR")
	open.pressed.connect(func() -> void: restart_requested.emit())
	buttons.add_child(open)
	_shop.set_meta("focus", back)
	_shop.visible = false


func _refresh_shop() -> void:
	_shop_bank.text = tr("Saldo: %s") % GameManager.format_money(BarProgress.bank)
	for id: StringName in _shop_tabs:
		_shop_tabs[id].set_pressed_no_signal(id == _shop_tab)
	for c in _shop_list.get_children():
		_shop_list.remove_child(c)
		c.queue_free()
	match _shop_tab:
		&"move":
			_build_move_tab()
		&"reform":
			var note := UiTheme.label("Reformas mudam o visual do bar e cada nível rende +R$ 1 de gorjeta por pedido. Valem a partir do próximo turno.", 16, UiTheme.INK, false)
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			note.custom_minimum_size.x = 740
			_shop_list.add_child(note)
			for u: Dictionary in BarProgress.upgrades_of_kind(&"reform"):
				_shop_list.add_child(_upgrade_row(u, true))
		_:
			var note := UiTheme.label("Melhorias de atendimento valem a partir do próximo turno.", 16, UiTheme.INK, false)
			_shop_list.add_child(note)
			for u: Dictionary in BarProgress.upgrades_of_kind(&"service"):
				_shop_list.add_child(_upgrade_row(u, false))


func _upgrade_row(u: Dictionary, compact: bool) -> PanelContainer:
	var id: StringName = u.id
	var lvl := BarProgress.level(id)
	var top := BarProgress.max_level(id)
	var row := PanelContainer.new()
	var sb := UiTheme.panel(UiTheme.PAPER, UiTheme.INK, 12, 3, false)
	if compact:
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
	row.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	row.add_child(h)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", -2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(info)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	info.add_child(name_row)
	name_row.add_child(UiTheme.label(u.name, 24 if compact else 26, UiTheme.INK))
	name_row.add_child(UiTheme.label("●".repeat(lvl) + "○".repeat(top - lvl), 20, UiTheme.MUSTARD.darkened(0.25), false))
	info.add_child(UiTheme.label(u.desc, 15, Color(0.45, 0.3, 0.22), false))
	var cost := BarProgress.next_cost(id)
	var b := UiTheme.button("FEITO" if cost < 0 and compact else ("NO MÁXIMO" if cost < 0 else GameManager.format_money(cost)), 22)
	b.custom_minimum_size = Vector2(190, 46 if compact else 52)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_disabled(b)
	b.disabled = not BarProgress.can_buy(id)
	b.pressed.connect(func() -> void:
		if BarProgress.buy(id):
			AudioManager.play("coin"))
	h.add_child(b)
	return row


func _style_disabled(b: Button) -> void:
	b.add_theme_stylebox_override("disabled", UiTheme.panel(UiTheme.CREAM.darkened(0.15), UiTheme.INK.lightened(0.4), 16, 4, false))
	b.add_theme_color_override("font_disabled_color", UiTheme.INK.lightened(0.4))


func _build_move_tab() -> void:
	var here := BarProgress.loc()
	_shop_list.add_child(_location_card("VOCÊ ESTÁ AQUI", here, UiTheme.PAPER))
	var next_id := BarProgress.next_location()
	if next_id == &"":
		var top := UiTheme.label("Você chegou lá: este é o bar mais chique da cidade! Agora é só encher o caixa.", 20, UiTheme.GREEN, false)
		top.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		top.custom_minimum_size.x = 740
		_shop_list.add_child(top)
		return
	var next := BarLocations.get_location(next_id)
	var card := _location_card("PRÓXIMO PONTO", next, UiTheme.MUSTARD.lightened(0.55))
	_shop_list.add_child(card)
	var box: VBoxContainer = card.get_meta("body")
	for r: Dictionary in BarProgress.move_requirements():
		var l := UiTheme.label(("✔  " if r.ok else "✘  ") + r.text, 18, UiTheme.GREEN if r.ok else UiTheme.RED, false)
		box.add_child(l)
	var go := UiTheme.button(tr("MUDAR PRA CÁ  (%s)") % GameManager.format_money(next.cost), 24)
	go.custom_minimum_size = Vector2(420, 54)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_disabled(go)
	go.disabled = not BarProgress.can_move()
	go.pressed.connect(func() -> void:
		AudioManager.play("coin")
		move_requested.emit())
	box.add_child(go)
	var warn := UiTheme.label("Bar novo, vida nova: melhorias, reformas e arrumação começam do zero no ponto novo.", 15, Color(0.45, 0.3, 0.22), false)
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(warn)


func _location_card(header: String, l: Dictionary, bg: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.panel(bg, UiTheme.INK, 12, 3, false))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	card.add_child(v)
	v.add_child(UiTheme.label(header, 15, Color(0.45, 0.3, 0.22)))
	v.add_child(UiTheme.label("%s  ·  %s" % [tr(l.name), tr(l.place)], 28, UiTheme.INK))
	var blurb := UiTheme.label(l.blurb, 16, UiTheme.INK, false)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size.x = 720
	v.add_child(blurb)
	v.add_child(UiTheme.label(tr("Preços x%.1f  ·  %d banquetas  ·  movimento %s") % [
		l.price_mult, l.base_seats, tr("normal") if l.spawn_mult >= 1.0 else tr("maior")], 16, Color(0.45, 0.3, 0.22), false))
	if l.has("challenge"):
		var ch := UiTheme.label(tr("DESAFIO · %s: %s") % [tr(String(l.challenge.name)).to_upper(), tr(l.challenge.desc)], 16, UiTheme.RED.darkened(0.15), false)
		ch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ch.custom_minimum_size.x = 720
		v.add_child(ch)
	card.set_meta("body", v)
	return card


func _build_options_screen() -> void:
	_options_screen = _screen_base(0.72)
	var v := _center_card(_options_screen, 760)
	_options_panel = OptionsPanel.new()
	_options_panel.closed.connect(func() -> void:
		_options_screen.visible = false
		_pause.visible = GameManager.state == GameManager.State.PAUSED
		(_pause.get_meta("focus") as Control).call_deferred("grab_focus"))
	v.add_child(_options_panel)
	_options_screen.visible = false


## Faixa grande no topo da tela (freguês capotou, bar novo...).
func show_banner(title: String, message: String) -> void:
	_banner_title.add_theme_color_override("font_color", UiTheme.RED)
	_banner_title.text = title
	_banner_msg.text = message
	_banner.visible = true
	_place_center(_banner, 0.0)
	_banner.anchor_top = 0.0
	_banner.anchor_bottom = 0.0
	_banner.offset_top = 150.0
	_banner.offset_bottom = 150.0 + _banner.size.y
	_banner.pivot_offset = _banner.size / 2.0
	_banner.scale = Vector2(0.2, 0.2)
	_banner.modulate.a = 1.0
	var tw := _banner.create_tween()
	tw.tween_property(_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.4)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func() -> void: _banner.visible = false)


func _build_closed_note() -> void:
	_closed_note = PanelContainer.new()
	_closed_note.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.PAPER, UiTheme.INK, 12, 3))
	_closed_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_closed_note)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	_closed_note.add_child(v)
	_closed_title = UiTheme.label("", 26, UiTheme.RED)
	v.add_child(_closed_title)
	_closed_place = UiTheme.label("", 16, UiTheme.INK, false)
	v.add_child(_closed_place)
	_closed_cash = UiTheme.label("", 18, UiTheme.GREEN)
	v.add_child(_closed_cash)
	for line in [
		"• Caixa registradora (bancada, perto da geladeira): recolha",
		"   a féria e abra o caderninho (melhorias, reformas, mudança)",
		"• Pegue uma garrafa e leve pra outro lugar: aponte",
		"   para um círculo amarelo ou para outra garrafa (troca)",
		"• Minijogos (siga as placas amarelas e aperte E; para ir",
		"   ao salão, pule o balcão na ponta direita):",
		"   corta-limão na tábua de limões da bancada, dardos no",
		"   alvo do salão, sinuca na mesa do salão (só no boteco)",
		"• Esc → ABRIR O BAR quando estiver pronto",
	]:
		v.add_child(UiTheme.label(line, 16, Color(0.45, 0.3, 0.22), false))
	_closed_note.visible = false


func _off_hours() -> bool:
	match GameManager.state:
		GameManager.State.CLOSED, GameManager.State.SHOP:
			return true
		GameManager.State.PAUSED:
			return GameManager.resume_state == GameManager.State.CLOSED
	return false


## Com o bar fechado a placa de cima mostra o saldo guardado em vez da féria do turno.
func _refresh_off_hours() -> void:
	var off := _off_hours()
	_time_bar.visible = not off
	if not off:
		_until.text = "fecha às 02:00"
		_on_stats_changed(GameManager.stats)
		return
	_money.text = GameManager.format_money(BarProgress.bank)
	_served.text = "Saldo guardado"
	_passed.text = tr("Gaveta %s") % GameManager.format_money(BarProgress.register_cash)
	_score.text = tr("Dia %d · bar fechado") % BarProgress.day
	_clock.text = "FECHADO"
	_until.text = "abre às 18:00"
	_closed_title.text = tr("BAR FECHADO · DIA %d") % BarProgress.day
	_closed_place.text = "%s · %s" % [tr(BarProgress.loc().name), tr(BarProgress.loc().place)]
	if BarProgress.register_cash > 0:
		_closed_cash.text = tr("Na gaveta: %s") % GameManager.format_money(BarProgress.register_cash)
	else:
		_closed_cash.text = tr("Saldo para investir: %s") % GameManager.format_money(BarProgress.bank)
	_closed_note.reset_size()
	_closed_note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 24)


func _refresh_menu() -> void:
	_menu.refresh()


func _on_progress_changed() -> void:
	_refresh_off_hours()
	if _shop.visible:
		_refresh_shop()
	if _menu.visible:
		_refresh_menu()


# ------------------------------------------------------------------ API pública

func connect_player(player: PlayerController) -> void:
	_player = player
	player.interaction.focus_changed.connect(_on_focus_changed)
	player.interaction.progress_changed.connect(_crosshair.set_progress)
	player.held_changed.connect(_on_held_changed)


func connect_shift(shift: ShiftManager) -> void:
	shift.tick.connect(_on_tick.bind(shift))


func add_customer_bubble(c: CustomerController) -> void:
	_bubbles.add_child(SpeechBubble.new(c))


func show_results(reason: String) -> void:
	_results_reason.text = reason
	for c in _results_body.get_children():
		c.queue_free()
	var s := GameManager.stats
	var rows := [
		["Féria do turno (na gaveta)", GameManager.format_money(s.money)],
		["Saldo guardado", GameManager.format_money(BarProgress.bank)],
		["Pedidos certos", str(s.correct)],
		["Erros", str(s.wrong)],
		["Atrasos", str(s.late)],
		["Fregueses atendidos", str(s.served_customers)],
		["Fregueses que capotaram", str(s.passed_out)],
		["Foram embora bravos", str(s.angry_left)],
		["Maior combo", "x%d" % s.best_combo],
		["Salgados servidos (porre cortado)", str(s.food_served)],
	]
	for r in rows:
		var h := HBoxContainer.new()
		var k := UiTheme.label(r[0], 24, UiTheme.INK, false)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(k)
		h.add_child(UiTheme.label(r[1], 26, UiTheme.INK))
		_results_body.add_child(h)
	var title := _rank_title(s)
	var rank := UiTheme.outlined(UiTheme.label(title, 30, UiTheme.MUSTARD), UiTheme.INK, 8)
	rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_results_body.add_child(rank)


func _rank_title(s: Dictionary) -> String:
	if s.passed_out >= 8:
		return "Lenda do Boteco"
	if s.passed_out >= 5:
		return "Rei do Balcão"
	if s.passed_out >= 2:
		return "Botequeiro de Respeito"
	if s.correct >= 3:
		return "Aprendiz de Garçom"
	return "Estagiário do Copo Sujo"


# ------------------------------------------------------------------ eventos

func _on_state_changed(state: GameManager.State) -> void:
	_menu.visible = state == GameManager.State.MENU
	_pause.visible = state == GameManager.State.PAUSED
	_options_screen.visible = false
	_results.visible = state == GameManager.State.RESULTS
	_shop.visible = state == GameManager.State.SHOP
	_hud_layer.visible = state in [GameManager.State.PLAYING, GameManager.State.PAUSED, GameManager.State.CLOSED,
		GameManager.State.PERK]
	if state != GameManager.State.PERK:
		_perk_screen.visible = false
	if state == GameManager.State.PLAYING and ShiftPerks.active.is_empty():
		# expediente novo: some a lista de garrafas e a animação do absinto do anterior
		for c in _perk_list.get_children():
			c.queue_free()
		if not ShiftPerks.absinto_on():
			_absinto_fx.stop()
	_bubbles.visible = state != GameManager.State.MENU
	_toasts.visible = state != GameManager.State.MENU
	_closed_note.visible = state == GameManager.State.CLOSED
	_pause_restart.text = "ABRIR O BAR" if _off_hours() else "RECOMEÇAR TURNO"
	_pause_skip.visible = tutorial_active
	_refresh_off_hours()
	if _menu.visible:
		_refresh_menu()
	if _shop.visible:
		_refresh_shop()
	for screen in [_pause, _results, _shop]:
		if screen.visible and screen.has_meta("focus"):
			(screen.get_meta("focus") as Control).call_deferred("grab_focus")


func _on_stats_changed(s: Dictionary) -> void:
	if _off_hours():
		return
	_money.text = GameManager.format_money(s.money)
	_served.text = tr("Atendidos %d") % s.served_customers
	_passed.text = tr("Capotados %d") % s.passed_out
	_score.text = tr("Acertos %d · Erros %d · Atrasos %d") % [s.correct, s.wrong, s.late]
	_pulse(_money)


func _on_reputation(value: int) -> void:
	_stars.set_value(value)
	_pulse(_stars)


func _on_tick(seconds_left: float, clock: String, shift: ShiftManager) -> void:
	_clock.text = clock
	_time_bar.value = seconds_left / shift.duration
	var urgent := seconds_left < 30.0
	if urgent != _clock.has_meta("urgent"):
		if urgent:
			_clock.set_meta("urgent", true)
		else:
			_clock.remove_meta("urgent")
		_clock.add_theme_color_override("font_color", UiTheme.RED.lightened(0.3) if urgent else Color(0.95, 0.95, 0.9))


func _on_focus_changed(target: Interactable, prompt: String, hint: String) -> void:
	_prompt_panel.visible = prompt != ""
	_prompt.text = prompt
	_hint.text = hint
	_hint.visible = hint != ""
	_place_center(_prompt_panel, 120.0)
	_place_center(_hint, 120.0 if prompt == "" else 178.0)
	_crosshair.active = prompt != ""
	if target is CustomerHitbox:
		_focused_customer = (target as CustomerHitbox).customer
	else:
		_focused_customer = null


func _on_held_changed(item: HeldItem) -> void:
	_held_panel.visible = not item.is_empty()
	if item.is_empty():
		return
	_held_label.text = item.describe()
	_held_label.add_theme_color_override("font_color", UiTheme.INK)
	_held_chip.visible = item.beverage != null
	if item.beverage:
		_held_chip.setup(item.beverage, {"color": true, "letter": true, "symbol": true})
	_held_panel.reset_size()
	_held_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	_pulse(_held_panel)


func _on_feedback(text: String, kind: StringName, world_pos: Vector3) -> void:
	var color := UiTheme.GREEN
	match kind:
		&"bad":
			color = UiTheme.RED
		&"late":
			color = Color(1.0, 0.55, 0.1)
	var l := UiTheme.outlined(UiTheme.label(text, 34, color), UiTheme.INK, 10)
	_toasts.add_child(l)
	var cam := get_viewport().get_camera_3d()
	var pos := get_viewport().get_visible_rect().size / 2.0 + Vector2(0, -90)
	if cam and not cam.is_position_behind(world_pos):
		pos = cam.unproject_position(world_pos) + Vector2(0, -150)
	l.reset_size()
	l.position = pos - l.size / 2.0
	l.pivot_offset = l.size / 2.0
	l.scale = Vector2(0.4, 0.4)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 60, 1.0)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.0).set_delay(0.4)
	tw.tween_callback(l.queue_free)


func _on_passed_out(_customer_name: String, message: String) -> void:
	show_banner(tr(["CAPOTOU!", "APAGOU!", "JÁ ERA!", "BOA NOITE!"][randi() % 4]), message)
	AudioManager.play("coin", 0.8)


func _place_center(c: Control, y: float) -> void:
	c.reset_size()
	var sz := c.get_combined_minimum_size()
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = 0.5
	c.anchor_bottom = 0.5
	c.offset_left = -sz.x / 2.0
	c.offset_right = sz.x / 2.0
	c.offset_top = y
	c.offset_bottom = y + sz.y


func _pulse(c: Control) -> void:
	c.pivot_offset = c.size / 2.0
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2(1.12, 1.12), 0.08)
	tw.tween_property(c, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(_delta: float) -> void:
	_update_warm_label()
	# painel do freguês em foco (bafômetro) — só reconstrói quando algo muda
	var c := _focused_customer
	if not (c and is_instance_valid(c) and GameManager.is_playing()):
		if _customer_panel.visible:
			_customer_panel.visible = false
			_cust_cache = ""
		return
	var st := c.stage()
	_meter.set_value(c.drunk_fraction(), st)
	var asleep := c.state == CustomerController.State.ASLEEP
	var hunger_steps := int(c.hunger * 5.0)
	var key := "%s|%d|%s|%s|%d|%d" % [c.nickname, st, asleep, c.last_beverage, c.strikes, hunger_steps]
	if key == _cust_cache:
		return
	_cust_cache = key
	_customer_panel.visible = true
	_cust_name.text = c.nickname
	_cust_type.text = "%s — %s" % [c.profile.local_archetype(), c.profile.local_personality()]
	_cust_stage.text = DrunkennessSystem.stage_name(st) + (tr("  (dormindo)") if asleep else "")
	_cust_stage.add_theme_color_override("font_color", DrunkennessSystem.STAGE_COLORS[st].darkened(0.25))
	var last := BeverageDatabase.get_beverage(c.last_beverage) if c.last_beverage != &"" else null
	_cust_last.text = tr("Última: %s  ·  Vacilos: %d/%d") % [last.local_name() if last else tr("nada ainda"), c.strikes, c.profile.max_strikes]
	_cust_hunger.text = tr("Fome: %s%s") % ["●".repeat(hunger_steps) + "○".repeat(5 - hunger_steps), "  — vai pedir salgado!" if c.is_hungry() else ""]
	_cust_hunger.add_theme_color_override("font_color", UiTheme.RED if c.is_hungry() else Color(0.45, 0.3, 0.22))
	_customer_panel.reset_size()
	_customer_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 24)


## Praia: o copo na mão mostra quanto falta para esquentar.
func _update_warm_label() -> void:
	if _player == null or not _held_panel.visible:
		return
	var item := _player.held
	var left := BarChallenge.cold_left(item.warm_at) if item.is_served_glass() else -1.0
	if left < 0.0:
		return
	var txt := item.describe() if left <= 0.0 else tr("%s · gelada %ds") % [item.describe(), ceili(left)]
	if _held_label.text != txt:
		_held_label.text = txt
		_held_label.add_theme_color_override("font_color", UiTheme.RED if left <= 6.0 else UiTheme.INK)
