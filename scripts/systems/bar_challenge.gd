class_name BarChallenge
extends Node
## O desafio próprio de cada ponto (BarLocations "challenge"), que roda durante o turno:
##  - jogo (boteco): sai gol na TV de tempos em tempos e todo mundo no balcão pede junto.
##  - calor (praia): drinque pronto esquenta em WARM_TIME s; quente, o freguês devolve.
##  - balada (rooftop): no drop do DJ a luz colorida pinta a ficha dos pedidos, e a cor
##    deixa de ser uma pista confiável.
## O relógio só anda com o turno rolando (pausa e menu não esquentam a bebida).

signal announced(title: String, message: String)

const WARM_TIME := 20.0
const GOAL_EVERY := Vector2(38.0, 58.0)
const DROP_EVERY := Vector2(26.0, 40.0)
const DROP_TIME := 12.0
## Cores da luz de balada (a ficha do pedido vai sendo pintada por elas).
const PARTY_COLORS := [Color(1.0, 0.2, 0.75), Color(0.2, 0.85, 1.0), Color(0.55, 1.0, 0.25), Color(1.0, 0.6, 0.1),
	Color(0.6, 0.3, 1.0)]

static var current: BarChallenge

var id: StringName = &""
## Liga/desliga os eventos automáticos (o autoteste dispara na mão).
var enabled := true
var clock := 0.0
var bar: BarBuilder
## Intensidade da luz de balada (0 = luz normal, 1 = drop no talo).
var party := 0.0
var _next_event := 0.0
var _drop_left := 0.0


func _ready() -> void:
	current = self
	id = StringName(BarProgress.loc().get("challenge", {}).get("id", ""))
	enabled = not GameManager.has_meta("autotest")
	_schedule(true)


func _exit_tree() -> void:
	if current == self:
		current = null


func _schedule(first := false) -> void:
	var r: Vector2 = GOAL_EVERY if id == &"jogo" else DROP_EVERY
	_next_event = clock + randf_range(r.x, r.y) * (0.6 if first else 1.0)


func _process(delta: float) -> void:
	if GameManager.state != GameManager.State.PLAYING:
		_set_party(move_toward(party, 0.0, delta * 2.0))
		return
	clock += delta
	if _drop_left > 0.0:
		_drop_left -= delta
	_set_party(move_toward(party, 1.0 if _drop_left > 0.0 else 0.0, delta * 3.0))
	if enabled and clock >= _next_event:
		match id:
			&"jogo":
				goal()
			&"balada":
				drop()
		_schedule()


# ------------------------------------------------------------------ boteco: dia de jogo

## GOOOL: quem está no balcão só pensando pede na hora (rodada geral).
func goal() -> int:
	var rushed := 0
	for c: CustomerController in get_tree().get_nodes_in_group("customers"):
		if c.rush_order():
			rushed += 1
		if c.is_seated_active():
			AudioManager.speak(c.head_position(), c.profile.voice_pitch, 3, 0)
	AudioManager.play("correct", 1.25)
	if bar:
		bar.flash_tv()
	announced.emit("GOOOOL!", "Rodada geral: todo mundo quer pedir!" if rushed > 0 else "O bar inteiro comemora!")
	return rushed


# ------------------------------------------------------------------ praia: calor

## Momento (no relógio do desafio) em que um drinque servido agora fica quente; -1 = nunca.
static func warm_deadline() -> float:
	if current == null or current.id != &"calor":
		return -1.0
	return current.clock + WARM_TIME


static func is_warm(deadline: float) -> bool:
	return current != null and deadline >= 0.0 and current.clock >= deadline


## Segundos até esquentar (0 se já esquentou; -1 se não esquenta).
static func cold_left(deadline: float) -> float:
	if current == null or deadline < 0.0:
		return -1.0
	return maxf(deadline - current.clock, 0.0)


# ------------------------------------------------------------------ rooftop: luz de balada

func drop() -> void:
	_drop_left = DROP_TIME
	AudioManager.play("doorbell", 0.5)
	announced.emit("SOLTA O DROP!", "Luz de balada: a cor dos pedidos engana, confie na letra e no símbolo!")


## Cor da luz de balada agora (alfa = força); alfa 0 quando não tem drop.
static func party_tint() -> Color:
	if current == null or current.party <= 0.01:
		return Color(1, 1, 1, 0)
	var t := current.clock * 1.6
	var i := int(t) % PARTY_COLORS.size()
	var c: Color = PARTY_COLORS[i].lerp(PARTY_COLORS[(i + 1) % PARTY_COLORS.size()], smoothstep(0.75, 1.0, fmod(t, 1.0)))
	c.a = current.party
	return c


func _set_party(v: float) -> void:
	if is_equal_approx(v, party) and v == 0.0:
		return
	party = v
	if bar:
		bar.set_party(party_tint())
