class_name PokerGame
extends MinigameScreen
## Pôquer do rooftop (bar fechado): pôquer de cinco cartas contra a banca. Começa com
## 100 fichas; cada mão custa 10. Vêm cinco cartas: clique nas que quer SEGURAR (ou use
## 1 a 5) e troque as outras uma vez (Enter ou o botão). A mão final paga pela tabela
## (par de valetes ou maior para cima). São 10 mãos; o recorde é quantas fichas sobram.
##
## Carta = valor * 4 + naipe; valor 0 = 2 ... 9 = J, 10 = Q, 11 = K, 12 = A; naipe 0
## espadas, 1 copas, 2 ouros, 3 paus. As faces vêm do atlas de tools/make_card_textures.py.

const HANDS := 10
const BET := 10
const START_CHIPS := 100
const ATLAS := "res://assets/textures/cards/cards.png"
## card_material(BACK) = o verso (fora do 0..51 das cartas).
const BACK := -1
## Tamanho da carta na mesa (um pouco maior que a de verdade, para ler de longe).
const CARD := Vector2(0.079, 0.11)
const SPACING := 0.094
const TABLE_Y := 0.757
const ROW_Z := 0.2
## Prêmio (vezes a aposta) e nome de cada jogo, do maior para o menor.
const PAYTABLE := [
	[250, "ROYAL FLUSH"], [50, "STRAIGHT FLUSH"], [25, "QUADRA"], [9, "FULL HOUSE"], [6, "FLUSH"],
	[4, "SEQUÊNCIA"], [3, "TRINCA"], [2, "DOIS PARES"], [1, "PAR DE VALETES+"],
]

var chips := START_CHIPS
var hands_played := 0
## &"deal" (cartas chegando), &"hold" (escolhendo), &"draw" (trocando), &"result".
var phase := &"deal"
var hand: Array[int] = []
var held: Array[bool] = [false, false, false, false, false]
## Espera depois de mostrar o resultado, antes da próxima mão (os testes encurtam).
var next_delay := 1.8

var _deck: Array[int] = []
var _cards: Array[Node3D] = []
var _hold_tags: Array[Label3D] = []
var _chip_root: Node3D
var _draw_btn: Button
var _pay_rows: Array[Label] = []
static var _mats: Dictionary = {} # índice no atlas -> material


func _init() -> void:
	kind = &"poquer"
	title = "PÔQUER"
	higher_better = true
	help_text = "Clique nas cartas (ou 1 a 5) para segurar · Enter troca as outras"


# =================================================================== regras

## Prêmio (vezes a aposta) e nome do jogo de cinco cartas.
static func evaluate(cards: Array[int]) -> Array:
	var ranks: Array[int] = []
	var counts := {}
	var flush := true
	for c in cards:
		ranks.append(c / 4)
		counts[c / 4] = int(counts.get(c / 4, 0)) + 1
		if c % 4 != cards[0] % 4:
			flush = false
	ranks.sort()
	var straight := counts.size() == 5 and (ranks[4] - ranks[0] == 4 or ranks == [0, 1, 2, 3, 12])
	var groups: Array = counts.values()
	groups.sort()
	groups.reverse()
	if straight and flush:
		return [250, "ROYAL FLUSH"] if ranks[0] == 8 else [50, "STRAIGHT FLUSH"]
	if groups[0] == 4:
		return [25, "QUADRA"]
	if groups[0] == 3 and groups[1] == 2:
		return [9, "FULL HOUSE"]
	if flush:
		return [6, "FLUSH"]
	if straight:
		return [4, "SEQUÊNCIA"]
	if groups[0] == 3:
		return [3, "TRINCA"]
	if groups[0] == 2 and groups[1] == 2:
		return [2, "DOIS PARES"]
	if groups[0] == 2:
		for r: int in counts:
			if counts[r] == 2 and r >= 9:
				return [1, "PAR DE VALETES+"]
	return [0, "NADA"]


static func card_name(c: int) -> String:
	return ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"][c / 4] + ["♠", "♥", "♦", "♣"][c % 4]


# =================================================================== cena

func _build() -> void:
	env.background_color = Color(0.06, 0.04, 0.09)
	env.ambient_light_color = Color(0.85, 0.8, 1.0)
	env.ambient_light_energy = 0.45
	cam.fov = 40
	cam.position = Vector3(0, 1.12, 0.66)
	cam.look_at(Vector3(0, TABLE_Y, 0.13))
	var table := model("decor/poker_table")
	world.add_child(table)
	# as fichas do modelo são enfeite do bar; aqui na frente fica só a pilha do jogador
	for n: Node in table.find_children("chips_*", "", true, false):
		(n as Node3D).visible = false
	# luminária baixa sobre a mesa e um brilho roxo do rooftop ao fundo
	var lamp := SpotLight3D.new()
	world.add_child(lamp)
	lamp.look_at_from_position(Vector3(0, 2.2, 0.15), Vector3(0, TABLE_Y, 0.1))
	lamp.spot_angle = 38
	lamp.light_energy = 2.6
	lamp.light_color = Color(1.0, 0.9, 0.72)
	lamp.shadow_enabled = true
	var neon := OmniLight3D.new()
	neon.position = Vector3(0, 1.6, -2.0)
	neon.light_color = Color(0.75, 0.3, 1.0)
	neon.light_energy = 1.2
	neon.omni_range = 4.0
	world.add_child(neon)
	for i in 5:
		var card := _make_card()
		card.position = _slot(i)
		world.add_child(card)
		_cards.append(card)
		var tag := Label3D.new()
		tag.text = tr("SEGURA")
		tag.font = UiTheme.title_font()
		tag.font_size = 40
		tag.pixel_size = 0.00055
		tag.outline_size = 10
		tag.modulate = UiTheme.MUSTARD
		tag.outline_modulate = UiTheme.INK
		tag.rotation.x = -PI / 2
		tag.position = _slot(i) + Vector3(0, 0.002, CARD.y * 0.5 + 0.018)
		tag.visible = false
		world.add_child(tag)
		_hold_tags.append(tag)
	_chip_root = Node3D.new()
	_chip_root.position = Vector3(0.31, TABLE_Y, 0.2)
	world.add_child(_chip_root)
	_build_paytable()
	_draw_btn = UiTheme.button(tr("TROCAR  [Enter]"), 28)
	_draw_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_draw_btn.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_draw_btn.offset_top = -130
	_draw_btn.offset_bottom = -70
	_draw_btn.pressed.connect(draw_cards)
	add_child(_draw_btn)


## Tabela de prêmios no canto (a linha do jogo que saiu acende).
func _build_paytable() -> void:
	var panel := PanelContainer.new()
	var sb := UiTheme.panel(Color(0.08, 0.06, 0.12, 0.88), UiTheme.MUSTARD, 14, 3)
	for side in ["left", "right", "top", "bottom"]:
		sb.set("content_margin_" + side, 16)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.offset_right = -28
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	panel.add_child(v)
	var head := UiTheme.label(tr("PRÊMIOS (×%d)") % BET, 24, UiTheme.MUSTARD)
	v.add_child(head)
	for row: Array in PAYTABLE:
		var l := UiTheme.label("%s   %d" % [tr(row[1]), row[0]], 20, UiTheme.CREAM, false)
		v.add_child(l)
		_pay_rows.append(l)


func _slot(i: int) -> Vector3:
	return Vector3((i - 2) * SPACING, TABLE_Y + 0.001, ROW_Z)


## Carta deitada na mesa: a face olha para cima e o verso para baixo; virar = girar 180°
## em z. O nó tem "face" (material da carta da vez) e "verso".
func _make_card() -> Node3D:
	var n := Node3D.new()
	var q := QuadMesh.new()
	q.size = CARD
	var face := MeshInstance3D.new()
	face.name = "face"
	face.mesh = q
	face.rotation.x = -PI / 2
	face.position.y = 0.0006
	n.add_child(face)
	var back := MeshInstance3D.new()
	back.name = "verso"
	back.mesh = q
	back.rotation.x = PI / 2
	back.rotation.y = PI
	back.material_override = card_material(BACK)
	n.add_child(back)
	n.rotation.z = PI # começa com o verso para cima
	n.visible = false
	return n


## Material da carta `c` (ou BACK = o verso) no atlas de 14 x 4.
static func card_material(c: int) -> StandardMaterial3D:
	var col := 13 if c == BACK else c / 4
	var row := 0 if c == BACK else c % 4
	var key := row * 14 + col
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(ATLAS)
	m.uv1_scale = Vector3(1.0 / 14.0, 0.25, 1.0)
	m.uv1_offset = Vector3(col / 14.0, row * 0.25, 0.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 0.9
	_mats[key] = m
	return m


func _update_chips() -> void:
	for c in _chip_root.get_children():
		c.queue_free()
	var n := clampi(chips / BET, 0, 40)
	var colors := [Color(0.85, 0.15, 0.15), Color(0.15, 0.35, 0.85), Color(0.08, 0.08, 0.1), Color(0.95, 0.93, 0.86)]
	for i in n:
		var stack := i / 10
		var h := i % 10
		Mats.cylinder(_chip_root, 0.016, 0.0045, Vector3((stack % 2) * 0.036, 0.00225 + h * 0.0047, (stack / 2) * 0.036),
			colors[stack % colors.size()], false)
	set_score(tr("Fichas: %d  ·  Mão %d/%d") % [chips, mini(hands_played + 1, HANDS), HANDS])


func _highlight(mult: int) -> void:
	for i in _pay_rows.size():
		var hit: bool = PAYTABLE[i][0] == mult
		_pay_rows[i].add_theme_color_override("font_color", UiTheme.MUSTARD if hit else UiTheme.CREAM)
		_pay_rows[i].modulate.a = 1.0 if hit or mult == 0 else 0.6


# =================================================================== partida

func _start() -> void:
	chips = START_CHIPS
	hands_played = 0
	_highlight(0)
	_deal()


func _deal() -> void:
	if hands_played >= HANDS or chips < BET:
		_end()
		return
	chips -= BET
	phase = &"deal"
	_update_chips()
	_highlight(0)
	_deck.clear()
	for c in 52:
		_deck.append(c)
	_deck.shuffle()
	hand.clear()
	for i in 5:
		hand.append(_deck.pop_back())
		held[i] = false
		_hold_tags[i].visible = false
	_draw_btn.visible = false
	var tw := create_tween()
	for i in 5:
		var card := _cards[i]
		tw.tween_callback(func() -> void:
			card.visible = true
			card.rotation.z = PI
			card.position = _slot(i) + Vector3(0, 0.05, -0.5)
			(card.get_node("face") as MeshInstance3D).material_override = card_material(hand[i])
			AudioManager.play("ui_click", 1.3 + i * 0.05))
		tw.tween_property(card, "position", _slot(i), 0.12).set_ease(Tween.EASE_OUT)
	for i in 5:
		tw.tween_property(_cards[i], "rotation:z", 0.0, 0.1)
	tw.tween_callback(func() -> void:
		phase = &"hold"
		_draw_btn.visible = true)


## Segura (ou solta) a carta i antes da troca.
func toggle_hold(i: int) -> void:
	if phase != &"hold" or i < 0 or i >= 5:
		return
	held[i] = not held[i]
	_hold_tags[i].visible = held[i]
	var lift := Vector3(0, 0.012, -0.025) if held[i] else Vector3.ZERO
	create_tween().tween_property(_cards[i], "position", _slot(i) + lift, 0.08)
	AudioManager.play("ui_click", 1.6 if held[i] else 1.2)


## Troca as cartas que não estão seguras e paga a mão.
func draw_cards() -> void:
	if phase != &"hold":
		return
	phase = &"draw"
	_draw_btn.visible = false
	var tw := create_tween()
	for i in 5:
		if held[i]:
			continue
		var card := _cards[i]
		hand[i] = _deck.pop_back()
		tw.tween_property(card, "rotation:z", PI, 0.08)
		tw.tween_callback(func() -> void:
			(card.get_node("face") as MeshInstance3D).material_override = card_material(hand[i]))
		tw.tween_property(card, "rotation:z", 0.0, 0.1)
	tw.tween_interval(0.05)
	tw.tween_callback(_pay)


func _pay() -> void:
	phase = &"result"
	var res := evaluate(hand)
	var mult: int = res[0]
	chips += BET * mult
	hands_played += 1
	_update_chips()
	_highlight(mult)
	var at := to_screen(Vector3(0, TABLE_Y + 0.05, ROW_Z - 0.12))
	if mult > 0:
		pop_text("%s  +%d" % [tr(res[1]), BET * mult], at, UiTheme.MUSTARD if mult < 6 else UiTheme.GREEN, 44 if mult < 6 else 56)
		AudioManager.play("correct", 1.0 + minf(mult, 25) * 0.02)
	else:
		pop_text(tr("NADA"), at, UiTheme.CREAM, 36)
	get_tree().create_timer(next_delay).timeout.connect(func() -> void:
		if running and phase == &"result":
			_deal())


func _end() -> void:
	phase = &"result"
	_draw_btn.visible = false
	var head := tr("QUEBROU!") if chips < BET and hands_played < HANDS else tr("FIM DE JOGO")
	finish(head, tr("%d fichas em %d mãos") % [chips, hands_played], chips)


## Carta sob o mouse (índice) ou -1.
func card_at(screen: Vector2) -> int:
	for i in 5:
		var c := _cards[i]
		if not c.visible:
			continue
		var p := c.position
		var poly := PackedVector2Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			poly.append(to_screen(p + Vector3(corner.x * CARD.x * 0.5, 0, corner.y * CARD.y * 0.5)))
		if Geometry2D.is_point_in_polygon(screen, poly):
			return i
	return -1


func _input(event: InputEvent) -> void:
	super(event)
	if not running:
		return
	if event is InputEventMouseButton and event.pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var i := card_at(get_local_mouse_position())
		if i >= 0:
			toggle_hold(i)
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k >= KEY_1 and k <= KEY_5:
			toggle_hold(k - KEY_1)
		elif k == KEY_ENTER or k == KEY_KP_ENTER:
			draw_cards()
