extends Node
## Cena principal: põe o bar do ponto atual no mundo, conecta os sistemas e controla o fluxo
## abertura/menu → turno → pausa → resultados → bar fechado (caixa, caderninho, arrumação).
## O cenário de cada ponto é uma cena (scenes/bars/boteco.tscn, praia.tscn, rooftop.tscn).
## A main.tscn já traz o boteco em World/Bar para você ver o jogo montado no editor; se o
## save está em outro ponto, ele é trocado pela cena certa ao rodar.
## Comprar reforma ou mudar de ponto vale no próximo carregamento da cena.

var world: Node3D
var bar: Bar
var player: PlayerController
var order_system: OrderSystem
var shift: ShiftManager
var spawner: CustomerSpawner
var hud: HUDController
var challenge: BarChallenge
var perks: ShiftPerks
## Primeiro turno guiado (só existe enquanto roda).
var tutorial: Tutorial
## Câmera que passeia pelo bar atrás do menu principal.
var menu_cam: Camera3D
## Minijogo aberto (sinuca, dardos, corta-limão), só com o bar fechado.
var minigame: MinigameScreen
var _menu_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	var args := OS.get_cmdline_user_args()
	if args.has("--autotest") or args.has("--bench"):
		GameManager.set_meta("autotest", true)
	if args.has("--gallery"):
		# vitrine de modelos (garrafas, símbolos e fregueses) para conferir o visual
		GameManager.set_meta("autotest", true)
		if has_node("World"):
			get_node("World").free()
		add_child(load("res://scripts/tests/gallery.gd").new())
		return
	world = get_node_or_null("World") as Node3D
	if world == null:
		world = Node3D.new()
		world.name = "World"
		add_child(world)
	world.process_mode = Node.PROCESS_MODE_PAUSABLE

	# o bar que veio na cena serve se for o do ponto atual; senão entra a cena do ponto
	bar = world.get_node_or_null("Bar") as Bar
	if bar == null or bar.scene_file_path != Bar.SCENE_DIR + String(BarProgress.location) + ".tscn":
		if bar:
			world.remove_child(bar)
			bar.free()
		bar = Bar.load_current()
		bar.name = "Bar"
		world.add_child(bar)
	bar.setup()

	order_system = OrderSystem.new()
	order_system.name = "OrderSystem"
	world.add_child(order_system)

	shift = ShiftManager.new()
	shift.name = "ShiftManager"
	world.add_child(shift)

	spawner = CustomerSpawner.new()
	spawner.name = "CustomerSpawner"
	spawner.seats = bar.seats
	spawner.door_inside = bar.door_inside
	spawner.door_outside = bar.door_outside
	spawner.order_system = order_system
	spawner.shift = shift
	spawner.bar = bar
	world.add_child(spawner)

	challenge = BarChallenge.new()
	challenge.name = "BarChallenge"
	challenge.bar = bar
	world.add_child(challenge)

	player = PlayerController.new()
	player.name = "Player"
	player.collision_mask = Bar.WORLD_LAYER | Bar.PLAYER_BLOCK_LAYER
	world.add_child(player)
	player.global_position = bar.player_spawn
	player.rotation.y = PI # começa de frente para o balcão/clientes

	perks = ShiftPerks.new()
	perks.name = "ShiftPerks"
	perks.shift = shift
	perks.order_system = order_system
	perks.bar = bar
	perks.player = player
	world.add_child(perks)

	menu_cam = Camera3D.new()
	menu_cam.name = "MenuCamera"
	menu_cam.fov = 70.0
	world.add_child(menu_cam)

	hud = HUDController.new()
	hud.name = "HUD"
	add_child(hud)
	hud.connect_player(player)
	hud.connect_shift(shift)
	hud.start_requested.connect(_start_shift)
	hud.restart_requested.connect(_restart)
	hud.resume_requested.connect(GameManager.resume)
	hud.close_requested.connect(_close_bar)
	hud.arrange_requested.connect(_close_bar)
	hud.reset_requested.connect(func() -> void:
		BarProgress.reset()
		_restart_to_menu())
	hud.menu_requested.connect(func() -> void:
		GameManager.set_state(GameManager.State.MENU)
		_restart_to_menu())
	hud.move_requested.connect(_move_bar)
	bar.cash_register.shop_requested.connect(func() -> void: GameManager.set_state(GameManager.State.SHOP))
	GameManager.minigame_requested.connect(open_minigame)

	challenge.announced.connect(hud.show_banner)
	perks.offered.connect(hud.show_perk_offer)
	perks.picked.connect(hud.on_perk_picked)
	perks.absinto_started.connect(hud.start_absinto)
	perks.absinto_ended.connect(hud.end_absinto)
	hud.perk_chosen.connect(perks.pick)
	spawner.customer_spawned.connect(hud.add_customer_bubble)
	shift.shift_ended.connect(_on_shift_ended)
	shift.tick.connect(func(_s: float, _c: String) -> void: bar.set_clock(lerpf(18.0, 26.0, shift.progress())))

	AudioManager.start_loop("ambience")
	GameManager.state_changed.connect(func(_s: GameManager.State) -> void: _update_music())

	if args.has("--autotest"):
		var t: Node = load("res://scripts/tests/auto_test.gd").new()
		t.name = "AutoTest"
		add_child(t)
	elif args.has("--bench"):
		add_child(load("res://scripts/tests/bench.gd").new())
	elif GameManager.get_meta("skip_menu", false):
		GameManager.set_meta("skip_menu", false)
		_start_shift()
	elif GameManager.get_meta("enter_closed", false):
		GameManager.set_meta("enter_closed", false)
		_close_bar()
		var loc := BarProgress.loc()
		hud.show_banner(tr("BAR NOVO!"), "%s · %s" % [tr(loc.name), tr(loc.place)])
		AudioManager.play("correct")
	else:
		GameManager.set_state(GameManager.State.MENU)
	_update_music()


## A jukebox é a fonte do phonk: instalada (nível 2 da decoração), ela toma conta do som
## do bar. Sem ela toca o "rádio" do boteco, que é a faixa padrão em qualquer tela.
func _update_music() -> void:
	var jukebox := bar != null and bar.has_jukebox
	AudioManager.play_music("music_jukebox" if jukebox else "music")


func _start_shift() -> void:
	GameManager.reset_stats()
	GameManager.set_state(GameManager.State.PLAYING)
	perks.start()
	shift.start()
	if not BarProgress.tutorial_done and not GameManager.has_meta("autotest"):
		_start_tutorial()
		return
	spawner.start()
	var ch: Dictionary = BarProgress.loc().get("challenge", {})
	if not ch.is_empty() and not GameManager.has_meta("autotest"):
		hud.show_banner(tr("DESAFIO: ") + tr(String(ch.name)).to_upper(), tr(ch.desc))


func _start_tutorial() -> void:
	tutorial = Tutorial.new()
	tutorial.name = "Tutorial"
	tutorial.bar = bar
	tutorial.player = player
	tutorial.spawner = spawner
	tutorial.shift = shift
	tutorial.order_system = order_system
	tutorial.challenge = challenge
	world.add_child(tutorial)
	hud.tutorial_active = true
	tutorial.finished.connect(func() -> void:
		hud.tutorial_active = false
		var ch: Dictionary = BarProgress.loc().get("challenge", {})
		if not ch.is_empty():
			hud.show_banner(tr("DESAFIO: ") + tr(String(ch.name)).to_upper(), tr(ch.desc))
		tutorial.queue_free()
		tutorial = null)
	hud.skip_tutorial_requested.connect(func() -> void:
		if tutorial:
			tutorial.skip(), CONNECT_ONE_SHOT)
	tutorial.start()


func _restart() -> void:
	GameManager.set_meta("skip_menu", true)
	GameManager.set_state(GameManager.State.MENU)
	get_tree().paused = false
	get_tree().reload_current_scene()


## Recarrega a cena com o bar montado a partir do progresso salvo (melhorias + arrumação).
func _restart_to_menu() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


## Fora do expediente: a freguesia vai embora e o jogador anda livre pelo bar.
func _close_bar() -> void:
	spawner.stop()
	shift.running = false
	spawner.clear_all()
	bar.set_clock(26.0)
	GameManager.set_state(GameManager.State.CLOSED)


## Abre um minijogo por cima do bar fechado (que fica pausado até sair dele).
func open_minigame(kind: StringName) -> void:
	if not GameManager.is_closed() or minigame:
		return
	var games := {&"sinuca": PoolGame, &"dardos": DartsGame, &"limoes": LimeGame, &"poquer": PokerGame}
	if not games.has(kind):
		return
	minigame = games[kind].new()
	GameManager.set_state(GameManager.State.MINIGAME)
	minigame.closed.connect(func() -> void:
		minigame = null
		GameManager.set_state(GameManager.State.CLOSED))
	hud.add_child(minigame)


## Paga o ponto novo e recarrega a cena já com o bar novo, fechado para arrumar.
func _move_bar() -> void:
	if not BarProgress.move_to_next():
		return
	GameManager.set_meta("enter_closed", true)
	get_tree().paused = false
	get_tree().reload_current_scene()


func _process(delta: float) -> void:
	if menu_cam == null:
		return
	var in_menu := GameManager.state == GameManager.State.MENU
	# no menu ninguém está atrás do balcão: as mãos (presas na câmera do jogador) somem
	player.hands.visible = not in_menu
	if in_menu:
		if not menu_cam.current:
			menu_cam.make_current()
		_menu_t += delta
		_menu_tour()
	elif menu_cam.current:
		player.camera.make_current()


## Câmera do menu: planos lentos pelo bar (travelling de cinema), com um corte suave
## de um plano para o outro. Cada plano = [posição inicial, final, alvo inicial, final].
const MENU_SHOTS := [
	[Vector3(-3.2, 1.7, 5.0), Vector3(2.6, 1.8, 4.6), Vector3(-1.0, 1.2, -0.8), Vector3(1.0, 1.3, -1.2)],
	[Vector3(4.6, 2.3, 4.8), Vector3(3.2, 1.6, 2.2), Vector3(-2.0, 1.0, 0.0), Vector3(-2.5, 1.4, -2.0)],
	[Vector3(-1.8, 1.25, 1.2), Vector3(1.8, 1.3, 1.1), Vector3(-1.2, 1.25, -1.4), Vector3(1.4, 1.35, -1.6)],
	[Vector3(1.5, 1.6, 3.0), Vector3(1.2, 1.7, 5.4), Vector3(3.0, 1.6, 9.0), Vector3(1.0, 1.8, 10.0)],
]
const MENU_SHOT_TIME := 9.0


func _menu_tour() -> void:
	var i := int(_menu_t / MENU_SHOT_TIME) % MENU_SHOTS.size()
	var f := fmod(_menu_t, MENU_SHOT_TIME) / MENU_SHOT_TIME
	var s: Array = MENU_SHOTS[i]
	var e := smoothstep(0.0, 1.0, f)
	menu_cam.position = (s[0] as Vector3).lerp(s[1], e) + Vector3(0, sin(_menu_t * 0.6) * 0.03, 0)
	menu_cam.look_at((s[2] as Vector3).lerp(s[3], e))
	# fade preto curtinho na troca de plano
	var fade := 1.0 - minf(smoothstep(0.0, 0.06, f), 1.0 - smoothstep(0.94, 1.0, f))
	if hud:
		hud.set_menu_fade(fade)


func _on_shift_ended(reason: String) -> void:
	spawner.stop()
	BarProgress.deposit_shift(GameManager.stats.money)
	hud.show_results(reason)
	GameManager.set_state(GameManager.State.RESULTS)
	AudioManager.play("correct", 0.7)


func _notification(what: int) -> void:
	# alt-tab pausa o turno
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and GameManager.can_act() and not GameManager.has_meta("autotest"):
		GameManager.pause()


func _unhandled_input(event: InputEvent) -> void:
	if GameManager.has_meta("autotest"):
		return
	if event.is_action_pressed("pause"):
		match GameManager.state:
			GameManager.State.PLAYING, GameManager.State.CLOSED:
				GameManager.pause()
			GameManager.State.PAUSED:
				GameManager.resume()
			GameManager.State.SHOP:
				GameManager.set_state(GameManager.State.CLOSED)
	elif event is InputEventMouseButton and event.pressed and GameManager.can_act() \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
