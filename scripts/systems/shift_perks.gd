class_name ShiftPerks
extends Node
## O lado roguelike do expediente: de vez em quando o jogo para e três garrafas aparecem
## na tela, cada uma com um efeito escrito. O jogador pega uma, e o efeito vale até o bar
## fechar. Normalmente as três são garrafas da SORTE (ajudam). Às vezes a rodada é SURPRESA:
## as garrafas vêm viradas, com um "?" no lugar do efeito, e uma delas pode ser do AZAR
## (atrapalha) — só se descobre depois de pegar.
## Com 5% de chance, uma das três é o ABSINTO: a freguesia inteira passa a pedir absinto,
## uma dose derruba qualquer um e cada capotado rende um extra (ver start_absinto).
##
## Os outros sistemas só perguntam: ShiftPerks.mult(&"price"), ShiftPerks.flag(&"wobble"),
## ShiftPerks.absinto_on(). Para criar um efeito novo, acrescente uma linha em PERKS.
##
## Para testar:  godot --path . -- --perks     (garrafas logo no começo do expediente)
##               godot --path . -- --absinto   (idem, e o absinto sempre vem junto)

signal offered(options: Array, mystery: bool)
signal picked(perk: Dictionary)
signal absinto_started(seconds: float)
signal absinto_ended

## Em que altura do expediente (0..1) as garrafas aparecem.
const OFFER_AT := [0.18, 0.45, 0.72]
## Chance de a rodada ser surpresa (garrafas viradas, com "?").
const MYSTERY_CHANCE := 0.3
## Numa rodada surpresa, chance de uma das três (só uma) ser do azar.
const MYSTERY_BAD_CHANCE := 0.6
const ABSINTO_ID := &"absinto"
const ABSINTO_CHANCE := 0.05
const ABSINTO_TIME := 45.0
## Extra por freguês derrubado com absinto.
const ABSINTO_BONUS := 35
## Onde a garrafa de absinto aparece no balcão (um Marker3D "Absinto" na cena do bar
## troca este lugar).
const ABSINTO_SPOT := Vector3(0.8, 1.09, -0.17)

## mods = multiplicadores (price, prep, patience, spawn, strength, passout, hunger);
## flags = liga/desliga (full_clues, fewer_clues, no_food, wobble);
## instant = efeito na hora (money, reputation, time). `color` pinta o líquido da garrafa.
const PERKS := [
	# ------------------------------------------------------------ sorte
	{"id": &"caixinha", "good": true, "name": "Caixinha Gorda", "color": Color(1.0, 0.8, 0.15),
		"desc": "A freguesia paga 30% a mais em tudo.", "mods": {&"price": 1.3}},
	{"id": &"mao_leve", "good": true, "name": "Mão Leve", "color": Color(0.3, 0.75, 1.0),
		"desc": "Você serve as bebidas 40% mais rápido.", "mods": {&"prep": 0.6}},
	{"id": &"paciencia", "good": true, "name": "Santa Paciência", "color": Color(0.75, 0.9, 1.0),
		"desc": "Todo mundo espera 40% mais antes de reclamar.", "mods": {&"patience": 1.4}},
	{"id": &"fila", "good": true, "name": "Fila na Porta", "color": Color(1.0, 0.55, 0.15),
		"desc": "Chega freguês novo bem mais rápido.", "mods": {&"spawn": 0.65}},
	{"id": &"dose_dupla", "good": true, "name": "Dose Dupla", "color": Color(0.9, 0.25, 0.3),
		"desc": "Toda bebida embebeda 50% mais. É capote na certa!", "mods": {&"strength": 1.5}},
	{"id": &"capote", "good": true, "name": "Capote Premiado", "color": Color(0.75, 0.45, 1.0),
		"desc": "Cada freguês capotado rende o dobro.", "mods": {&"passout": 2.0}},
	{"id": &"lince", "good": true, "name": "Olho de Lince", "color": Color(0.5, 1.0, 0.75),
		"desc": "Todo pedido vem com as três pistas, até o de bêbado.", "flags": [&"full_clues"]},
	{"id": &"bucho", "good": true, "name": "Bucho Cheio", "color": Color(0.95, 0.65, 0.35),
		"desc": "Ninguém pede salgado: é só bebida até cair.", "flags": [&"no_food"]},
	{"id": &"bicho", "good": true, "name": "Deu no Bicho", "color": Color(0.35, 0.85, 0.35),
		"desc": "Você ganha R$ 50 na hora.", "instant": {&"money": 50}},
	{"id": &"santo", "good": true, "name": "Santo Forte", "color": Color(1.0, 0.95, 0.6),
		"desc": "A fama do bar recupera 1 estrela.", "instant": {&"reputation": 1}},
	{"id": &"relogio", "good": true, "name": "Relógio Atrasado", "color": Color(0.6, 0.7, 0.9),
		"desc": "O bar fica aberto 40 segundos a mais.", "instant": {&"time": 40.0}},
	# ------------------------------------------------------------ azar
	{"id": &"batizada", "good": false, "name": "Pinga Batizada", "color": Color(0.7, 0.85, 0.9),
		"desc": "Botaram água nas garrafas: tudo embebeda 40% menos.", "mods": {&"strength": 0.6}},
	{"id": &"fiscal", "good": false, "name": "Fiscal na Porta", "color": Color(0.5, 0.5, 0.45),
		"desc": "A propina leva R$ 40 do caixa de hoje.", "instant": {&"money": -40}},
	{"id": &"pavio", "good": false, "name": "Pavio Curto", "color": Color(1.0, 0.3, 0.15),
		"desc": "A freguesia perde a paciência 30% mais rápido.", "mods": {&"patience": 0.7}},
	{"id": &"tremedeira", "good": false, "name": "Tremedeira", "color": Color(0.8, 0.8, 0.3),
		"desc": "Suas mãos tremem: servir demora 50% mais.", "mods": {&"prep": 1.5}},
	{"id": &"pendura", "good": false, "name": "Pendura Aí", "color": Color(0.6, 0.4, 0.25),
		"desc": "Todo mundo pede fiado: 30% a menos em tudo.", "mods": {&"price": 0.7}},
	{"id": &"ressaca", "good": false, "name": "Ressaca do Dono", "color": Color(0.55, 0.75, 0.3),
		"desc": "O bar não para de rodar: sua visão fica balançando.", "flags": [&"wobble"]},
	{"id": &"larica", "good": false, "name": "Larica Geral", "color": Color(0.9, 0.6, 0.2),
		"desc": "A fome bate três vezes mais rápido, e salgado corta o porre.", "mods": {&"hunger": 3.0}},
	{"id": &"oculos", "good": false, "name": "Óculos Embaçado", "color": Color(0.65, 0.65, 0.7),
		"desc": "Os pedidos vêm com uma pista a menos.", "flags": [&"fewer_clues"]},
	{"id": &"fofoca", "good": false, "name": "Fofoca no Bairro", "color": Color(0.85, 0.3, 0.6),
		"desc": "Falaram mal do bar: a fama perde 1 estrela.", "instant": {&"reputation": -1}},
	{"id": &"rua_deserta", "good": false, "name": "Rua Deserta", "color": Color(0.35, 0.4, 0.55),
		"desc": "Demora bem mais para chegar freguês novo.", "mods": {&"spawn": 1.5}},
]

const ABSINTO_PERK := {"id": &"absinto", "good": true, "rare": true, "name": "ABSINTO", "color": Color(0.3, 1.0, 0.2),
	"desc": "A FADA VERDE! O balcão inteiro pede absinto. Uma dose e capota: +R$ 35 por freguês derrubado."}

static var current: ShiftPerks
## Garrafas já pegas neste expediente (na ordem).
static var active: Array[Dictionary] = []
static var absinto_left := 0.0
static var _mods: Dictionary = {}
static var _flags: Dictionary = {}

var shift: ShiftManager
var order_system: OrderSystem
var bar: Bar
var player: PlayerController
## false = as garrafas não aparecem sozinhas (testes chamam offer() na mão).
var enabled := true
## As três garrafas na tela, esperando a escolha.
var pending: Array = []
## A rodada na tela é surpresa (o jogador não vê o que cada garrafa faz).
var mystery := false
var absinto_bottle: BottleDispenser
var rng := RandomNumberGenerator.new()

var _next := 0
var _force_rare := false
var _offer_at: Array = OFFER_AT


# ------------------------------------------------------------------ consultas (estáticas)

## Multiplicador de uma regra do expediente (1.0 = normal).
static func mult(stat: StringName) -> float:
	return _mods.get(stat, 1.0)


static func flag(flag_name: StringName) -> bool:
	return _flags.has(flag_name)


static func absinto_on() -> bool:
	return absinto_left > 0.0


static func reset() -> void:
	active = []
	_mods = {}
	_flags = {}
	absinto_left = 0.0


# ------------------------------------------------------------------ ciclo

func _ready() -> void:
	current = self
	reset()
	rng.randomize()
	var args := OS.get_cmdline_user_args()
	enabled = not GameManager.has_meta("autotest")
	if args.has("--perks") or args.has("--absinto"):
		_offer_at = [0.02, 0.3, 0.6]
		_force_rare = args.has("--absinto")


func _exit_tree() -> void:
	if current == self:
		current = null
		reset()


## Começo de expediente: zera os efeitos e a agenda das garrafas.
func start() -> void:
	reset()
	_next = 0
	pending = []
	_remove_bottle()


func _process(delta: float) -> void:
	if not GameManager.is_playing():
		return
	if enabled and shift and shift.running and _next < _offer_at.size() and shift.progress() >= _offer_at[_next]:
		_next += 1
		offer(_force_rare)
		_force_rare = false
		return
	if absinto_left > 0.0:
		absinto_left = maxf(absinto_left - delta, 0.0)
	elif absinto_bottle and not _absinto_in_use():
		# a hora passou e ninguém mais está esperando absinto: a garrafa some
		_remove_bottle()
		absinto_ended.emit()


# ------------------------------------------------------------------ as três garrafas

## Sorteia três garrafas e para o jogo até o jogador pegar uma (pick).
func offer(force_rare := false, force_mystery := false) -> Array:
	pending = roll(force_rare, force_mystery)
	GameManager.set_state(GameManager.State.PERK)
	offered.emit(pending, mystery)
	return pending


## Três garrafas diferentes, todas da sorte. Na rodada surpresa (ver `mystery`) uma delas
## pode ser trocada por uma do azar. Com sorte (5%), uma é o absinto.
func roll(force_rare := false, force_mystery := false) -> Array:
	mystery = force_mystery or rng.randf() < MYSTERY_CHANCE
	var good: Array = []
	var bad: Array = []
	for p: Dictionary in PERKS:
		if _eligible(p):
			(good if p.good else bad).append(p)
	var out: Array = []
	for i in 3:
		var pool: Array = good
		if pool.is_empty():
			# acabaram as da sorte: o que sobrar é azar, e azar só vem escondido
			pool = bad
			mystery = true
		if pool.is_empty():
			break
		var p: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
		pool.erase(p)
		out.append(p)
	if mystery and not bad.is_empty() and not out.is_empty() and rng.randf() < MYSTERY_BAD_CHANCE:
		var has_bad := false
		for p: Dictionary in out:
			has_bad = has_bad or not p.good
		if not has_bad:
			out[rng.randi_range(0, out.size() - 1)] = bad[rng.randi_range(0, bad.size() - 1)]
	if not out.is_empty() and not absinto_on() and (force_rare or rng.randf() < ABSINTO_CHANCE):
		out[rng.randi_range(0, out.size() - 1)] = ABSINTO_PERK
	return out


## Efeito que dura o expediente não repete; os de "na hora" precisam fazer sentido agora.
func _eligible(p: Dictionary) -> bool:
	var instant: Dictionary = p.get("instant", {})
	if instant.is_empty():
		for a in active:
			if a.id == p.id:
				return false
		return true
	if instant.has(&"reputation"):
		var r := GameManager.reputation
		return r < GameManager.MAX_REPUTATION if int(instant[&"reputation"]) > 0 else r > 1
	if instant.has(&"money") and int(instant[&"money"]) < 0:
		return int(GameManager.stats.money) >= 20
	return true


## O jogador pegou a garrafa `index` das três: o efeito entra e o expediente continua.
func pick(index: int) -> void:
	if pending.is_empty():
		return
	var perk: Dictionary = pending[clampi(index, 0, pending.size() - 1)]
	pending = []
	GameManager.set_state(GameManager.State.PLAYING)
	apply(perk)


func apply(perk: Dictionary) -> void:
	active.append(perk)
	var mods: Dictionary = perk.get("mods", {})
	for stat: StringName in mods:
		_mods[stat] = mult(stat) * float(mods[stat])
	for f: StringName in perk.get("flags", []):
		_flags[f] = true
	var instant: Dictionary = perk.get("instant", {})
	if instant.has(&"money"):
		var amount := int(instant[&"money"])
		GameManager.add_money(maxi(amount, -int(GameManager.stats.money)))
	if instant.has(&"reputation"):
		GameManager.add_reputation(int(instant[&"reputation"]))
	if instant.has(&"time") and shift:
		shift.add_time(float(instant[&"time"]))
	picked.emit(perk)
	if perk.get("rare", false):
		start_absinto()


# ------------------------------------------------------------------ a hora do absinto

## A garrafa de absinto aparece no balcão e todo mundo que está sentado passa a querer
## absinto (quem chegar durante a hora também). Uma dose leva a embriaguez a 100%.
func start_absinto(seconds := ABSINTO_TIME) -> void:
	absinto_left = seconds
	if absinto_bottle == null and bar:
		absinto_bottle = make_bottle(bar)
	for c: CustomerController in get_tree().get_nodes_in_group("customers"):
		c.demand(ABSINTO_ID)
	if player:
		player.add_shake(0.5)
	absinto_started.emit(seconds)


## Põe a garrafa de absinto no balcão de `in_bar`, com o rótulo virado para quem serve.
static func make_bottle(in_bar: Bar) -> BottleDispenser:
	var bev := BeverageDatabase.get_beverage(ABSINTO_ID)
	var d := BottleDispenser.create(bev)
	d.name = "GarrafaDeAbsinto"
	d.add_to_group(&"dinamico")
	var marker := in_bar.find_child("Absinto", true, false) as Node3D
	in_bar.add_child(d)
	d.position = marker.position if marker else ABSINTO_SPOT
	d.rotation.y = PI # os modelos olham para +Z; o barman fica do lado -Z do balcão
	if not GameManager.low_end:
		var glow := OmniLight3D.new()
		glow.light_color = Color(0.35, 1.0, 0.25)
		glow.light_energy = 1.6
		glow.omni_range = 1.6
		glow.position = Vector3(0, 0.3, 0.15)
		d.add_child(glow)
	var m := d.get_node("Model") as Node3D
	m.scale = Vector3(0.1, 0.1, 0.1)
	d.create_tween().tween_property(m, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	return d


## Alguém ainda espera absinto, ou a garrafa está na mão do jogador?
func _absinto_in_use() -> bool:
	if order_system and order_system.count_of(ABSINTO_ID) > 0:
		return true
	return player != null and player.held.is_bottle() and player.held.source == absinto_bottle


func _remove_bottle() -> void:
	if absinto_bottle == null:
		return
	if player and player.held.source == absinto_bottle:
		player.set_held(HeldItem.empty())
	absinto_bottle.queue_free()
	absinto_bottle = null
