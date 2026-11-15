extends Node
## Diretor do trailer e das capturas da página da Steam. Joga o jogo sozinho, cena por cena,
## enquanto o Godot grava o filme:
##
##   godot --path . --write-movie boteco.avi --fixed-fps 60 -- --trailer
##   godot ... -- --trailer --loc=praia --full      (passeio pelo ponto reformado)
##
## O filme sai no tamanho base do projeto (1600x900). Para 1080p, ponha ao lado do
## project.godot, só durante a gravação, um override.cfg com:
##   [display]
##   window/size/viewport_width=1920
##   window/size/viewport_height=1080
##   window/stretch/scale=1.2
##
## Grava tudo num filme só. Os trechos que valem ficam anotados em
## user://trailer/cuts_<nome>.txt ("CUT cena quadro_inicial quadro_final") e
## tools/trailer/make_trailer.py corta, junta e põe a música. As capturas (sem legenda) e
## a arte de capa (sem HUD, em resolução alta) saem em user://trailer/.
## Como os modos de teste, não lê nem grava o save do jogador.

const OUT := "user://trailer"
const FPS := 60.0
## As mãos do jogador ficam numa camada que a câmera de cinema e a da arte de capa não veem.
const HANDS_LAYER := 1 << 9

var main: Node
var player: PlayerController
var bar: Bar
var orders: OrderSystem
var spawner: CustomerSpawner
var loc := "boteco"
var full := false
var frame := 0
var cuts: PackedStringArray = []
var cine: Camera3D
var layer: CanvasLayer
var caption: Label
var card: Control
var card_big: Label
var card_pre: Label
var card_tag: Label
var _cut_name := ""
var _cut_start := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = get_parent()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--loc="):
			loc = a.trim_prefix("--loc=")
	full = OS.get_cmdline_user_args().has("--full")
	DirAccess.make_dir_recursive_absolute(OUT)
	_build_overlay()
	_run.call_deferred()


func _process(_delta: float) -> void:
	frame += 1
	if main == null or main.shift == null:
		return
	# o relógio e a paciência não andam: ninguém vai embora no meio da filmagem
	if main.shift.running:
		main.shift.time_left = maxf(main.shift.time_left, 270.0)
	for c in spawner.get_children():
		if c is CustomerController and orders.has_order(c):
			var o := orders.get_order(c)
			o.patience_left = maxf(o.patience_left, o.patience_total * 0.8)


# ------------------------------------------------------------------ legenda e cartela

func _build_overlay() -> void:
	layer = CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	caption = UiTheme.outlined(UiTheme.label("", 56, UiTheme.MUSTARD), UiTheme.INK, 18)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.set_anchors_preset(Control.PRESET_TOP_WIDE)
	caption.offset_top = 138.0
	caption.offset_bottom = 214.0
	caption.visible = false
	layer.add_child(caption)

	card = Control.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.visible = false
	layer.add_child(card)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.035, 0.025, 0.93)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	center.add_child(v)
	card_pre = UiTheme.label("", 30, UiTheme.CREAM.darkened(0.15))
	card_pre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(card_pre)
	card_big = UiTheme.outlined(UiTheme.label("PINGUÇO", 210, UiTheme.MUSTARD), UiTheme.INK, 28)
	card_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(card_big)
	card_tag = UiTheme.outlined(UiTheme.label("", 42, UiTheme.RED.lightened(0.15)), UiTheme.INK, 10)
	card_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(card_tag)


func say(text: String) -> void:
	caption.text = text
	caption.visible = text != ""
	if text == "":
		return
	caption.pivot_offset = Vector2(caption.size.x / 2.0, 38.0)
	caption.scale = Vector2(0.6, 0.6)
	caption.modulate.a = 0.0
	var tw := caption.create_tween().set_parallel()
	tw.tween_property(caption, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(caption, "modulate:a", 1.0, 0.15)


func show_card(pre: String, tag_text: String) -> void:
	card_pre.text = pre
	card_tag.text = tag_text
	card.visible = true
	await get_tree().process_frame
	card_big.pivot_offset = card_big.size / 2.0
	card_big.scale = Vector2(0.75, 0.75)
	card_big.create_tween().tween_property(card_big, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------------ cortes e capturas

## `low` = legenda embaixo (quando a tela do jogo já tem título em cima).
func cut(cut_name: String, text := "", low := false) -> void:
	end_cut()
	_cut_name = cut_name
	_cut_start = frame + 2
	caption.offset_top = 792.0 if low else 138.0
	caption.offset_bottom = caption.offset_top + 76.0
	say(text)


func end_cut() -> void:
	if _cut_name == "":
		return
	cuts.append("CUT %s %d %d" % [_cut_name, _cut_start, frame - 1])
	print("  ", cuts[cuts.size() - 1])
	_cut_name = ""
	say("")


## Captura de tela do jogo como o jogador vê (fora dos cortes: sem legenda).
func still(file: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT.path_join("shot_%s_%s.png" % [loc, file]))


## Arte de capa: a cena sem HUD, por outra câmera, na resolução pedida.
func key_art(file: String, size: Vector2i, pos: Vector3, target: Vector3, fov: float) -> void:
	var vp := SubViewport.new()
	vp.size = size
	vp.world_3d = get_viewport().world_3d
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var c := Camera3D.new()
	c.fov = fov
	c.far = 400.0
	c.cull_mask = 0xFFFFF & ~HANDS_LAYER
	vp.add_child(c)
	c.global_position = pos
	c.look_at(target)
	c.current = true
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(OUT.path_join("key_%s_%s.png" % [loc, file]))
	vp.queue_free()


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


## Acelera o jogo até `cond` valer (montagem de cena, fora dos cortes).
func ff(cond: Callable, timeout := 45.0) -> void:
	Engine.time_scale = 4.0
	var n := int(timeout * FPS)
	while not cond.call() and n > 0:
		n -= 1
		await get_tree().process_frame
	Engine.time_scale = 1.0


# ------------------------------------------------------------------ câmera e jogador

func cinema(on: bool) -> void:
	main.hud.visible = not on
	if on:
		hide_hands()
		cine.make_current()
	else:
		player.camera.make_current()


## Tira as mãos (e o que elas seguram agora) da vista das câmeras de fora.
func hide_hands() -> void:
	for v in player.hands.find_children("*", "VisualInstance3D", true, false):
		(v as VisualInstance3D).layers = HANDS_LAYER
	cine.cull_mask = 0xFFFFF & ~HANDS_LAYER


func travel(p0: Vector3, p1: Vector3, t0: Vector3, t1: Vector3, seconds: float, fov := 55.0) -> void:
	cine.fov = fov
	cine.make_current()
	var n := maxi(2, int(seconds * FPS))
	for i in n:
		var f := float(i) / (n - 1)
		cine.global_position = p0.lerp(p1, f)
		cine.look_at(t0.lerp(t1, f))
		await get_tree().process_frame


## Anda até `pos` olhando para `target`, como um jogador faria.
func move(pos: Vector3, target: Vector3, seconds := 0.7) -> void:
	var p0 := player.global_position
	var yaw0 := player.rotation.y
	var pitch0: float = player.get("_pitch")
	var n := maxi(1, int(seconds * FPS))
	for i in n:
		var f := smoothstep(0.0, 1.0, float(i + 1) / n)
		player.global_position = Vector3(lerpf(p0.x, pos.x, f), p0.y, lerpf(p0.z, pos.z, f))
		var d := target - (player.global_position + Vector3(0, player.eye_height, 0))
		var pitch := lerpf(pitch0, atan2(d.y, Vector2(d.x, d.z).length()), f)
		player.rotation.y = lerp_angle(yaw0, atan2(-d.x, -d.z), f)
		player.set("_pitch", pitch)
		player.camera.rotation.x = pitch
		await get_tree().process_frame


func aim(target: Vector3, seconds := 0.5) -> void:
	await move(player.global_position, target, seconds)


func _send(down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = &"interact"
	ev.pressed = down
	Input.parse_input_event(ev)


func press() -> void:
	for attempt in 3:
		_send(true)
		await get_tree().physics_frame
		if Input.is_action_pressed("interact"):
			break
	await get_tree().physics_frame
	_send(false)
	await get_tree().physics_frame


func hold(seconds: float) -> void:
	_send(true)
	var n := int(seconds * FPS)
	for i in n:
		await get_tree().process_frame
		if not Input.is_action_pressed("interact"):
			_send(true)
	_send(false)
	await get_tree().physics_frame


func force_order(c: CustomerController, bev_id: StringName) -> void:
	orders.cancel(c)
	c.state = CustomerController.State.ORDERING
	orders.create_order(c, bev_id, 90.0)


func customers() -> Array[CustomerController]:
	var list: Array[CustomerController] = []
	for c in spawner.get_children():
		if c is CustomerController:
			list.append(c)
	list.sort_custom(func(a: CustomerController, b: CustomerController) -> bool: return a.global_position.x < b.global_position.x)
	return list


func all_ordering() -> bool:
	for c in customers():
		if not orders.has_order(c):
			return false
	return true


# ------------------------------------------------------------------ roteiro

func _run() -> void:
	player = main.player
	bar = main.bar
	orders = main.order_system
	spawner = main.spawner
	cine = Camera3D.new()
	cine.far = 400.0
	main.world.add_child(cine)
	# a música entra na montagem (inteira, sem cortes); aqui ficam só os efeitos
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
	main._start_shift()
	spawner.stop()
	main.challenge.enabled = false
	# mesma semente = mesmos lugares e mesmas falas: a arte de capa sai igual toda vez
	seed(20261115)
	orders.rng.seed = 20261115
	print("=== TRAILER %s%s ===" % [loc, " (reformado)" if full else ""])
	if full:
		await _seq_tour()
	else:
		await _seq_boteco()
	end_cut()
	var f := FileAccess.open(OUT.path_join("cuts_%s%s.txt" % [loc, "_full" if full else ""]), FileAccess.WRITE)
	f.store_string("\n".join(cuts) + "\n")
	f.close()
	print("TRAILER OK")
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().quit(0)


## O boteco original: o jogo inteiro em 40 segundos.
func _seq_boteco() -> void:
	var tio := spawner.spawn(CustomerDatabase.get_profile(&"tiozao"))
	var fofo := spawner.spawn(CustomerDatabase.get_profile(&"fofoqueira"))
	var mal := spawner.spawn(CustomerDatabase.get_profile(&"malandro"))
	var val := spawner.spawn(CustomerDatabase.get_profile(&"valentao"))
	await ff(all_ordering)
	force_order(tio, &"caipirinha")
	await wait(0.6)

	# ---- abertura
	cinema(true)
	cine.global_position = Vector3(-3.4, 1.9, -1.5)
	cine.look_at(Vector3(0.6, 1.3, 0.6))
	await show_card("UM JOGO DE BUTECO", "Encha o copo. Esvazie o juízo.")
	cut("logo")
	await wait(3.4)
	end_cut()
	card.visible = false

	# ---- o bar, visto de trás do balcão
	cut("bar", "VOCÊ É O DONO DO BAR DO PINGUÇO")
	await travel(Vector3(-3.6, 1.95, -1.6), Vector3(-2.0, 1.7, -1.25), Vector3(0.4, 1.3, 0.6), Vector3(0.9, 1.3, 0.7), 3.6, 60.0)
	end_cut()
	await key_art("bar_wide", Vector2i(3840, 2160), Vector3(-2.6, 1.8, -1.4), Vector3(0.6, 1.3, 0.65), 58.0)

	# ---- o pedido
	cinema(false)
	var head := tio.head_position() + Vector3(0, -0.22, 0)
	player.global_position = Vector3(tio.global_position.x + 0.55, 0.05, -1.05)
	await aim(head + Vector3(0.35, 0.1, 0), 0.1)
	await wait(0.5)
	await still("01_pedido")
	cut("pedido", "ESCUTE O PEDIDO")
	await aim(head, 2.4)
	end_cut()

	# ---- o preparo: copo, garrafa, segurar para servir
	var bev := BeverageDatabase.get_beverage(orders.get_order(tio).beverage_id)
	var stack: GlassStack = bar.glass_stacks[0]
	var station: PrepStation = bar.prep_stations[0]
	for ps: PrepStation in bar.prep_stations:
		if absf(ps.global_position.x - tio.global_position.x) < absf(station.global_position.x - tio.global_position.x):
			station = ps
	var disp: BottleDispenser = bar.dispensers[bev.id]
	cut("preparo", "PREPARE NO CAPRICHO")
	await move(Vector3(stack.global_position.x, 0.05, -1.3), stack.global_position + Vector3(0, 0.1, 0), 0.9)
	await wait(0.2)
	await press()
	if not player.held.is_empty_glass():
		player.interaction.force_interact(stack)
	await wait(0.25)
	await move(Vector3(station.global_position.x, 0.05, -0.9), station.global_position + Vector3(0, 0.05, 0), 0.9)
	await wait(0.15)
	await press()
	if station.state != PrepStation.State.GLASS:
		player.interaction.force_interact(station)
	await wait(0.2)
	await move(Vector3(disp.global_position.x, 0.05, -1.25), disp.global_position + Vector3(0, 0.12, 0), 0.8)
	await wait(0.15)
	await press()
	if not player.held.is_bottle():
		player.interaction.force_interact(disp)
	await wait(0.25)
	await move(Vector3(station.global_position.x, 0.05, -0.9), station.global_position + Vector3(0, 0.05, 0), 0.8)
	await wait(0.2)
	await hold(BarProgress.prep_time_of(bev) + 0.35)
	await wait(0.4)
	end_cut()
	await still("02_preparo")
	if station.state == PrepStation.State.READY:
		await press()
	if not player.held.is_served_glass():
		player.set_held(HeldItem.glass(bev))

	# ---- a entrega
	cut("entrega", "E SIRVA ATÉ O FREGUÊS CAPOTAR")
	await move(Vector3(tio.global_position.x, 0.05, -0.7), tio.head_position() + Vector3(0, -0.25, 0), 0.8)
	await wait(0.2)
	await press()
	if player.held.is_served_glass():
		tio.receive(player)
	await wait(2.1)
	end_cut()
	await still("03_na_mosca")

	# ---- quanto mais bêbado, mais enrolado
	val.drunk_level = val.profile.tolerance * 0.62
	fofo.drunk_level = fofo.profile.tolerance * 0.86
	mal.drunk_level = mal.profile.tolerance * 0.9
	tio.drunk_level = tio.profile.tolerance * 0.45
	force_order(val, &"cerveja")
	force_order(fofo, &"batida")
	force_order(mal, &"pinga")
	await ff(func() -> bool: return orders.has_order(tio), 20.0)
	var list := customers()
	player.global_position = Vector3(0.0, 0.05, -1.35)
	await aim(list[0].head_position() + Vector3(0.6, -0.1, 0), 0.1)
	await wait(1.2)
	await still("04_bebados")
	cut("bebados", "QUANTO MAIS BÊBADO, MAIS ENROLADO O PEDIDO")
	await aim(list[list.size() - 1].head_position() + Vector3(-0.6, -0.1, 0), 4.2)
	end_cut()
	await key_art("fregueses", Vector2i(3840, 2160), Vector3(0.2, 1.5, -1.0), Vector3(0.0, 1.36, 0.6), 64.0)
	await key_art("hero", Vector2i(3840, 1240), Vector3(0.0, 1.5, -1.2), Vector3(0.0, 1.38, 0.6), 40.0)
	await key_art("vertical", Vector2i(2400, 3600), Vector3(fofo.global_position.x - 0.35, 1.42, -0.95),
		Vector3(fofo.global_position.x, 1.3, 0.5), 52.0)
	await key_art("vertical_b", Vector2i(2400, 3600), Vector3(mal.global_position.x + 0.3, 1.42, -0.95),
		Vector3(mal.global_position.x, 1.3, 0.5), 52.0)

	# ---- capotou
	force_order(mal, &"pinga")
	mal.drunk_level = mal.profile.tolerance - 1.0
	player.global_position = Vector3(mal.global_position.x, 0.05, -0.7)
	await aim(mal.head_position() + Vector3(0, -0.25, 0), 0.1)
	player.set_held(HeldItem.glass(BeverageDatabase.get_beverage(&"pinga")))
	await wait(0.3)
	hide_hands()
	cine.fov = 56.0
	cine.make_current()
	var m := mal.global_position
	var side := -1.0 if m.x > 0.0 else 1.0 # a câmera fica do lado que tem mais balcão
	cut("capotou")
	mal.receive(player)
	travel(Vector3(m.x + side * 2.3, 1.95, -1.45), Vector3(m.x + side * 1.9, 1.75, -1.2),
		Vector3(m.x - side * 0.2, 1.25, 0.45), Vector3(m.x - side * 0.1, 1.1, 0.4), 6.0, 56.0)
	await ff_real(func() -> bool: return mal.state == CustomerController.State.ASLEEP, 7.0)
	await wait(2.2)
	end_cut()
	await still("05_capotou")
	player.camera.make_current()

	# ---- as garrafas do expediente
	player.global_position = Vector3(0.0, 0.05, -1.1)
	await aim(Vector3(0.0, 1.25, 0.5), 0.1)
	await wait(0.4)
	cut("garrafas")
	var options: Array = main.perks.offer()
	await wait(3.6)
	end_cut()
	await still("06_garrafas")
	var plain := 0
	for i in options.size():
		if not options[i].get("rare", false):
			plain = i
			break
	main.perks.pick(plain)
	await wait(1.0)
	cut("absinto", "E QUANDO SAI O ABSINTO...", true)
	main.perks.offer(true)
	await wait(2.6)
	var rare := 0
	for i in main.perks.pending.size():
		if main.perks.pending[i].get("rare", false):
			rare = i
	main.perks.pick(rare)
	await wait(1.0)
	if main.perks.absinto_bottle:
		await aim(main.perks.absinto_bottle.global_position + Vector3(0, 0.2, 0), 1.2)
	await wait(1.6)
	end_cut()
	await still("07_absinto")

	# ---- o caderninho
	main._close_bar()
	BarProgress.register_cash += 1800
	await wait(0.4)
	player.interaction.force_interact(bar.cash_register)
	player.interaction.force_interact(bar.cash_register)
	await wait(0.5)
	cut("caderninho", "INVISTA A FÉRIA: MELHORIAS E REFORMAS", true)
	await wait(1.5)
	main.hud._shop_tab = &"reform"
	main.hud._refresh_shop()
	await wait(1.7)
	end_cut()
	await still("08_caderninho")

	# ---- cartela final
	GameManager.set_state(GameManager.State.CLOSED)
	cinema(true)
	cine.fov = 60.0
	cine.global_position = Vector3(-3.4, 1.9, -1.5)
	cine.look_at(Vector3(0.6, 1.3, 0.6))
	await show_card("EM BREVE", "Demo na Steam · adicione à lista de desejos")
	cut("final")
	await wait(4.2)
	end_cut()


## Espera `cond` em tempo normal (dentro de um corte).
func ff_real(cond: Callable, timeout: float) -> void:
	var n := int(timeout * FPS)
	while not cond.call() and n > 0:
		n -= 1
		await get_tree().process_frame


## Um ponto reformado e cheio: passeio de câmera e a visão de quem atende.
func _seq_tour() -> void:
	var ids: Array[StringName] = [&"malandro", &"fofoqueira", &"universitario", &"tiozao", &"falante", &"valentao"]
	for i in bar.seats.size():
		spawner.spawn(CustomerDatabase.get_profile(ids[i % ids.size()]))
	await ff(all_ordering)
	var list := customers()
	for i in list.size():
		list[i].drunk_level = list[i].profile.tolerance * [0.3, 0.7, 0.5, 0.88, 0.15, 0.6][i % 6]
	await wait(0.8)
	var texts := {
		"boteco": "REFORME O BOTECO DO SEU JEITO",
		"praia": "MUDE DE PONTO: PÉ NA AREIA",
		"rooftop": "E CHEGUE AO ROOFTOP DA CIDADE",
	}
	cinema(true)
	cut("salao_" + loc, texts.get(loc, ""))
	await travel(Vector3(-4.6, 2.3, 4.8), Vector3(-2.8, 1.9, 3.5), Vector3(0.8, 1.2, 0.0), Vector3(1.2, 1.25, -0.6), 3.6, 62.0)
	end_cut()
	cut("balcao_" + loc, texts.get(loc, ""))
	await travel(Vector3(3.6, 1.95, -1.6), Vector3(2.2, 1.72, -1.25), Vector3(-0.6, 1.3, 0.6), Vector3(-1.2, 1.3, 0.8), 3.6, 62.0)
	end_cut()
	await key_art("bar_wide", Vector2i(3840, 2160), Vector3(2.8, 1.8, -1.4), Vector3(-0.6, 1.3, 0.65), 60.0)
	await key_art("salao", Vector2i(3840, 2160), Vector3(-3.6, 2.1, 4.2), Vector3(1.0, 1.2, -0.3), 62.0)
	cinema(false)
	player.global_position = Vector3(0.6, 0.05, -1.3)
	await aim(list[0].head_position() + Vector3(0.9, -0.05, 0), 0.1)
	await wait(1.0)
	await still("01_balcao")
	cut("atendendo_" + loc, texts.get(loc, ""))
	await aim(list[list.size() - 1].head_position() + Vector3(-0.9, -0.05, 0), 3.4)
	end_cut()
	await still("02_balcao")
	if loc == "rooftop":
		# o drop do DJ: a luz de balada pinta o terraço
		main.challenge.enabled = true
		main.challenge.drop()
		await wait(1.2)
		cut("balada", "CADA PONTO TEM O SEU DESAFIO", true)
		await aim(list[0].head_position() + Vector3(0.9, 0.0, 0), 3.2)
		end_cut()
		await still("03_balada")
