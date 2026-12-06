extends Node
## GameManager (autoload): estado global da partida, pontuação e eventos de alto nível.
## Sistemas emitem eventos aqui; o HUD apenas escuta (não faz polling do estado).

## CLOSED = fora do expediente (anda pelo bar sem fregueses); SHOP = caderninho de investimentos;
## PERK = escolhendo uma das três garrafas no meio do expediente (ver ShiftPerks).
## MINIGAME = jogando sinuca, dardos ou corta-limão com o bar fechado (scripts/minigames).
enum State { MENU, PLAYING, PAUSED, RESULTS, CLOSED, SHOP, PERK, MINIGAME }

signal state_changed(state: State)
signal stats_changed(stats: Dictionary)
signal feedback(text: String, kind: StringName, world_pos: Vector3)
signal customer_passed_out(customer_name: String, message: String)
signal reputation_changed(value: int)
## Um ponto de minijogo do bar fechado foi usado (&"sinuca", &"dardos", &"limoes", &"poquer").
signal minigame_requested(kind: StringName)

const MAX_REPUTATION := 5

var state: State = State.MENU
## Para onde a pausa volta (turno ou bar fechado).
var resume_state: State = State.PLAYING
var stats := {}
var reputation := MAX_REPUTATION
## Renderer de compatibilidade (GPUs antigas): menos luzes dinâmicas e sombreamento
## por vértice. A nitidez (antisserrilhado) é à parte: ver apply_quality().
var low_end := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# a qualidade gráfica é aplicada pelo Settings (carrega depois e chama apply_quality)
	reset_stats()


## Aplica a qualidade gráfica escolhida nas opções, na hora.
## Compatibilidade (OpenGL, placas antigas): BAIXA = 3D em 60% da resolução; MÉDIA =
## resolução cheia + MSAA 4x; ALTA = MSAA 4x + supersampling 1,5x.
## Forward+ (Vulkan/D3D12, padrão): BAIXA = FSR a 77% sem oclusão de ambiente; MÉDIA =
## MSAA 4x; ALTA = MSAA 4x + SMAA, oclusão e sombras suaves em qualidade alta.
func apply_quality() -> void:
	var args := OS.get_cmdline_user_args()
	low_end = (RenderingServer.get_current_rendering_method() == "gl_compatibility" or args.has("--low")) 		and not args.has("--high")
	var q: int = Settings.quality
	if args.has("--low"):
		q = 0
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_DISABLED if q == 0 else Viewport.MSAA_4X
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = [0.6, 1.0, 1.5][q]
		return
	# Forward+ (placas de vídeo atuais): em vez de desenhar 1,5x maior, a ALTA usa SMAA por
	# cima do MSAA (pega shaders e textos 3D quase de graça); a BAIXA reduz o 3D com FSR.
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if q == 0 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = 0.77 if q == 0 else 1.0
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if q == 2 else Viewport.SCREEN_SPACE_AA_DISABLED
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH if q == 2 		else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, q < 2, 0.5, 2, 50.0, 300.0)
	var soft := RenderingServer.SHADOW_QUALITY_SOFT_HIGH if q == 2 else RenderingServer.SHADOW_QUALITY_SOFT_LOW
	RenderingServer.directional_soft_shadow_filter_set_quality(soft)
	RenderingServer.positional_soft_shadow_filter_set_quality(soft)
	var env := vp.find_world_3d().environment
	if env:
		# o que o cenário pediu fica guardado; a BAIXA desliga a oclusão de ambiente
		if not env.has_meta("ssao_authored"):
			env.set_meta("ssao_authored", env.ssao_enabled)
		env.ssao_enabled = bool(env.get_meta("ssao_authored")) and q > 0


func reset_stats() -> void:
	stats = {
		"money": 0,
		"correct": 0,
		"wrong": 0,
		"late": 0,
		"served_customers": 0,
		"passed_out": 0,
		"angry_left": 0,
		"best_combo": 0,
		"combo": 0,
		"food_served": 0,
		"sobered": 0,
	}
	reputation = MAX_REPUTATION
	stats_changed.emit(stats)
	reputation_changed.emit(reputation)


func set_state(new_state: State) -> void:
	if state == new_state:
		return
	state = new_state
	get_tree().paused = state in [State.PAUSED, State.RESULTS, State.SHOP, State.PERK, State.MINIGAME]
	match state:
		State.PLAYING, State.CLOSED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state_changed.emit(state)


func is_playing() -> bool:
	return state == State.PLAYING


## O jogador pode andar e interagir: durante o turno ou com o bar fechado.
func can_act() -> bool:
	return state == State.PLAYING or state == State.CLOSED


func is_closed() -> bool:
	return state == State.CLOSED


func pause() -> void:
	if can_act():
		resume_state = state
		set_state(State.PAUSED)


func resume() -> void:
	if state == State.PAUSED:
		set_state(resume_state)


func add_money(amount: int) -> void:
	stats.money += amount
	stats_changed.emit(stats)


func add_reputation(amount: int) -> void:
	reputation = clampi(reputation + amount, 0, MAX_REPUTATION)
	reputation_changed.emit(reputation)


func register_correct(amount: int, pos: Vector3) -> void:
	stats.correct += 1
	stats.combo += 1
	stats.best_combo = maxi(stats.best_combo, stats.combo)
	stats.money += amount
	var combo_txt := "" if stats.combo < 3 else tr("  COMBO x%d") % stats.combo
	feedback.emit(tr("Na mosca! +R$ %d%s") % [amount, combo_txt], &"good", pos)
	stats_changed.emit(stats)


func register_wrong(pos: Vector3, text := "Pedido errado!") -> void:
	stats.wrong += 1
	stats.combo = 0
	feedback.emit(text, &"bad", pos)
	stats_changed.emit(stats)


func register_late(pos: Vector3) -> void:
	stats.late += 1
	stats.combo = 0
	feedback.emit("Atrasou!", &"late", pos)
	stats_changed.emit(stats)


## Salgado, água ou refri: o freguês ficou mais sóbrio (ruim pro objetivo de capotar).
func register_sobered(pos: Vector3, food: bool) -> void:
	stats.sobered += 1
	if food:
		stats.food_served += 1
	feedback.emit("Forrou o estômago! Porre ↓" if food else "Rebateu! Porre ↓", &"late", pos + Vector3(0, 0.35, 0))
	stats_changed.emit(stats)


func register_customer_served() -> void:
	stats.served_customers += 1
	stats_changed.emit(stats)


func register_pass_out(customer_name: String, message: String, bonus: int) -> void:
	stats.passed_out += 1
	stats.money += bonus
	customer_passed_out.emit(customer_name, message)
	stats_changed.emit(stats)


func register_angry_leave(pos: Vector3) -> void:
	stats.angry_left += 1
	reputation = maxi(reputation - 1, 0)
	feedback.emit("Freguês foi embora bravo!", &"bad", pos)
	reputation_changed.emit(reputation)
	stats_changed.emit(stats)


func format_money(value: int) -> String:
	return Loc.money(value)
