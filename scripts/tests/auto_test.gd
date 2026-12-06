extends Node
## Teste automatizado de ponta a ponta. Rode com:
##   godot --path pinguco -- --autotest            (com janela; adicione --shots para screenshots)
##   godot --headless --path pinguco -- --autotest
## Joga um turno simulando o jogador e valida os critérios principais.

var main: Node
var failures: PackedStringArray = []
var passes := 0
var shots := false
var shot_dir := "user://shots"


func _ready() -> void:
	main = get_parent()
	shots = OS.get_cmdline_user_args().has("--shots")
	if shots:
		DirAccess.make_dir_recursive_absolute(shot_dir)
	_run.call_deferred()


func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("  [ok] ", what)
	else:
		failures.append(what)
		print("  [FALHOU] ", what)


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func shot(file: String) -> void:
	if not shots:
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot_dir.path_join(file + ".png"))
	print("  [shot] ", ProjectSettings.globalize_path(shot_dir.path_join(file + ".png")))


func _run() -> void:
	print("=== PINGUÇO AUTOTEST ===  renderer: ", RenderingServer.get_current_rendering_method())
	var player: PlayerController = main.player
	var bar: Bar = main.bar
	var spawner: CustomerSpawner = main.spawner
	var orders: OrderSystem = main.order_system

	# ---------------------------------------------------------------- menu
	GameManager.set_state(GameManager.State.MENU)
	await wait(0.5)
	await shot("01_menu")
	if shots:
		var menu: MainMenu = main.hud._menu
		for page: StringName in [&"splash", &"howto", &"options", &"confirm"]:
			menu.show_page(page)
			await wait(1.6 if page == &"splash" else 0.3)
			await shot("01_menu_%s" % page)
			if page == &"options":
				(menu._options_panel._tab_buttons[&"controls"] as Button).button_pressed = true
				await wait(0.3)
				await shot("01_menu_options_controles")
				menu._options_panel.focus_first()
		menu.show_page(&"main")
	main._start_shift()
	spawner.stop() # controlamos os fregueses manualmente
	await wait(0.3)
	check(GameManager.is_playing(), "turno iniciou (estado PLAYING)")
	check(BeverageDatabase.drinks().size() >= 12, "%d bebidas registradas" % BeverageDatabase.drinks().size())
	check(BeverageDatabase.foods().size() >= 2, "salgados registrados")
	var all_drinks_placed := true
	for bev in BeverageDatabase.drinks():
		if not bar.dispensers.has(bev.id):
			all_drinks_placed = false
			print("     sem dispenser: ", bev.id)
	check(all_drinks_placed, "toda bebida tem garrafa no cenário")
	var all_foods_placed := true
	for food in BeverageDatabase.foods():
		all_foods_placed = all_foods_placed and bar.snack_trays.has(food.id)
	check(all_foods_placed, "todo salgado tem bandeja na estufa")
	check(CustomerDatabase.all().size() >= 6, "%d tipos de freguês" % CustomerDatabase.all().size())
	check(bar.seats.size() >= 3, "pelo menos 3 posições de cliente")

	# ---------------------------------------------------------------- movimento
	var p0 := player.global_position
	Input.action_press("move_forward")
	await wait(0.6)
	Input.action_release("move_forward")
	await wait(0.2)
	check(player.global_position.distance_to(p0) > 0.3, "WASD move o jogador")
	check(player.is_on_floor(), "gravidade/colisão: jogador no chão")
	# tenta atravessar o balcão
	for i in 60:
		Input.action_press("move_forward")
		await get_tree().physics_frame
	Input.action_release("move_forward")
	check(player.global_position.z < -0.3, "balcão bloqueia o jogador (z=%.2f)" % player.global_position.z)
	var yaw0 := player.rotation.y
	player.apply_look(Vector2(120, 40))
	check(absf(player.rotation.y - yaw0) > 0.1, "mouse gira a câmera")
	await shot("02_counter_view")

	# ---------------------------------------------------------------- raycast de interação
	player.global_position = Vector3(bar.glass_stacks[0].global_position.x, 0.05, -1.3)
	await wait(0.1)
	_aim_at(player, bar.glass_stacks[0].global_position + Vector3(0, 0.1, 0))
	await wait(0.25)
	check(player.interaction.focused == bar.glass_stacks[0], "mirar nos copos foca a pilha de copos")
	await shot("03_aim_glasses")
	if shots:
		var keep_pos := player.global_position
		player.global_position = Vector3(-0.9, 0.05, -1.2)
		_aim_at(player, Vector3(-0.9, 1.35, -2.45))
		await wait(0.3)
		await shot("03b_shelves")
		player.global_position = Vector3(2.6, 0.05, -0.9)
		_aim_at(player, Vector3(3.35, 1.15, -2.2))
		await wait(0.3)
		await shot("03d_fridge")
		player.global_position = Vector3(3.3, 0.05, 0.9)
		_aim_at(player, Vector3(5.2, 2.3, 1.4))
		await wait(0.3)
		await shot("03e_tv")
		player.global_position = Vector3(2.6, 0.05, -1.0)
		_aim_at(player, bar.snack_trays.values()[0].global_position)
		await wait(0.3)
		await shot("03c_snacks")
		player.global_position = keep_pos
		_aim_at(player, bar.glass_stacks[0].global_position + Vector3(0, 0.1, 0))
		await wait(0.25)
	await _press_interact()
	await wait(0.1)
	check(player.held.is_empty_glass(), "tecla E pega um copo")

	# ---------------------------------------------------------------- clientes
	var tiozao := spawner.spawn(CustomerDatabase.get_profile(&"tiozao"))
	var valentao := spawner.spawn(CustomerDatabase.get_profile(&"valentao"))
	var falante := spawner.spawn(CustomerDatabase.get_profile(&"falante"))
	check(tiozao != null and valentao != null and falante != null, "3 tipos de cliente surgem")
	Engine.time_scale = 4.0
	await _wait_for(func() -> bool: return orders.has_order(tiozao) and orders.has_order(valentao) and orders.has_order(falante), 30.0)
	Engine.time_scale = 1.0
	check(orders.has_order(tiozao), "clientes sentam e fazem pedidos")
	player.global_position = Vector3(0, 0.05, -1.0)
	_aim_at(player, tiozao.head_position() + Vector3(0, -0.3, 0))
	await wait(0.4)
	await shot("04_orders")
	await _side_shot("04b_lado", Vector3(-0.8, 1.2, 0.6))
	await _side_shot("04b_lado_frente", Vector3(-0.8, 1.2, 0.6), Vector3(-0.9, 0.5, -1.7))
	print("  FPS=", Engine.get_frames_per_second(), " draw_calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " objs=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))

	# ---------------------------------------------------------------- fluxo de preparo pelo raycast
	var station: PrepStation = bar.prep_stations[0]
	player.global_position = Vector3(station.global_position.x, 0.05, -0.9)
	_aim_at(player, station.global_position + Vector3(0, 0.05, 0))
	await wait(0.25)
	check(player.interaction.focused == station, "mirar na área de preparo foca a estação")
	await _press_interact()
	check(station.state == PrepStation.State.GLASS, "copo apoiado na área de preparo")

	var order := orders.get_order(tiozao)
	var bev := BeverageDatabase.get_beverage(order.beverage_id)
	player.interaction.force_interact(bar.dispensers[bev.id])
	check(player.held.is_bottle() and player.held.beverage == bev, "pega a garrafa de %s" % bev.display_name)
	check(not bar.dispensers[bev.id].model.visible, "garrafa sai da prateleira")
	_aim_at(player, station.global_position + Vector3(0, 0.05, 0))
	await wait(0.2)
	_send_interact(true)
	await shot("05_pouring")
	for i in 6:
		await wait((bev.prep_time + 0.5) / 6.0)
		if not Input.is_action_pressed("interact"):
			print("  dbg: E solto pelo SO, reenviando")
			_send_interact(true)
	_send_interact(false)
	await wait(0.1)
	check(station.state == PrepStation.State.READY and station.beverage == bev, "segurar E prepara a bebida (%.1fs)" % bev.prep_time)
	check(player.held.is_empty(), "garrafa volta sozinha ao lugar")
	check(bar.dispensers[bev.id].model.visible, "garrafa reaparece na prateleira")
	await _press_interact()
	check(player.held.is_served_glass() and player.held.beverage == bev, "pega o copo pronto")

	# ---------------------------------------------------------------- validação de entrega
	var money0: int = GameManager.stats.money
	# entrega para o cliente errado (se ele pediu outra coisa)
	var other := valentao if orders.get_order(valentao).beverage_id != bev.id else falante
	if orders.get_order(other).beverage_id != bev.id:
		other.receive(player)
		check(GameManager.stats.wrong == 1, "entregar ao cliente errado conta como erro")
		check(player.held.is_served_glass(), "copo recusado continua na mão")
		check(GameManager.stats.correct == 0, "entrega errada não conta como acerto")
	player.global_position = Vector3(tiozao.global_position.x, 0.05, -0.7)
	await wait(0.1)
	_aim_at(player, tiozao.head_position() + Vector3(0, -0.25, 0))
	await wait(0.25)
	check(player.interaction.focused is CustomerHitbox, "mirar no cliente foca o cliente")
	await _press_interact()
	check(GameManager.stats.correct == 1, "entrega correta validada")
	check(GameManager.stats.money > money0, "dinheiro aumentou (R$ %d)" % GameManager.stats.money)
	check(tiozao.drunk_level > 0.0 or bev.strength <= 0.0, "embriaguez do Tiozão mudou conforme a bebida (%.0f)" % tiozao.drunk_level)
	check(valentao.drunk_level == 0.0, "embriaguez é individual (Valentão ainda 0)")
	await wait(0.8)
	await shot("06_drinking")
	await _side_shot("06b_lado", tiozao.global_position + Vector3(0, 1.25, -0.3))
	await _side_shot("06b_lado_frente", tiozao.global_position + Vector3(0, 1.25, -0.3), Vector3(-0.9, 0.5, -1.7))

	# ---------------------------------------------------------------- pedido atrasado
	var vo := orders.get_order(valentao)
	vo.patience_left = 0.05
	await wait(0.3)
	check(GameManager.stats.late >= 1, "pedido atrasado detectado")

	# ---------------------------------------------------------------- fome e salgados
	check(main.hud.find_children("*", "StatusTag", true, false).size() >= 3, "bafômetro sobre a cabeça de cada freguês")
	player.set_held(HeldItem.empty())
	player.interaction.force_interact(bar.snack_trays[&"coxinha"])
	check(player.held.is_food() and player.held.beverage.id == &"coxinha", "pega coxinha na estufa")
	orders.cancel(falante)
	falante.state = CustomerController.State.ORDERING
	orders.create_order(falante, &"coxinha", 30.0)
	falante.drunk_level = 50.0
	falante.hunger = 1.0
	var food_text := orders.get_order(falante).text
	falante.receive(player)
	check(GameManager.stats.food_served == 1, "salgado entregue (pedido: \"%s\")" % food_text)
	check(falante.drunk_level < 50.0, "salgado corta o porre (%.0f → %.1f)" % [50.0, falante.drunk_level])
	check(falante.hunger == 0.0, "salgado mata a fome")
	check(tiozao.hunger > 0.0 or tiozao.drinks == 0 or BeverageDatabase.get_beverage(tiozao.last_beverage).strength <= 0.0, "bebida alcoólica dá fome")
	var hungry_test := CustomerController.new()
	hungry_test.profile = CustomerDatabase.get_profile(&"universitario")
	hungry_test.hunger = 1.0
	hungry_test.drunk_level = hungry_test.profile.tolerance * 0.3 # alegre: a larica já bateu
	var got_food := false
	for k in 30:
		got_food = got_food or BeverageDatabase.get_beverage(hungry_test._pick_order_item()).is_food()
	check(got_food, "freguês com fome pede salgado")
	hungry_test.free()

	# ---------------------------------------------------------------- progressão até capotar
	print("  -- pedidos do Tiozão conforme bebe:")
	var stages_seen := {}
	var guard := 0
	Engine.time_scale = 4.0
	while is_instance_valid(tiozao) and tiozao.state != CustomerController.State.PASSING_OUT \
			and tiozao.state != CustomerController.State.ASLEEP and guard < 30:
		guard += 1
		await _wait_for(func() -> bool: return not is_instance_valid(tiozao) or orders.has_order(tiozao) or tiozao.state == CustomerController.State.PASSING_OUT, 30.0)
		if not is_instance_valid(tiozao) or not orders.has_order(tiozao):
			break
		var o := orders.get_order(tiozao)
		stages_seen[o.stage] = true
		print("     [%s] \"%s\"  pistas=%s  (bebida real: %s)" % [DrunkennessSystem.STAGE_NAMES[o.stage], o.text, _clue_str(o.clues), o.beverage_id])
		var ob := BeverageDatabase.get_beverage(o.beverage_id)
		player.set_held(HeldItem.food(ob) if ob.is_food() else HeldItem.glass(ob))
		tiozao.receive(player)
		if o.stage >= 2 and not stages_seen.has(&"shot_drunk"):
			stages_seen[&"shot_drunk"] = true
			Engine.time_scale = 1.0
			_aim_at(player, tiozao.head_position() + Vector3(0, -0.3, 0))
			await wait(0.3)
			await shot("07_drunk_customer")
			Engine.time_scale = 4.0
	check(stages_seen.has(0) and stages_seen.has(1) and stages_seen.has(2), "pedidos passam por vários estágios de embriaguez (%s)" % str(stages_seen.keys()))
	await _wait_for(func() -> bool: return is_instance_valid(tiozao) and tiozao.state == CustomerController.State.ASLEEP, 10.0)
	Engine.time_scale = 1.0
	check(GameManager.stats.passed_out >= 1, "cliente capotou")
	check(is_instance_valid(tiozao) and tiozao.state == CustomerController.State.ASLEEP, "cliente dormindo no balcão")
	check(not orders.has_order(tiozao), "cliente capotado não pede mais")
	_aim_at(player, tiozao.head_position() + Vector3(0, -0.5, 0))
	await wait(1.2)
	await shot("08_passed_out")
	await _side_shot("08b_lado", tiozao.global_position + Vector3(0, 1.15, -0.3))
	await _side_shot("08b_lado_frente", tiozao.global_position + Vector3(0, 1.15, -0.3), Vector3(-0.9, 0.5, -1.7))
	var seat := tiozao.seat
	Engine.time_scale = 4.0
	await _wait_for(func() -> bool: return seat.occupant != tiozao, 20.0)
	Engine.time_scale = 1.0
	check(seat.occupant != tiozao, "cliente libera a banqueta depois de capotar")
	var newcomer := spawner.spawn()
	check(newcomer != null, "novo freguês pode ocupar a posição")

	# ---------------------------------------------------------------- distorção (verificação estatística)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var prof := CustomerDatabase.get_profile(&"falante")
	var all_ok := true
	for b in BeverageDatabase.all():
		if b.is_food():
			continue
		for st in 4:
			for k in 20:
				var r := DrunkennessSystem.compose_order(prof, b, st, &"", rng)
				var clue_count := int(r.clues.color) + int(r.clues.letter) + int(r.clues.symbol)
				if clue_count < 1 or (st <= 1 and clue_count < 3):
					all_ok = false
				if st == 0 and not r.text.to_lower().contains(b.local_name().to_lower()):
					all_ok = false
	check(all_ok, "pedidos sóbrios são claros e todo pedido mantém ao menos uma pista visual")

	# ---------------------------------------------------------------- garrafas do expediente
	var perks: ShiftPerks = main.perks
	var options := perks.offer()
	await wait(1.2)
	check(GameManager.state == GameManager.State.PERK and options.size() == 3 and get_tree().paused,
		"três garrafas aparecem e o expediente para")
	await shot("08b_garrafas")
	# O sorteio comum pode trazer o absinto (5%); aqui pega uma garrafa comum, porque
	# o absinto é exercitado logo abaixo e não entra no sorteio com a hora dele ligada.
	var plain_i := 0
	for i in options.size():
		if not options[i].get("rare", false):
			plain_i = i
			break
	perks.pick(plain_i)
	check(GameManager.is_playing() and ShiftPerks.active.size() == 1,
		"pegar uma garrafa aplica o efeito e o expediente continua (%s)" % options[plain_i].name)
	check(not BeverageDatabase.ids().has(&"absinto") and BeverageDatabase.get_beverage(&"absinto") != null,
		"absinto existe mas fica fora do cardápio")
	# azar só vem escondido: rodada comum é toda da sorte; a surpresa tem no máximo uma ruim
	var rule_ok := true
	var saw_bad := false
	for k in 400:
		var r := perks.roll()
		var bads := r.filter(func(p: Dictionary) -> bool: return not p.good).size()
		saw_bad = saw_bad or bads > 0
		if (bads > 0 and not perks.mystery) or bads > 1:
			rule_ok = false
	check(rule_ok and saw_bad, "garrafa do azar só aparece na rodada surpresa, e no máximo uma")
	var S := SeasonalDecor.Season
	check(SeasonalDecor.season_of(12, 24) == S.NATAL and SeasonalDecor.season_of(1, 6) == S.NATAL
		and SeasonalDecor.season_of(1, 7) == S.NONE and SeasonalDecor.season_of(10, 31) == S.HALLOWEEN
		and SeasonalDecor.season_of(11, 3) == S.NONE, "época da decoração: Natal até Reis, Halloween em outubro")
	var surprise := perks.offer(false, true)
	await wait(1.2)
	await shot("08e_garrafas_surpresa")
	check(perks.mystery and GameManager.state == GameManager.State.PERK, "rodada surpresa: garrafas viradas na tela")
	var good_i := 0
	for i in surprise.size():
		if surprise[i].good and not surprise[i].get("rare", false):
			good_i = i
			break
	perks.pick(good_i)
	perks.offer(true)
	await wait(1.6)
	await shot("08c_garrafa_rara")
	var rare_i := -1
	for i in perks.pending.size():
		if perks.pending[i].get("rare", false):
			rare_i = i
	check(rare_i >= 0, "a garrafa rara de absinto entra no sorteio")
	perks.pick(rare_i)
	await wait(0.5)
	await shot("08d_absinto")
	check(ShiftPerks.absinto_on() and perks.absinto_bottle != null, "absinto: a garrafa aparece no balcão")
	Engine.time_scale = 4.0
	await _wait_for(func() -> bool: return is_instance_valid(newcomer) and orders.has_order(newcomer), 30.0)
	Engine.time_scale = 1.0
	check(orders.has_order(newcomer) and orders.get_order(newcomer).beverage_id == &"absinto", "na hora do absinto o freguês pede absinto")
	_aim_at(player, perks.absinto_bottle.global_position + Vector3(0, 0.2, 0))
	await wait(0.4)
	await shot("08e_absinto_garrafa")
	var passed_before: int = GameManager.stats.passed_out
	var money_before: int = GameManager.stats.money
	player.set_held(HeldItem.glass(BeverageDatabase.get_beverage(&"absinto")))
	await wait(0.3)
	await shot("08f_absinto_copo")
	newcomer.receive(player)
	Engine.time_scale = 4.0
	await _wait_for(func() -> bool: return GameManager.stats.passed_out > passed_before, 15.0)
	Engine.time_scale = 1.0
	check(GameManager.stats.passed_out > passed_before, "uma dose de absinto capota o freguês")
	check(GameManager.stats.money - money_before >= ShiftPerks.ABSINTO_BONUS + 30, "capote de absinto rende extra (R$ %d)" % (GameManager.stats.money - money_before))
	ShiftPerks.absinto_left = 0.01
	await wait(0.5)
	# A garrafa fica enquanto alguém ainda espera absinto; se outro freguês pediu
	# durante a hora, o teste aguarda esse pedido fechar em vez de falhar.
	var still_waiting := orders.count_of(&"absinto")
	if still_waiting > 0:
		print("  dbg: %d freguês(es) ainda esperando absinto; garrafa presente=%s" % [still_waiting, perks.absinto_bottle != null])
		check(perks.absinto_bottle != null, "a garrafa de absinto fica enquanto alguém espera a dose")
		Engine.time_scale = 4.0
		await _wait_for(func() -> bool: return perks.absinto_bottle == null, 30.0)
		Engine.time_scale = 1.0
	check(perks.absinto_bottle == null, "passada a hora, a garrafa de absinto some")

	# ---------------------------------------------------------------- fim de turno
	main.shift.time_left = 0.2
	await wait(0.6)
	check(GameManager.state == GameManager.State.RESULTS, "turno termina e mostra resultados")
	await shot("09_results")

	# ---------------------------------------------------------------- bar fechado: caixa
	var earned: int = GameManager.stats.money
	check(BarProgress.register_cash == earned, "féria do turno vai pra gaveta do caixa (R$ %d)" % earned)
	main._close_bar()
	await wait(0.3)
	check(GameManager.is_closed(), "fechar o caixa deixa o bar fechado (estado CLOSED)")
	BarProgress.register_cash += 500 # garante saldo para testar o investimento
	var bank0 := BarProgress.bank
	player.interaction.force_interact(bar.cash_register)
	check(BarProgress.register_cash == 0 and BarProgress.bank == bank0 + earned + 500, "recolher a gaveta passa o dinheiro pro saldo")
	player.interaction.force_interact(bar.cash_register)
	check(GameManager.state == GameManager.State.SHOP, "caixa vazia abre o caderninho de investimentos")
	await wait(0.2)
	await shot("10_shop")
	if shots:
		for tab: StringName in [&"reform", &"move"]:
			main.hud._shop_tab = tab
			main.hud._refresh_shop()
			await wait(0.2)
			await shot("10_shop_%s" % tab)
		main.hud._shop_tab = &"service"
	var cost := BarProgress.next_cost(&"cardapio")
	var bank1 := BarProgress.bank
	check(BarProgress.buy(&"cardapio") and BarProgress.bank == bank1 - cost and BarProgress.level(&"cardapio") == 1,
		"comprar melhoria desconta do saldo")
	var cerveja := BeverageDatabase.get_beverage(&"cerveja")
	check(BarProgress.price_of(cerveja) > cerveja.price, "cardápio reajustado aumenta o preço")
	BarProgress.bank = 0
	check(not BarProgress.buy(&"neon"), "sem saldo não compra")
	GameManager.set_state(GameManager.State.CLOSED)

	# ---------------------------------------------------------------- bar fechado: arrumação
	var beer: BottleDispenser = bar.dispensers[&"cerveja"]
	var empty: BottleSlot = null
	for sl: BottleSlot in bar.bottle_slots.values():
		if sl.occupant == null and String(sl.id).begins_with("shelf_"):
			empty = sl
			break
	check(empty != null, "prateleira tem lugar vazio para arrumar")
	player.interaction.force_interact(beer)
	check(player.held.is_bottle() and player.held.source == beer, "pega garrafa com o bar fechado")
	if shots:
		player.global_position = Vector3(empty.global_position.x, player.global_position.y, -1.3)
		_aim_at(player, empty.global_position + Vector3(0, 0.15, 0))
		await wait(0.3)
		check(player.interaction.focused == empty, "mirar num lugar vazio foca o lugar")
		await shot("11a_arrange")
	player.interaction.force_interact(empty)
	check(beer.slot == empty and beer.get_parent() == empty and beer.model.visible and player.held.is_empty(),
		"garrafa guardada em outro lugar")
	check(BarProgress.slot_of(&"cerveja") == empty.id, "arrumação registrada no progresso")
	var pinga: BottleDispenser = bar.dispensers[&"pinga"]
	var pinga_slot := pinga.slot
	player.interaction.force_interact(pinga)
	player.interaction.force_interact(beer)
	check(beer.slot == pinga_slot and pinga.slot == empty and pinga_slot.occupant == beer and empty.occupant == pinga,
		"troca duas garrafas de lugar")
	await shot("11_closed")

	# ---------------------------------------------------------------- minijogos do bar fechado
	var spots := {}
	for n: Node in bar.find_children("Minijogo_*", "MinigameSpot", true, false):
		spots[(n as MinigameSpot).kind] = n
	check(spots.has(&"sinuca") and spots.has(&"dardos") and spots.has(&"limoes"), "boteco fechado tem sinuca, dardos e corta-limão")
	# pular o balcão: vai ao salão e volta
	var hop := bar.get_node_or_null("PularBalcao") as CounterHop
	check(hop != null and hop.get_prompt(player) != "", "bar fechado: dá pra pular o balcão")
	if hop:
		var back_at := player.global_position
		player.global_position = Vector3(3.3, back_at.y, -0.9)
		player.interaction.force_interact(hop)
		await wait(0.9)
		var went := player.global_position.z > 0.5
		player.look_at(Vector3(-5.9, 1.4, 0.45))
		player.global_position = Vector3(-4.5, back_at.y, 1.2)
		await wait(0.3)
		await shot("11b_salao_fechado")
		player.global_position = Vector3(3.3, back_at.y, 0.9)
		player.interaction.force_interact(hop)
		await wait(0.9)
		check(went and player.global_position.z < -0.5, "pula o balcão para o salão e volta")
		player.global_position = back_at
		player.rotation = Vector3.ZERO
	var sc := func(x: float, y: float) -> int: return DartsGame.score_at(Vector2(x, y))[0]
	check(sc.call(0.0, 0.0) == 50 and sc.call(0.0, 0.012) == 25 and sc.call(0.0, 0.103) == 60 and sc.call(0.0, 0.166) == 40
		and sc.call(0.13, 0.0) == 6 and sc.call(0.0, -0.05) == 3 and sc.call(0.3, 0.0) == 0,
		"dardos: mosca 50, centro 25, triplo e duplo do 20, o 6 à direita, o 3 embaixo, fora 0")
	# sinuca
	player.interaction.force_interact(spots[&"sinuca"])
	await wait(0.3)
	var pool := main.minigame as PoolGame
	check(pool != null and GameManager.state == GameManager.State.MINIGAME and get_tree().paused,
		"sinuca abre por cima do bar fechado (jogo pausado por baixo)")
	if pool:
		await shot("16_sinuca")
		var rack: Array[Vector2] = []
		for b: Dictionary in pool.balls:
			rack.append(b.p)
		pool.shoot(Vector2.RIGHT, 1.0)
		await _wait_for(func() -> bool: return not pool.moving(), 15.0)
		var moved := 0
		for i in pool.balls.size():
			if not pool.balls[i].cue and (pool.balls[i].in or (pool.balls[i].p as Vector2).distance_to(rack[i]) > 0.05):
				moved += 1
		check(moved >= 3 and not pool.moving(), "sinuca: a tacada abre o triângulo e as bolas param (%d mexeram)" % moved)
		await shot("16b_sinuca_aberta")
		var bounds_ok := true
		for b: Dictionary in pool.balls:
			if not b.in and (absf(b.p.x) > 0.93 or absf(b.p.y) > 0.5):
				bounds_ok = false
		check(bounds_ok, "sinuca: nenhuma bola sai da mesa")
		# encaçapa tudo menos uma, que vai direto para a caçapa do canto
		var last: Dictionary = {}
		for b: Dictionary in pool.balls:
			if not b.cue:
				if last.is_empty():
					last = b
				else:
					b.in = true
					(b.node as Node3D).visible = false
		var cb := pool.cue_ball()
		# na diagonal da caçapa do canto (0.92, 0.47)
		cb.p = Vector2(0.52, 0.07)
		last.p = Vector2(0.75, 0.3)
		pool.shoot(Vector2(0.92, 0.47) - cb.p, 0.6)
		await _wait_for(func() -> bool: return not pool.running, 10.0)
		check(not pool.running and BarProgress.records.has(&"sinuca"), "sinuca: mesa limpa termina a partida e guarda o recorde (%s tacadas)"
			% str(BarProgress.records.get(&"sinuca")))
		await shot("16c_sinuca_fim")
		pool.close()
		await wait(0.2)
	check(GameManager.is_closed() and main.minigame == null, "Esc/SAIR do minijogo volta pro bar fechado")
	# dardos
	player.interaction.force_interact(spots[&"dardos"])
	await wait(0.3)
	var darts := main.minigame as DartsGame
	check(darts != null, "dardos abre pelo alvo na parede")
	if darts:
		darts.throw_at(Vector2.ZERO)
		await _wait_for(func() -> bool: return darts.thrown == 1 and not darts._flying, 3.0)
		check(darts.score == 50, "dardos: dardo no centro vale 50 (fez %d)" % darts.score)
		for k in 2:
			darts.throw_at(Vector2(0.0, 0.103) if k == 0 else Vector2(0.07, -0.02))
			await _wait_for(func() -> bool: return darts.thrown == k + 2 and (k == 1 or not darts._flying), 3.0)
			if k == 0:
				await wait(0.1)
				await shot("17_dardos")
		await _wait_for(func() -> bool: return not darts._flying, 3.0)
		while darts.running:
			darts.throw_at(Vector2(randf_range(-0.1, 0.1), randf_range(-0.1, 0.1)))
			await _wait_for(func() -> bool: return not darts._flying, 3.0)
			await wait(0.05)
		check(darts.thrown == DartsGame.ROUNDS * DartsGame.PER_ROUND and BarProgress.records.has(&"dardos"),
			"dardos: 9 dardos fecham a partida e guardam o recorde (%d)" % darts.score)
		await shot("17b_dardos_fim")
		darts.close()
		await wait(0.2)
	# corta-limão
	player.interaction.force_interact(spots[&"limoes"])
	await wait(0.3)
	var limes := main.minigame as LimeGame
	check(limes != null, "corta-limão abre pela tábua de limões")
	if limes:
		limes._next_spawn = 100.0
		var lime := limes.spawn(false, 0.0)
		await wait(0.5)
		var c := limes.to_screen((lime.node as Node3D).position)
		check(limes.slash(c - Vector2(90, 30), c + Vector2(90, 30)) == 1 and limes.score == 1, "corta-limão: o golpe corta o limão")
		var chili := limes.spawn(true, 0.6)
		await wait(0.5)
		c = limes.to_screen((chili.node as Node3D).position)
		limes.slash(c - Vector2(0, 90), c + Vector2(0, 90))
		check(limes.lives == LimeGame.LIVES - 1, "corta-limão: cortar a pimenta custa uma vida")
		for i in 4:
			limes.spawn(i == 3, -1.5 + i)
		await wait(0.55)
		await shot("18_corta_limao")
		var three := 0
		var y0 := limes.size.y * 0.5
		for t: Dictionary in limes.things.duplicate():
			if not t.chili:
				var p := limes.to_screen((t.node as Node3D).position)
				three += limes.slash(Vector2(p.x - 60, p.y), Vector2(p.x + 60, p.y))
		limes._stroke_hits = three
		limes._end_stroke()
		check(three == 3 and limes.score == 1 + 3 + 3, "corta-limão: três num golpe dão combo (placar %d)" % limes.score)
		await wait(0.2)
		await shot("18b_corta_limao_combo")
		limes.lives = 1
		limes.spawn(false, -0.5)
		await _wait_for(func() -> bool: return not limes.running, 6.0)
		check(not limes.running and BarProgress.records.get(&"limoes", 0) == limes.score,
			"corta-limão: limão que cai inteiro tira vida e acaba a partida (recorde %d)" % limes.score)
		limes.close()
		await wait(0.2)
	# pôquer (a mesa fica no rooftop; a tela abre igual em qualquer ponto)
	var ph := func(cards: Array) -> int:
		var typed: Array[int] = []
		typed.assign(cards)
		return PokerGame.evaluate(typed)[0]
	# carta = valor * 4 + naipe (valor 0 = 2 ... 12 = A)
	check(ph.call([48, 44, 40, 36, 32]) == 250 and ph.call([0, 5, 8, 12, 48]) == 4 and ph.call([1, 5, 9, 13, 49]) == 50,
		"pôquer: royal flush, sequência com ás embaixo e straight flush")
	check(ph.call([36, 37, 0, 9, 22]) == 1 and ph.call([28, 29, 0, 9, 22]) == 0 and ph.call([0, 1, 4, 5, 6]) == 9
		and ph.call([0, 1, 2, 3, 6]) == 25 and ph.call([0, 1, 5, 6, 40]) == 2,
		"pôquer: par de valetes paga e par de nove não; full house, quadra e dois pares")
	main.open_minigame(&"poquer")
	await wait(0.3)
	var poker := main.minigame as PokerGame
	check(poker != null and poker.chips == PokerGame.START_CHIPS - PokerGame.BET, "pôquer abre e cobra a primeira mão")
	if poker:
		poker.next_delay = 0.1
		await _wait_for(func() -> bool: return poker.phase == &"hold", 3.0)
		poker.toggle_hold(0)
		poker.toggle_hold(2)
		check(poker.held == [true, false, true, false, false], "pôquer: clicar segura a carta")
		await wait(0.2)
		await shot("19_poquer")
		var kept := [poker.hand[0], poker.hand[2]]
		poker.draw_cards()
		await _wait_for(func() -> bool: return poker.phase == &"result", 3.0)
		check(poker.hand[0] == kept[0] and poker.hand[2] == kept[1] and poker.hands_played == 1,
			"pôquer: a troca mantém as cartas seguras")
		await shot("19b_poquer_troca")
		while poker.running:
			await _wait_for(func() -> bool: return poker.phase == &"hold" or not poker.running, 3.0)
			poker.draw_cards()
			await wait(0.05)
		check(poker.hands_played <= PokerGame.HANDS and BarProgress.records.has(&"poquer"),
			"pôquer: a partida acaba e guarda o recorde (%d fichas em %d mãos)" % [poker.chips, poker.hands_played])
		poker.close()
		await wait(0.2)
	check(GameManager.is_closed(), "depois dos minijogos o bar continua fechado")

	# ---------------------------------------------------------------- reformas e mudança de ponto
	BarProgress.bank = 100000
	var tip0 := BarProgress.ambience_tip()
	check(BarProgress.buy(&"pintura") and BarProgress.ambience_tip() == tip0 + 1, "reforma comprada rende gorjeta extra")
	check(not BarProgress.can_move(), "não muda de ponto antes do tempo (dia %d)" % BarProgress.day)
	BarProgress.day = 5
	for id: StringName in [&"piso", &"luz", &"tv"]:
		BarProgress.buy(id)
	check(BarProgress.reform_count() >= 3 and BarProgress.can_move(), "dia 5 + 3 reformas + dinheiro libera o próximo ponto")
	var bank_before := BarProgress.bank
	check(BarProgress.move_to_next() and BarProgress.location == &"praia", "muda para a Praia")
	check(BarProgress.bank == bank_before - int(BarLocations.get_location(&"praia").cost), "mudança desconta o preço do ponto")
	check(BarProgress.reform_count() == 0 and BarProgress.layout.is_empty(), "bar novo começa sem reformas nem arrumação")
	var beer_price := BarProgress.price_of(BeverageDatabase.get_beverage(&"cerveja"))
	check(beer_price > BeverageDatabase.get_beverage(&"cerveja").price, "ponto novo cobra mais caro (cerveja R$ %d)" % beer_price)

	# save: grava e lê de volta (arquivo de teste, o save do jogador fica intacto)
	var bp_script: GDScript = load("res://scripts/systems/bar_progress.gd")
	var w: Node = bp_script.new()
	w.save_path = "user://autotest_progress.json"
	w.day = 7
	w.location = &"rooftop"
	w.bank = 1234
	w.register_cash = 56
	w.levels = {&"pintura": 1, &"luz": 2}
	w.layout = {&"cerveja": &"shelf_3"}
	w._commit()
	var r: Node = bp_script.new()
	r.save_path = w.save_path
	r._load()
	check(r.day == 7 and r.location == &"rooftop" and r.bank == 1234 and r.register_cash == 56
		and r.level(&"luz") == 2 and r.level(&"pintura") == 1 and r.slot_of(&"cerveja") == &"shelf_3",
		"save grava e carrega ponto, dinheiro, reformas e arrumação")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(w.save_path))
	w.free()
	r.free()

	# a jukebox troca o rádio do boteco pelo phonk; sem ela a faixa padrão vale em qualquer tela
	main.bar.has_jukebox = false
	main._update_music()
	check(AudioManager.music_name() == "music", "sem jukebox toca o rádio do boteco")
	main.bar.has_jukebox = true
	main._update_music()
	check(AudioManager.music_name() == "music_jukebox", "com jukebox toca o phonk")
	main.bar.has_jukebox = false
	main._update_music()
	check(AudioManager.music_name() == "music", "tirar a jukebox devolve o rádio")

	# desafio próprio de cada ponto (BarChallenge)
	var ch: BarChallenge = main.challenge
	check(ch.id == &"jogo", "boteco tem o desafio do dia de jogo")
	for loc_id: StringName in BarLocations.ORDER:
		check(BarLocations.get_location(loc_id).has("challenge"), "%s tem desafio próprio" % loc_id)
	check(BarChallenge.warm_deadline() < 0.0, "fora da praia o drinque não esquenta")
	ch.id = &"calor"
	var warm_at := BarChallenge.warm_deadline()
	check(warm_at > 0.0 and not BarChallenge.is_warm(warm_at), "praia: drinque sai gelado")
	ch.clock += BarChallenge.WARM_TIME + 1.0
	check(BarChallenge.is_warm(warm_at), "praia: drinque esquenta depois de %d s" % int(BarChallenge.WARM_TIME))
	ch.party = 1.0
	check(BarChallenge.party_tint().a > 0.9, "rooftop: luz de balada pinta as fichas no drop")
	ch.party = 0.0
	check(BarChallenge.party_tint().a == 0.0, "rooftop: fora do drop a cor volta ao normal")
	ch.id = &"jogo"
	check(Settings.quality >= 0 and get_viewport().msaa_3d != Viewport.MSAA_DISABLED, "antisserrilhado ligado por padrão")

	# idioma: inglês troca nomes, frases e dinheiro; português volta ao normal
	Loc.apply("en")
	var en_beer := BeverageDatabase.get_beverage(&"cerveja")
	check(en_beer.local_name() == "Beer" and Loc.t("ABRIR O BAR") == "OPEN THE BAR", "inglês: nomes e menus traduzidos")
	check(GameManager.format_money(12) == "R$ 12.00", "inglês: dinheiro com ponto")
	var en_rng := RandomNumberGenerator.new()
	en_rng.seed = 7
	var en_order := DrunkennessSystem.compose_order(CustomerDatabase.all()[0], en_beer, 0, &"", en_rng)
	check(String(en_order.text).contains("a beer"), "inglês: pedido sóbrio em inglês (\"%s\")" % en_order.text)
	Controls.using_pad = true
	check(Controls.key_label(&"interact") == "A", "controle: aviso mostra o botão A")
	Controls.using_pad = false
	check(Controls.key_label(&"interact") == "E", "teclado: aviso mostra a tecla E")
	Loc.apply("pt_BR")
	check(en_beer.local_name() == "Cerveja" and GameManager.format_money(12) == "R$ 12,00", "português de volta")

	# caminho dos fregueses: da porta até cada banqueta sem atravessar mesa nem parede
	var space: PhysicsDirectSpaceState3D = (main.bar as Bar).get_world_3d().direct_space_state
	var probe := PhysicsPointQueryParameters3D.new()
	probe.collision_mask = Bar.WORLD_LAYER | Bar.PLAYER_BLOCK_LAYER
	probe.collide_with_areas = false
	var clear_paths := 0
	var bent_paths := 0
	for nav_seat: Seat in main.bar.seats:
		var route: Array = [main.bar.door_inside] + main.bar.nav_path(main.bar.door_inside, nav_seat.approach)
		bent_paths += 1 if route.size() > 2 else 0
		var blocked := false
		for i in route.size() - 1:
			var a: Vector3 = route[i]
			var b2: Vector3 = route[i + 1]
			var n := ceili(a.distance_to(b2) / 0.1)
			for k in n + 1:
				probe.position = a.lerp(b2, float(k) / maxf(n, 1)) + Vector3(0, 0.5, 0)
				if not space.intersect_point(probe, 1).is_empty():
					blocked = true
		clear_paths += 0 if blocked else 1
	check(clear_paths == main.bar.seats.size(), "navegação: porta → banqueta sem atravessar mesa (%d/%d livres, %d com curva)" % [
		clear_paths, main.bar.seats.size(), bent_paths])

	# entrada em fila: todos os lugares de uma vez, ninguém pode ficar empacado no caminho
	main.spawner.stop()
	main.spawner.clear_all()
	await _wait_for(func() -> bool: return main.spawner.free_seats().size() == main.spawner.seats.size(), 30.0)
	GameManager.set_state(GameManager.State.PLAYING)
	var walkers: Array[CustomerController] = []
	for i in main.spawner.seats.size():
		var nw: CustomerController = main.spawner.spawn()
		if nw:
			walkers.append(nw)
		await wait(0.5)
	var last_pos := {}
	var stall := {}
	var worst := 0.0
	var worst_at := Vector3.ZERO
	var t_walk := 0.0
	var min_gap := 99.0
	while t_walk < 25.0:
		await wait(0.25)
		t_walk += 0.25
		var all_sat := true
		for wk in walkers:
			if not is_instance_valid(wk) or wk.state != CustomerController.State.ENTERING:
				continue
			all_sat = false
			var pos: Vector3 = wk.global_position
			if last_pos.has(wk) and pos.distance_to(last_pos[wk]) < 0.08:
				stall[wk] = stall.get(wk, 0.0) + 0.25
				if stall[wk] > worst:
					worst = stall[wk]
					worst_at = pos
			else:
				stall[wk] = 0.0
			last_pos[wk] = pos
			for o2 in walkers:
				if is_instance_valid(o2) and o2 != wk and o2.state == CustomerController.State.ENTERING:
					min_gap = minf(min_gap, Vector2(pos.x - o2.global_position.x, pos.z - o2.global_position.z).length())
		if all_sat:
			break
	print("     entrada: %.1f s, maior parada %.2f s em %s, menor distância entre dois %.2f m" % [t_walk, worst, worst_at, min_gap])
	check(min_gap > 0.4, "entrada: um freguês não atravessa o outro (menor distância %.2f m)" % min_gap)
	check(worst < 0.75 and t_walk < 20.0, "entrada fluida: ninguém para mais de 0,75 s (%.2f s em %s), todos sentam em %.1f s" % [worst, worst_at, t_walk])

	# monta cada ponto, sem e com todas as reformas, e confere que o bar fica jogável
	main.bar.visible = false
	# só um WorldEnvironment vale por vez: tira o do bar principal enquanto testa os outros
	var main_env: WorldEnvironment = main.bar.find_children("*", "WorldEnvironment", true, false)[0]
	var env_parent := main_env.get_parent()
	env_parent.remove_child(main_env)
	for loc_id: StringName in BarLocations.ORDER:
		for full in [false, true]:
			BarProgress.location = loc_id
			BarProgress.levels = {}
			if full:
				for u: Dictionary in BarProgress.UPGRADES:
					BarProgress.levels[u.id] = BarProgress.max_level(u.id)
			BarProgress.layout = {}
			var b := Bar.load_location(loc_id)
			main.world.add_child(b)
			b.setup()
			var ok := b.dispensers.size() == BeverageDatabase.drinks().size() and b.seats.size() == BarProgress.seat_count() \
				and b.cash_register != null and b.prep_stations.size() == 3
			check(ok, "%s %s: monta com %d banquetas e todas as garrafas" % [loc_id, "reformado" if full else "original", b.seats.size()])
			check(b.has_jukebox == full, "%s %s: jukebox %s" % [loc_id, "reformado" if full else "original",
				"instalada" if full else "ainda não"])
			if loc_id == &"rooftop":
				check(b.find_child("Minijogo_poquer", true, false) != null, "rooftop: tem a mesa de pôquer")
			if shots:
				player.global_position = Vector3(0, 0.05, -1.0)
				_aim_at(player, Vector3(0, 1.4, 4.5))
				await wait(0.4)
				await shot("12_%s_%s" % [loc_id, "full" if full else "base"])
			if full:
				# a garrafa de absinto cabe no balcão deste ponto, ao alcance do barman
				var absinto := ShiftPerks.make_bottle(b)
				player.global_position = b.player_spawn
				var on_counter := false
				for ps: PrepStation in b.prep_stations:
					on_counter = on_counter or absf(ps.position.y - absinto.position.y) < 0.05
				var reach := Vector2(absinto.position.x - player.global_position.x, absinto.position.z - player.global_position.z).length()
				check(on_counter and reach < 2.0, "%s: garrafa de absinto no balcão, ao alcance (%.1f m)" % [loc_id, reach])
				if shots:
					_aim_at(player, absinto.global_position + Vector3(0, 0.2, 0))
					await wait(0.8)
					await shot("13_absinto_%s" % loc_id)
			b.queue_free()
			await get_tree().process_frame
	main.bar.visible = true
	env_parent.add_child(main_env)
	if shots:
		# a rua do boteco (casas, carros, calçada) vista da porta
		for view: Array in [["a", Vector3(3.0, 0.05, 8.2), Vector3(-9.0, 2.5, 18.0)], ["b", Vector3(3.0, 0.05, 8.2), Vector3(14.0, 2.0, 18.0)],
				["c", Vector3(-2.0, 0.05, 12.0), Vector3(6.0, 0.6, 10.0)]]:
			player.global_position = view[1]
			_aim_at(player, view[2])
			await wait(0.4)
			await shot("14_rua_%s" % view[0])

	# primeiro turno guiado: relógio parado, um freguês só pedindo cerveja, e PULAR solta o turno
	main.spawner.stop()
	main.spawner.clear_all()
	GameManager.set_state(GameManager.State.PLAYING)
	await _wait_for(func() -> bool: return main.spawner.free_seats().size() == main.spawner.seats.size(), 30.0)
	BarProgress.tutorial_done = false
	main._start_tutorial()
	var tut: Tutorial = main.tutorial
	check(main.shift.hold and orders.frozen and not main.spawner.enabled and not main.challenge.enabled,
		"tutorial: relógio, paciência, porta e desafio parados")
	player.global_position = tut._start_pos + Vector3(1.5, 0, 0)
	player.rotation.y += 1.2
	await _wait_for(func() -> bool: return tut.customer != null and orders.has_order(tut.customer), 40.0)
	check(tut.customer != null and orders.has_order(tut.customer) and orders.get_order(tut.customer).beverage_id == &"cerveja",
		"tutorial: o primeiro freguês pede cerveja")
	check(tut.step == Tutorial.Step.GLASS and tut._arrow.visible, "tutorial: seta aponta a pilha de copos")
	if shots:
		_aim_at(player, bar.glass_stacks[0].global_position + Vector3(0, 0.3, 0))
		await wait(0.4)
		await shot("15_tutorial")
	tut.skip()
	check(not main.shift.hold and not orders.frozen and main.spawner.enabled and BarProgress.tutorial_done and main.tutorial == null,
		"tutorial: pular libera o turno normal")

	print("=== RESULTADO: %d ok, %d falhas ===" % [passes, failures.size()])
	for f in failures:
		print("   FALHA: ", f)
	print("AUTOTEST " + ("PASS" if failures.is_empty() else "FAIL"))
	Engine.time_scale = 1.0
	get_tree().quit(0 if failures.is_empty() else 1)


## Foto de fora do balcão (lado dos fregueses), para conferir poses e contatos.
func _side_shot(file: String, target: Vector3, offset := Vector3(1.3, 0.35, 1.5)) -> void:
	if not shots:
		return
	var cam := Camera3D.new()
	cam.fov = 55.0
	main.world.add_child(cam)
	cam.global_position = target + offset
	cam.look_at(target)
	var before := get_viewport().get_camera_3d()
	cam.make_current()
	await wait(0.15)
	await shot(file)
	if before:
		before.make_current()
	cam.queue_free()


func _send_interact(down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = &"interact"
	ev.pressed = down
	Input.parse_input_event(ev)


func _press_interact() -> void:
	# Se a janela perde o foco, o Godot solta todas as teclas e o aperto se perde antes
	# de o jogo ler; nesse caso o teste aperta de novo.
	for attempt in 3:
		_send_interact(true)
		await get_tree().physics_frame
		if Input.is_action_pressed("interact"):
			break
		print("  dbg: E solto pelo SO antes de o jogo ler, apertando de novo")
	await get_tree().physics_frame
	var up := InputEventAction.new()
	up.action = &"interact"
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().physics_frame


func _wait_for(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().process_frame
		t += get_process_delta_time() / maxf(Engine.time_scale, 0.01)


func _aim_at(player: PlayerController, target: Vector3) -> void:
	var cam := player.camera
	var from := player.global_position + Vector3(0, player.eye_height, 0)
	var d := target - from
	player.rotation.y = atan2(-d.x, -d.z)
	var flat := Vector2(d.x, d.z).length()
	player.set("_pitch", atan2(d.y, flat))
	cam.rotation.x = atan2(d.y, flat)


func _clue_str(c: Dictionary) -> String:
	var parts := []
	for k in ["color", "letter", "symbol"]:
		if c[k]:
			parts.append({"color": "cor", "letter": "letra", "symbol": "símbolo"}[k])
	return "+".join(parts)
