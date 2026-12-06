class_name Bar
extends Node3D
## O bar de um ponto. O cenário inteiro está MONTADO NA CENA (scenes/bars/<ponto>.tscn):
## abra a cena no editor para ver e mexer. As peças são modelos do Blender
## (assets/models/, feitos por tools/blender/model_*.py).
##
## Este script não constrói nada: quando o jogo começa, ele só acerta a cena com o que
## vem do save (BarProgress):
##   * reformas e melhorias: os nós do grupo "reforma" dizem, nos metadados `upgrade`,
##     `min_level` e `max_level`, com que nível aparecem; o que não foi comprado some.
##     Pintura e piso novos trocam o material da parede e do chão;
##   * banquetas: tantos "Lugar" quanto o jogador tem, espalhados pelo balcão;
##   * cardápio: os preços do ponto e das melhorias;
##   * garrafas: cada uma no lugar em que o jogador arrumou.
## Depois junta as malhas paradas por material (bem menos desenhos por quadro) e, no
## modo leve (GPUs antigas), troca as luzes pontuais por uma luz direcional.

const SCENE_DIR := "res://scenes/bars/"
const MATERIAL_DIR := "res://assets/materials/"
const WORLD_LAYER := 1
## Paredes invisíveis que só bloqueiam o jogador (o raycast de interação as ignora).
const PLAYER_BLOCK_LAYER := 16
## Formatos de bar (BarLocations "outside" diz qual é).
enum Shape { BOTECO, ROOFTOP, PRAIA }
## Onde o freguês senta (z da banqueta) e onde ele para antes de sentar.
const SEAT_Z := 0.9
## O balcão dos fregueses (igual nos três pontos): altura do tampo e a beirada do lado
## de quem senta. Os fregueses usam para apoiar os braços sem atravessar (CustomerRig).
const COUNTER_TOP := 1.09
const COUNTER_EDGE_Z := 0.38
const APPROACH_Z := 1.7
## Raio do freguês na malha de navegação e no desvio entre eles.
const CUSTOMER_RADIUS := 0.32
const NAV_CELL := 0.1

var seats: Array[Seat] = []
var dispensers: Dictionary = {} # bev id -> BottleDispenser
var bottle_slots: Dictionary = {} # slot id -> BottleSlot
var cash_register: CashRegister
var snack_trays: Dictionary = {} # food id -> SnackTray
var prep_stations: Array[PrepStation] = []
var glass_stacks: Array[GlassStack] = []
var sink: TrashBin
var player_spawn := Vector3(0, 0.05, -1.1)
var door_inside := Vector3(3.0, 0, 5.3)
var door_outside := Vector3(3.0, 0, 8.0)
var clock_hand_h: Node3D
var clock_hand_m: Node3D
## A jukebox foi instalada neste bar? Quem toca a música se guia por isto.
var has_jukebox := false
## Tema do ponto atual (ver BarLocations.DATA).
var loc: Dictionary
var shape: Shape = Shape.BOTECO

var _tv_mats: Array[ShaderMaterial] = []
## Luzes e materiais que a luz de balada pinta (rooftop).
var _party_lights: Array[Light3D] = []
var _party_mats: Array[StandardMaterial3D] = []
var _ready_done := false


## A cena do ponto em que o jogador está (ainda fora da árvore).
static func load_current() -> Bar:
	return load_location(BarProgress.location)


static func load_location(id: StringName) -> Bar:
	var path := SCENE_DIR + String(id) + ".tscn"
	if not ResourceLoader.exists(path):
		path = SCENE_DIR + String(BarLocations.ORDER[0]) + ".tscn"
	return (load(path) as PackedScene).instantiate() as Bar


## Chame uma vez, com o bar já na árvore.
func setup() -> void:
	if _ready_done:
		return
	_ready_done = true
	loc = BarProgress.loc()
	shape = int(loc.outside) as Shape
	_read_markers()
	_apply_reforms()
	_apply_surfaces()
	_apply_seats()
	_collect()
	MinigameSpot.place_all(self, BarProgress.location)
	CounterHop.place(self, player_spawn)
	_place_bottles()
	_update_menu()
	_apply_lights()
	_start_street()
	_party_mats.assign(Mats.canonicalize(self).get("balada", []))
	_build_navigation()
	SeasonalDecor.apply(self)
	SignFit.fit_all(self) # lê as placas antes da junção das malhas
	merge_static_meshes(self)
	# o ambiente do cenário só existe agora: aplica nele a qualidade escolhida
	GameManager.apply_quality.call_deferred()


# =================================================================== o que vem do save

func _read_markers() -> void:
	var m := find_child("Jogador", true, false) as Node3D
	if m:
		player_spawn = m.position
	m = find_child("PortaDentro", true, false) as Node3D
	if m:
		door_inside = m.position
	m = find_child("PortaFora", true, false) as Node3D
	if m:
		door_outside = m.position
	clock_hand_h = find_child("PonteiroHora", true, false) as Node3D
	clock_hand_m = find_child("PonteiroMinuto", true, false) as Node3D


## Some com o que o caderninho ainda não comprou (e com o que a reforma aposenta).
func _apply_reforms() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"reforma"):
		if not is_ancestor_of(n):
			continue
		var lvl := BarProgress.level(StringName(n.get_meta("upgrade", "")))
		if lvl < int(n.get_meta("min_level", 0)) or lvl > int(n.get_meta("max_level", 99)):
			n.get_parent().remove_child(n)
			n.free()
		elif n is Node3D:
			(n as Node3D).visible = true
	has_jukebox = find_child("Jukebox", true, false) != null


## Pintura nova e piso novo trocam o material da parede e do chão do ponto.
func _apply_surfaces() -> void:
	var id := String(BarProgress.location)
	if BarProgress.level(&"pintura") > 0:
		_swap_material("parede_%s" % id, load(MATERIAL_DIR + "parede_%s_nova.tres" % id))
	if BarProgress.level(&"piso") > 0:
		_swap_material("piso_%s" % id, load(MATERIAL_DIR + "piso_%s_novo.tres" % id))
	elif GameManager.low_end and int(loc.floor.pattern) == 0:
		# o piso de caquinhos é caro por pixel: nas GPUs fracas vira textura
		_swap_material("piso_%s" % id, BarShaders.floor_texture_material())
	for name: String in ["tv_tubo", "tv_tela"]:
		if ResourceLoader.exists(MATERIAL_DIR + name + ".tres"):
			_tv_mats.append(load(MATERIAL_DIR + name + ".tres"))


func _swap_material(from_name: String, to: Material) -> void:
	var from: Material = load(MATERIAL_DIR + from_name + ".tres")
	if from == null or to == null:
		return
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mi.material_override == from:
			mi.material_override = to
		elif mi.mesh and mi.material_override == null:
			for s in mi.mesh.get_surface_count():
				if Mats.surface_material(mi, s) == from:
					mi.set_surface_override_material(s, to)


## Banquetas espalhadas pelo balcão; compram-se mais no caderninho de investimentos.
static func seat_xs() -> Array[float]:
	var n := BarProgress.seat_count()
	var spacing := minf(1.6, 6.6 / maxf(n - 1, 1))
	var out: Array[float] = []
	for i in n:
		out.append((i - (n - 1) / 2.0) * spacing)
	return out


## Cada "Lugar" da cena é uma banqueta com o porta-guardanapo e o amendoim na frente.
## Sobram na cena os que o jogador tem; os outros somem.
func _apply_seats() -> void:
	var xs := seat_xs()
	var spots: Array[Node3D] = []
	var holder := find_child("Lugares", true, false)
	if holder:
		for c in holder.get_children():
			if c is Node3D:
				spots.append(c)
	seats.clear()
	for i in spots.size():
		var spot := spots[i]
		if i >= xs.size():
			holder.remove_child(spot)
			spot.free()
			continue
		spot.visible = true
		spot.position.x = xs[i]
	for i in xs.size():
		var s := Seat.new()
		s.index = i
		s.position = Vector3(xs[i], 0, SEAT_Z)
		s.approach = Vector3(xs[i], 0, APPROACH_Z)
		seats.append(s)


func _collect() -> void:
	for n: Node in find_children("*", "Area3D", true, false):
		if n is BottleSlot:
			bottle_slots[(n as BottleSlot).id] = n
		elif n is BottleDispenser:
			dispensers[(n as BottleDispenser).beverage_id] = n
		elif n is CashRegister:
			cash_register = n
		elif n is SnackTray:
			snack_trays[(n as SnackTray).beverage_id] = n
		elif n is PrepStation:
			prep_stations.append(n)
		elif n is GlassStack:
			glass_stacks.append(n)
		elif n is TrashBin:
			sink = n
	for n: Node in get_tree().get_nodes_in_group(&"luz_balada"):
		if n is Light3D and is_ancestor_of(n):
			_party_light(n)


## Cada bebida vai pro lugar salvo (arrumação do jogador) ou, se não tiver, pro primeiro
## lugar livre do móvel de origem dela. A cena já traz as garrafas na arrumação padrão.
func _place_bottles() -> void:
	for d: BottleDispenser in dispensers.values():
		if d.slot:
			d.slot.occupant = null
			d.slot = null
	var pending: Array[BeverageData] = []
	for bev in BeverageDatabase.drinks():
		if not dispensers.has(bev.id):
			dispensers[bev.id] = BottleDispenser.create(bev)
		var saved: BottleSlot = bottle_slots.get(BarProgress.slot_of(bev.id))
		if saved and saved.occupant == null:
			saved.place(dispensers[bev.id])
		else:
			pending.append(bev)
	for bev in pending:
		var target: BottleSlot = null
		for slot: BottleSlot in bottle_slots.values():
			if slot.occupant == null and String(slot.id).begins_with(String(bev.station) + "_"):
				target = slot
				break
		if target == null:
			for slot: BottleSlot in bottle_slots.values():
				if slot.occupant == null:
					target = slot
					break
		if target == null:
			push_warning("Sem lugar para %s" % bev.id)
			dispensers[bev.id].queue_free()
			dispensers.erase(bev.id)
			continue
		target.place(dispensers[bev.id])


## Os preços do cardápio de giz mudam com o ponto e com o "cardápio reajustado".
func _update_menu() -> void:
	var board := find_child("Cardapio", true, false)
	if board == null:
		return
	for bev in BeverageDatabase.all():
		var l := board.get_node_or_null("Item_%s" % bev.id) as Label3D
		if l:
			l.text = menu_line(bev, BarProgress.price_of(bev))


static func menu_line(bev: BeverageData, price: int) -> String:
	return "%s  %s  R$%d" % [bev.letter, bev.local_name(), price]


# =================================================================== luzes

## Em GPUs fracas cada luz pontual redesenha a cena: lá fica só a luz direcional quente
## ("LuzPrincipal") com um ambiente mais forte, e o brilho das lâmpadas é só visual.
func _apply_lights() -> void:
	var key := find_child("LuzPrincipal", true, false) as DirectionalLight3D
	if GameManager.low_end:
		for l: Node in find_children("*", "Light3D", true, false):
			if l != key:
				l.get_parent().remove_child(l)
				l.free()
		if key:
			key.visible = true
			_party_light(key)
		# Environment mínimo: os efeitos de pós-processamento custavam metade do frame.
		var we := find_child("Ambiente", true, false) as WorldEnvironment
		if we and we.environment:
			var env := Environment.new()
			env.background_mode = we.environment.background_mode
			env.sky = we.environment.sky
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = loc.ambient
			env.ambient_light_energy = 0.5
			env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
			we.environment = env
	else:
		if key:
			key.get_parent().remove_child(key)
			key.free()
		# sombras só fora do renderer de compatibilidade
		if RenderingServer.get_current_rendering_method() == "gl_compatibility":
			for l: Light3D in find_children("*", "Light3D", true, false):
				l.shadow_enabled = false


## Registra uma luz que a luz de balada pinta (guarda a cor e a força normais).
func _party_light(l: Light3D) -> void:
	if shape != Shape.ROOFTOP or _party_lights.has(l):
		return
	l.set_meta("base_color", l.light_color)
	l.set_meta("base_energy", l.light_energy)
	_party_lights.append(l)


## Boteco: o carro que passa na rua de tempos em tempos.
func _start_street() -> void:
	var car := find_child("CarroPassando", true, false) as Node3D
	if car == null:
		return
	var tw := create_tween().set_loops()
	tw.tween_interval(6.0)
	tw.tween_property(car, "position:x", 40.0, 7.0).from(-40.0)


# =================================================================== durante o turno

func set_clock(hours: float) -> void:
	if clock_hand_h and clock_hand_m:
		clock_hand_h.rotation.z = -fmod(hours, 12.0) / 12.0 * TAU
		clock_hand_m.rotation.z = -fmod(hours, 1.0) * TAU


## Gol! As TVs piscam por uns segundos (BarChallenge, boteco).
func flash_tv() -> void:
	for m: ShaderMaterial in _tv_mats:
		var tw := create_tween()
		tw.tween_method(func(v: float) -> void: m.set_shader_parameter("goal", v), 1.0, 0.0, 4.0).set_ease(Tween.EASE_IN)


## Luz de balada (BarChallenge, rooftop): as luzes de festa tomam a cor do drop.
func set_party(tint: Color) -> void:
	for l: Light3D in _party_lights:
		if not is_instance_valid(l):
			continue
		var base: Color = l.get_meta("base_color")
		var e: float = l.get_meta("base_energy")
		l.light_color = base.lerp(Color(tint.r, tint.g, tint.b), tint.a)
		var boost := 0.5 if l is DirectionalLight3D else 1.2 + 0.8 * sin(Time.get_ticks_msec() * 0.02)
		l.light_energy = e * (1.0 + tint.a * boost)
	for m: StandardMaterial3D in _party_mats:
		if not m.has_meta("base"):
			m.set_meta("base", m.emission)
		m.emission = (m.get_meta("base") as Color).lerp(Color(tint.r, tint.g, tint.b), tint.a)


# =================================================================== navegação

## Malha de navegação do salão, feita na hora a partir das colisões (paredes, balcão e
## mesas): os fregueses contornam as mesas entre a porta e o balcão em vez de atravessar.
func _build_navigation() -> void:
	var nm := NavigationMesh.new()
	nm.cell_size = NAV_CELL
	nm.cell_height = NAV_CELL
	nm.agent_radius = CUSTOMER_RADIUS
	nm.agent_height = 1.6
	nm.agent_max_climb = 0.2
	nm.agent_max_slope = 30.0
	nm.region_min_size = 1.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = WORLD_LAYER | PLAYER_BLOCK_LAYER
	# só o pedaço entre o balcão e a porta (a rua lá fora não interessa)
	var lo := Vector3(-10.0, -0.5, APPROACH_Z - 0.8)
	var hi := Vector3(10.0, 2.5, door_inside.z + 1.0)
	nm.filter_baking_aabb = AABB(lo, hi - lo)
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, self)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	var region := NavigationRegion3D.new()
	region.name = "Navegacao"
	region.navigation_mesh = nm
	add_child(region)
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, NAV_CELL)
	NavigationServer3D.map_set_cell_height(map, NAV_CELL)


## Caminho pela malha de navegação de `from` até `to` (pontos no chão). Se a malha não
## achou caminho, devolve a linha reta.
func nav_path(from: Vector3, to: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		var pts := NavigationServer3D.map_get_path(map, from, to, true)
		if pts.size() >= 2 and Vector2(pts[-1].x - to.x, pts[-1].z - to.z).length() < 0.6:
			for i in range(1, pts.size() - 1):
				out.append(Vector3(pts[i].x, 0.0, pts[i].z))
	out.append(to)
	return out


# =================================================================== otimização

## Junta todas as malhas paradas (fora de interativos e peças animadas) em uma malha por
## material. Reduz ~1000 desenhos por quadro para algumas dezenas: essencial em GPUs
## antigas. Fica de fora o que está no grupo "dinamico" (ou dentro de um nó dele).
static func merge_static_meshes(root: Node3D) -> void:
	var groups: Dictionary = {} # Material -> Array[[MeshInstance3D, superfície]]
	var used: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or not _is_static(mi, root):
			continue
		var all := true
		for s in mi.mesh.get_surface_count():
			if Mats.surface_material(mi, s) == null:
				all = false
		if not all:
			continue
		used.append(mi)
		for s in mi.mesh.get_surface_count():
			var mat := Mats.surface_material(mi, s)
			if not groups.has(mat):
				groups[mat] = []
			groups[mat].append([mi, s])
	var inv := root.global_transform.affine_inverse()
	for mat: Material in groups:
		var st := SurfaceTool.new()
		for pair: Array in groups[mat]:
			var mi: MeshInstance3D = pair[0]
			st.append_from(mi.mesh, pair[1], inv * mi.global_transform)
		var merged := MeshInstance3D.new()
		merged.name = "Merged"
		merged.mesh = st.commit()
		merged.material_override = mat
		merged.set_meta("no_highlight", true)
		root.add_child(merged)
	for mi in used:
		mi.get_parent().remove_child(mi)
		mi.free()


static func _is_static(n: Node, root: Node) -> bool:
	var p := n
	while p != null and p != root:
		if p is Interactable or p is Spinner or p.is_in_group(&"dinamico"):
			return false
		p = p.get_parent()
	return true
