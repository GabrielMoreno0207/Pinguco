class_name PerkScreen
extends Control
## A tela das três garrafas (ver ShiftPerks): o expediente para, cada garrafa gira no seu
## cartão com o efeito escrito, e o jogador pega uma (clique, ou teclas 1, 2 e 3).
## As garrafas são os modelos do Blender (assets/models/drinks/perk_sorte.glb,
## perk_azar.glb e absinto.glb), cada uma num SubViewport com mundo próprio.
## Quando a garrafa rara (absinto) aparece, a tela inteira fica verde neon.
## Rodada surpresa: as garrafas vêm viradas (todas iguais, com "?" e sem o efeito escrito);
## uma pode ser do azar. O efeito só aparece depois de pegar (banner do HUD).

signal chosen(index: int)

const NEON := Color(0.3, 1.0, 0.2)
const VIEW_SIZE := Vector2(250, 290)
## Cor da garrafa surpresa (não entrega se é sorte ou azar).
const MYSTERY_COLOR := Color(0.95, 0.72, 0.2)

var _title: Label
var _sub: Label
var _row: HBoxContainer
var _glow: ColorRect
var _rays: NeonRays
var _spin: Array[Node3D] = []
var _cards: Array[Control] = []
var _rare_card: Control
var _options: Array = []
var _mystery := false
var _lock := 0.0
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.04, 0.03, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_glow = ColorRect.new()
	_glow.color = Color(NEON, 0.0)
	_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glow)
	_rays = NeonRays.new()
	_rays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rays.strength = 0.0
	add_child(_rays)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	center.add_child(v)
	_title = UiTheme.outlined(UiTheme.label("PEGUE UMA GARRAFA", 58, UiTheme.MUSTARD), UiTheme.INK, 12)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_title)
	_sub = UiTheme.outlined(UiTheme.label("", 24, UiTheme.CREAM, false), UiTheme.INK, 6)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_sub)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 26)
	v.add_child(_row)
	visible = false


## Mostra as garrafas sorteadas (cada uma é um dicionário de ShiftPerks.PERKS).
func show_offer(options: Array, mystery := false) -> void:
	_options = options
	_mystery = mystery
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	_spin.clear()
	_cards.clear()
	_rare_card = null
	var rare := false
	for i in options.size():
		var card := _card(i, options[i])
		_row.add_child(card)
		_cards.append(card)
		if options[i].get("rare", false):
			rare = true
			_rare_card = card
	_title.text = "UMA GARRAFA RARA APARECEU!" if rare else ("GARRAFAS SURPRESA!" if mystery else "PEGUE UMA GARRAFA")
	_title.add_theme_color_override("font_color", NEON if rare else UiTheme.MUSTARD)
	_sub.text = "Ninguém sabe o que tem dentro: uma delas pode ser do azar!" if mystery else "O efeito vale até o bar fechar."
	_rays.strength = 0.0
	_glow.color.a = 0.0
	_lock = 0.7 # um respiro: quem estava clicando para servir não pega garrafa sem querer
	_t = 0.0
	visible = true
	AudioManager.play("doorbell", 1.4, -4.0)
	for i in _cards.size():
		var card := _cards[i]
		card.modulate.a = 0.0
		var tw := card.create_tween()
		tw.tween_interval(0.12 * i)
		tw.tween_callback(func() -> void:
			card.pivot_offset = card.size / 2.0
			card.scale = Vector2(0.5, 0.5)
			card.modulate.a = 1.0
			AudioManager.play("bottle", 0.9 + 0.15 * i, -4.0))
		tw.tween_property(card, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if rare:
		AudioManager.play("correct", 0.55)
		AudioManager.play("coin", 0.6)
		create_tween().tween_property(_rays, "strength", 1.0, 0.5).set_delay(0.3)


func _card(i: int, perk: Dictionary) -> Control:
	var rare: bool = perk.get("rare", false)
	var good: bool = perk.good
	# surpresa: o cartão não pode entregar nada (nem cor, nem garrafa, nem texto)
	var hidden := _mystery and not rare
	var panel := PanelContainer.new()
	var sb := UiTheme.panel(Color(0.06, 0.14, 0.06) if rare else UiTheme.CREAM, NEON if rare else UiTheme.INK, 22, 6)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 14
	sb.content_margin_bottom = 18
	sb.shadow_offset = Vector2(8, 10)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size.x = 310
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(v)
	var kind_color := NEON if rare else (UiTheme.MUSTARD.darkened(0.2) if hidden else (UiTheme.GREEN if good else UiTheme.RED))
	var kind := UiTheme.label("RARÍSSIMA!" if rare else ("SORTE OU AZAR?" if hidden else "SORTE"), 22, kind_color)
	kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(kind)
	v.add_child(_bottle_view(perk, hidden))
	var name_label := UiTheme.label("???" if hidden else perk.name, 32, NEON if rare else UiTheme.INK)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_label)
	var desc_text: String = "Só dá pra saber o que essa garrafa faz depois de abrir." if hidden else perk.desc
	var desc := UiTheme.label(desc_text, 19, Color(0.85, 1.0, 0.8) if rare else UiTheme.INK.lightened(0.15), false)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(270, 104)
	v.add_child(desc)
	var b := UiTheme.button(tr("PEGAR  [%d]") % (i + 1), 26)
	b.custom_minimum_size = Vector2(220, 52)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void: _choose(i))
	v.add_child(b)
	return panel


## A garrafa girando: SubViewport com mundo, câmera e luz só dele, fundo transparente.
## hidden: garrafa surpresa (modelo neutro, cor neutra e um "?" grande na frente).
func _bottle_view(perk: Dictionary, hidden := false) -> Control:
	var box := Control.new()
	box.custom_minimum_size = VIEW_SIZE
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder := SubViewportContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(holder)
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.97, 0.9)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 26.0
	cam.position = Vector3(0, 0.25, 1.1)
	cam.rotation.x = -0.05
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 1.1
	vp.add_child(sun)
	var pivot := Node3D.new()
	vp.add_child(pivot)
	var model: Node3D
	if perk.get("rare", false):
		model = BeverageModels.build_container(BeverageDatabase.get_beverage(ShiftPerks.ABSINTO_ID))
		model.scale = Vector3.ONE * 0.92
	else:
		# a surpresa usa sempre a garrafa da sorte, na mesma cor (o azar não se denuncia)
		var good: bool = perk.good or hidden
		model = BeverageModels.instance("perk_sorte" if good else "perk_azar")
		model.scale = Vector3.ONE * (1.55 if good else 1.1)
		var liquid := model.get_node_or_null("liquid") as MeshInstance3D
		if liquid:
			liquid.material_override = Mats.toon(MYSTERY_COLOR if hidden else perk.color, false, 0.2, 0.25)
		if hidden:
			# sem o trevo da etiqueta (ela fica em branco): a surpresa não promete sorte
			for n: Node in model.find_children("clover*", "", true, false):
				(n as Node3D).visible = false
	pivot.add_child(model)
	pivot.rotation.y = randf() * TAU
	_spin.append(pivot)
	if hidden:
		var q := UiTheme.outlined(UiTheme.label("?", 150, UiTheme.MUSTARD), UiTheme.INK, 16)
		q.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(q)
	return box


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_lock = maxf(_lock - delta, 0.0)
	for i in _spin.size():
		var p := _spin[i]
		if is_instance_valid(p):
			p.rotation.y += delta * 1.3
			p.position.y = sin(_t * 2.2 + i * 1.7) * 0.012
	if _rare_card:
		# a tela pulsa em verde e o cartão da rara treme
		_glow.color.a = (0.1 + 0.08 * sin(_t * 6.0)) * _rays.strength
		_rare_card.rotation = sin(_t * 9.0) * 0.015
		_rare_card.pivot_offset = _rare_card.size / 2.0


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var i := [KEY_1, KEY_2, KEY_3].find((event as InputEventKey).keycode)
	if i < 0:
		i = [KEY_KP_1, KEY_KP_2, KEY_KP_3].find((event as InputEventKey).keycode)
	if i >= 0:
		get_viewport().set_input_as_handled()
		_choose(i)


func _choose(i: int) -> void:
	if _lock > 0.0 or not visible or i >= _options.size():
		return
	visible = false
	AudioManager.play("ui_click")
	chosen.emit(i)
