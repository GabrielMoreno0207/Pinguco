class_name BarBuilder
extends Node3D
## Monta o buteco inteiro: arquitetura, balcão, geladeira, prateleiras, mesas,
## decoração, luzes e os pontos interativos.
## O visual vem do ponto atual (BarLocations) e das reformas compradas (BarProgress);
## a área de trabalho atrás do balcão é igual em todos os pontos.
## Cada ponto tem um FORMATO próprio (ver `shape`): o boteco é a caixa de azulejo com
## balcão em L de frente pra rua, o beach club é um quiosque aberto com telhado de palha
## no meio da areia, e o rooftop é um terraço com pergolado e vidro no alto de um prédio.
## Lá fora tem um mundo de verdade (rua com casas, praia com mar, cidade lá embaixo).
## As peças vêm do Blender (tools/blender/model_*.py → assets/models/).

const WORLD_LAYER := 1
## Paredes invisíveis que só bloqueiam o jogador (o raycast de interação as ignora).
const PLAYER_BLOCK_LAYER := 16

const ROOM_MIN := Vector3(-6.0, 0.0, -2.6)
const ROOM_MAX := Vector3(6.0, 3.2, 6.2)
const COUNTER_TOP := 1.05
const BACK_TOP := 0.95
const PREP_XS := [-1.6, 0.0, 1.6]
const BAR_MODELS := "res://assets/models/bar/"
const PROP_MODELS := "res://assets/models/props/"
const OUTSIDE_MODELS := "res://assets/models/outside/"
## Formatos de bar (BarLocations "outside" diz qual é).
enum Shape { BOTECO, ROOFTOP, PRAIA }
## Troncos do quiosque da praia (mesmos números de tools/blender/model_bars.py).
const PRAIA_POST_Z := [-2.45, -0.6, 0.35, 1.5, 2.65, 3.8, 4.95, 6.05]
const PRAIA_FRONT_POST_X := [-4.0, 0.9, 2.1, 3.9]
const PRAIA_PALMS := [[-8.6, 1.0, 20.0], [-9.6, 5.6, 140.0], [8.8, 0.4, 260.0], [9.4, 6.2, 80.0],
	[7.2, 9.8, 200.0], [-6.8, 9.6, 320.0]]
## Areia da praia (x, z); o mar começa na borda.
const SAND_MIN := Vector2(-12.5, -8.0)
const SAND_MAX := Vector2(12.5, 15.0)
## Rooftop: colunas do pergolado (z), DJ, sofá e o hall do elevador (mesmos números do
## tools/blender/model_bars.py).
const ROOF_COL_Z := [0.5, 3.25, 6.0]
const ROOF_DJ := Vector3(-4.4, 0, 5.35)
const ROOF_SOFA := Vector3(-5.45, 0, 3.5)
const ROOF_HUT_X := Vector2(2.0, 4.0)
const ROOF_HUT_Z := Vector2(6.2, 8.9)
## Rua do boteco (faixa de asfalto entre os dois meios-fios, em z).
const STREET_Z := Vector2(9.2, 15.4)

var seats: Array[Seat] = []
var dispensers: Dictionary = {} # bev id -> BottleDispenser
## Lugares para garrafas, na ordem em que recebem as bebidas de cada móvel.
var bottle_slots: Dictionary = {} # slot id -> BottleSlot
var cash_register: CashRegister
var snack_trays: Dictionary = {} # food id -> SnackTray
var prep_stations: Array[PrepStation] = []
var glass_stacks: Array[GlassStack] = []
var sink: TrashBin
var player_spawn := Vector3(0, 0.05, -1.1)
var door_inside := Vector3(3.0, 0, 5.3)
var door_outside := Vector3(3.0, 0, 8.0)
var spinners: Array[Node3D] = []
var clock_hand_h: Node3D
var clock_hand_m: Node3D
## A jukebox foi instalada neste bar? Quem toca a música se guia por isto.
var has_jukebox := false

## Tema do ponto atual (ver BarLocations.DATA).
var loc: Dictionary
var _wall_mat: ShaderMaterial
var _wood := Color(0.55, 0.3, 0.16)
var _wood_dark := Color(0.36, 0.19, 0.1)
## Tampos das mesas do salão (a mobília nova põe toalha e vela em cada um).
var _table_tops: Array[Vector3] = []
var shape: Shape = Shape.BOTECO
var _tv_mats: Array[ShaderMaterial] = []
## Luzes que a luz de balada pinta (só o rooftop registra).
var _party_lights: Array[Light3D] = []
var _party_mats: Array[StandardMaterial3D] = []
## Raio do tampo das mesas (para a toalha da mobília nova).
var _table_r := 0.5


func build() -> void:
	loc = BarProgress.loc()
	shape = int(loc.outside) as Shape
	_wood = loc.wood
	_wood_dark = loc.wood_dark
	var painted := BarProgress.level(&"pintura") > 0
	var wall: Dictionary = (loc.wall_new if painted else loc.wall).duplicate()
	wall["grime"] = 0.0 if painted else 0.6
	_wall_mat = BarShaders.material(BarShaders.WALL, wall)
	_build_environment()
	_build_room()
	_build_main_counter()
	_build_back_area()
	_build_fridge()
	_place_bottles()
	_build_menu_board()
	_build_customer_area()
	_build_decor()
	_build_reforms()
	_build_lights()
	_build_seats()
	merge_static_meshes(self)


# =================================================================== ambiente

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	_apply_sky(env)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = loc.ambient
	env.ambient_light_energy = 0.32
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	env.ssao_intensity = 1.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.18
	env.adjustment_contrast = 1.05
	env.fog_enabled = true
	env.fog_light_color = loc.fog
	env.fog_density = 0.012 if shape == Shape.BOTECO else 0.006
	env.fog_sky_affect = 0.0
	we.environment = env
	add_child(we)


## Céu de noite com lua e estrelas (o tom do horizonte muda com o ponto).
func _apply_sky(env: Environment) -> void:
	var sky := Sky.new()
	sky.sky_material = BarShaders.material(BarShaders.SKY, {"scene": int(loc.outside)})
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky


# =================================================================== arquitetura

func _solid(size: Vector3, pos: Vector3, layer := WORLD_LAYER) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = pos
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	add_child(body)
	return body


func _wall(size: Vector3, pos: Vector3) -> void:
	var body := _solid(size, pos)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = _wall_mat
	body.add_child(mi)


func _build_room() -> void:
	var size := ROOM_MAX - ROOM_MIN
	var center := (ROOM_MAX + ROOM_MIN) / 2.0
	# piso (no rooftop o deck avança até o hall do elevador)
	var extra := 2.8 if shape == Shape.ROOFTOP else 0.0
	var floor_body := _solid(Vector3(size.x, 0.2, size.z + 3.0), Vector3(center.x, -0.1, center.z + 1.5))
	var floor_mesh := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(size.x, 0.2, size.z)
	floor_mesh.mesh = fm
	floor_mesh.position.z = -1.5
	floor_mesh.material_override = _floor_material()
	floor_body.add_child(floor_mesh)
	var t := 0.2
	# parede do fundo (prateleiras e cardápio) e divisórias atrás do balcão: iguais em todo ponto
	_wall(Vector3(size.x, size.y, t), Vector3(center.x, size.y / 2.0, ROOM_MIN.z - t / 2.0))
	_wall(Vector3(t, size.y, 2.95), Vector3(-3.95 - t / 2.0, size.y / 2.0, -1.125))
	_wall(Vector3(t, size.y, 2.95), Vector3(3.95 + t / 2.0, size.y / 2.0, -1.125))
	var fz := ROOM_MAX.z + t / 2.0
	match shape:
		Shape.PRAIA:
			_build_kiosk()
		Shape.ROOFTOP:
			_build_terrace(extra)
		_:
			_side_walls(t)
			# teto baixo com vigas
			Mats.box(self, Vector3(size.x, 0.1, size.z), Vector3(center.x, ROOM_MAX.y + 0.05, center.z), loc.ceiling, false)
			for i in 7:
				Mats.box(self, Vector3(size.x, 0.14, 0.14), Vector3(center.x, ROOM_MAX.y - 0.07, ROOM_MIN.z + 0.6 + i * 1.3), _wood_dark, false)
			# fachada de boteco: duas portas de aço (x -5.6..-3.4 e 2.2..3.8) com pilastra no meio
			_wall(Vector3(0.4, size.y, t), Vector3(-5.8, size.y / 2.0, fz))
			_wall(Vector3(5.6, size.y, t), Vector3(-0.6, size.y / 2.0, fz))
			_wall(Vector3(2.2, size.y, t), Vector3(4.9, size.y / 2.0, fz))
			_wall(Vector3(2.2, 0.8, t), Vector3(-4.5, 2.8, fz))
			_wall(Vector3(1.6, 0.8, t), Vector3(3.0, 2.8, fz))
			_roll_door(Vector3(-4.5, 0, ROOM_MAX.z + 0.1), 2.2)
			_roll_door(Vector3(3.0, 0, ROOM_MAX.z + 0.1), 1.6)
	_build_outside()


func _side_walls(t: float) -> void:
	var size := ROOM_MAX - ROOM_MIN
	var center := (ROOM_MAX + ROOM_MIN) / 2.0
	_wall(Vector3(t, size.y, size.z), Vector3(ROOM_MIN.x - t / 2.0, size.y / 2.0, center.z))
	_wall(Vector3(t, size.y, size.z), Vector3(ROOM_MAX.x + t / 2.0, size.y / 2.0, center.z))


## Pontos ao ar livre (praia e rooftop): sem parede dos lados nem na frente; o que ia
## pendurado nela vai para os troncos/colunas ou pendurado do teto.
func _open_air() -> bool:
	return shape != Shape.BOTECO


## Altura do teto (ou do que estiver lá em cima) sobre um ponto do salão: é onde se
## penduram lâmpadas, ventiladores e luminárias.
func _ceil(x: float, z: float) -> float:
	match shape:
		Shape.ROOFTOP:
			return 3.17
		Shape.PRAIA:
			var d := minf(minf(x + 6.6, 6.6 - x), minf(z + 3.2, 6.8 - z))
			return 3.0 + 0.45 * maxf(d, 0.0) - 0.2
	return ROOM_MAX.y


func _model(file: String, mats: Dictionary, pos := Vector3.ZERO, yaw_deg := 0.0, scale := Vector3.ONE) -> Node3D:
	return ModelLib.add(self, BAR_MODELS + file + ".glb", mats, pos, deg_to_rad(yaw_deg), scale)


func _prop(file: String, mats: Dictionary, pos := Vector3.ZERO, yaw_deg := 0.0, scale := Vector3.ONE) -> Node3D:
	return ModelLib.add(self, PROP_MODELS + file + ".glb", mats, pos, deg_to_rad(yaw_deg), scale)


func _outside(file: String, mats: Dictionary, pos := Vector3.ZERO, yaw_deg := 0.0, scale := Vector3.ONE) -> Node3D:
	return ModelLib.add(self, OUTSIDE_MODELS + file + ".glb", mats, pos, deg_to_rad(yaw_deg), scale, false)


# --------------------------------------------------------------- rooftop: terraço

func _build_terrace(extra: float) -> void:
	# deck até o hall do elevador e o prédio lá embaixo (fachada com janelas)
	# (começa onde o piso do salão acaba: duas faces no mesmo plano ficariam piscando)
	var deck := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(12.0, 0.2, extra + 0.2)
	deck.mesh = dm
	deck.position = Vector3(0, -0.1, ROOM_MAX.z + (extra + 0.2) / 2.0)
	deck.material_override = _floor_material()
	add_child(deck)
	var bmat := BarShaders.material(BarShaders.BUILDING, {"wall": Color(0.32, 0.3, 0.38), "seed": 4.0, "lit_ratio": 0.35})
	var below := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(12.8, 44.0, 12.0 + extra)
	below.mesh = bm
	below.position = Vector3(0, -22.2, (ROOM_MIN.z + ROOM_MAX.z + extra) / 2.0 - 0.1)
	below.material_override = bmat
	add_child(below)
	var steel := Mats.toon(Color(0.2, 0.2, 0.23), true, 0.35)
	_model("rooftop_pergola", {"steel": steel, "slat": Mats.toon(Color(0.58, 0.4, 0.25), true, 0.7),
		"slab": Mats.toon(Color(0.72, 0.72, 0.74), true, 0.9)})
	var rail := {"concrete": Mats.toon(Color(0.62, 0.62, 0.65), true, 0.9), "glass": Mats.glass(Color(0.75, 0.92, 1.0), 0.18),
		"steel": steel}
	for sx: float in [-6.05, 6.05]:
		_rail_model("glass_rail", rail, Vector3(sx, 0, ROOM_MIN.z), Vector3(sx, 0, ROOM_MAX.z))
	_rail_model("glass_rail", rail, Vector3(-6.05, 0, ROOM_MAX.z + 0.05), Vector3(ROOF_HUT_X.x - 0.2, 0, ROOM_MAX.z + 0.05))
	_rail_model("glass_rail", rail, Vector3(ROOF_HUT_X.y + 0.2, 0, ROOM_MAX.z + 0.05), Vector3(6.05, 0, ROOM_MAX.z + 0.05))
	for sx: float in [-6.05, 6.05]:
		_solid(Vector3(0.3, 1.2, ROOM_MAX.z - ROOM_MIN.z), Vector3(sx, 0.6, (ROOM_MIN.z + ROOM_MAX.z) / 2.0))
	_solid(Vector3(8.0, 1.2, 0.3), Vector3(-2.15, 0.6, ROOM_MAX.z + 0.05))
	_solid(Vector3(2.0, 1.2, 0.3), Vector3(5.1, 0.6, ROOM_MAX.z + 0.05))
	# hall do elevador (os fregueses chegam por ele) com a placa acesa
	var hut_light := Mats.toon(Color(0.9, 0.95, 1.0), false, 0.5, 2.5)
	_model("elevator_hut", {"wall": Mats.toon(Color(0.85, 0.84, 0.8), true, 0.9), "roof": Mats.toon(Color(0.4, 0.4, 0.43), true, 0.9),
		"frame": steel, "door": Mats.toon(Color(0.78, 0.8, 0.84), true, 0.25), "light": hut_light,
		"sign": Mats.toon(Color(0.06, 0.05, 0.1), true, 0.5)})
	var cx := (ROOF_HUT_X.x + ROOF_HUT_X.y) / 2.0
	var lbl := Mats.label3d(self, "ELEVADOR", Vector3(cx, 3.42, ROOF_HUT_Z.x - 0.07), 60, Color(0.6, 1.5, 1.8), 8)
	lbl.rotation_degrees.y = 180
	lbl.pixel_size = 0.0022
	for sx: float in [ROOF_HUT_X.x - 0.1, ROOF_HUT_X.y + 0.1]:
		_solid(Vector3(0.2, 3.0, ROOF_HUT_Z.y - ROOF_HUT_Z.x), Vector3(sx, 1.5, (ROOF_HUT_Z.x + ROOF_HUT_Z.y) / 2.0))
	_solid(Vector3(ROOF_HUT_X.y - ROOF_HUT_X.x, 3.0, 0.2), Vector3(cx, 1.5, ROOF_HUT_Z.y + 0.1))
	var l := OmniLight3D.new()
	l.position = Vector3(cx, 2.6, (ROOF_HUT_Z.x + ROOF_HUT_Z.y) / 2.0)
	l.light_color = Color(0.85, 0.92, 1.0)
	l.light_energy = 0.8
	l.omni_range = 3.0
	add_child(l)
	_omni(l)


# --------------------------------------------------------------- praia: quiosque aberto

func _build_kiosk() -> void:
	var wood := Color(0.6, 0.43, 0.25)
	var rope := Color(0.88, 0.78, 0.52)
	_model("praia_roof", {"thatch": Mats.toon(Color(0.86, 0.68, 0.36), true, 0.95), "wood": Mats.toon(wood, true, 0.8)})
	var post_mats := {"log": Mats.toon(wood, true, 0.8), "rope": Mats.toon(rope, false, 0.9)}
	var rail_mats := {"bamboo": Mats.toon(Color(0.82, 0.72, 0.38), true, 0.6), "rope": Mats.toon(rope, false, 0.9)}
	for sx: float in [-6.0, 6.0]:
		for z: float in PRAIA_POST_Z:
			_model("post", post_mats, Vector3(sx, 0, z))
		for i in PRAIA_POST_Z.size() - 1:
			_rail_model("bamboo_rail", rail_mats, Vector3(sx, 0, PRAIA_POST_Z[i]), Vector3(sx, 0, PRAIA_POST_Z[i + 1]))
	var front: Array = [-6.0] + PRAIA_FRONT_POST_X + [6.0]
	for x: float in PRAIA_FRONT_POST_X:
		_model("post", post_mats, Vector3(x, 0, 6.05))
	for i in front.size() - 1:
		if front[i] == 2.1:
			continue # vão da entrada
		_rail_model("bamboo_rail", rail_mats, Vector3(front[i], 0, 6.05), Vector3(front[i + 1], 0, 6.05))


## Guarda-corpo (bambu da praia, vidro do rooftop) entre dois pontos, em gomos de ~1,2 m.
func _rail_model(file: String, mats: Dictionary, a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	var n := maxi(1, ceili(length / 1.25))
	var dir := (b - a) / length
	var yaw := rad_to_deg(atan2(-dir.z, dir.x))
	for i in n:
		var c := a.lerp(b, (i + 0.5) / n)
		_model(file, mats, c, yaw, Vector3(length / n, 1, 1))


## Sem parede dos lados (praia e rooftop): o que ia pendurado na parede vai para o tronco
## ou a coluna mais perto. No boteco devolve a posição como veio.
func _on_side(pos: Vector3) -> Vector3:
	if shape == Shape.BOTECO or absf(pos.x) < 5.5:
		return pos
	var spots: Array = PRAIA_POST_Z if shape == Shape.PRAIA else ROOF_COL_Z
	var best: float = spots[0]
	for z: float in spots:
		if absf(z - pos.z) < absf(best - pos.z):
			best = z
	return Vector3(signf(pos.x) * (5.86 if shape == Shape.PRAIA else 5.78), pos.y, best)


## z de quem fica "na parede da frente" (ao ar livre, pendurado na frente dos troncos/vigas).
func _front_z() -> float:
	match shape:
		Shape.PRAIA:
			return 5.9
		Shape.ROOFTOP:
			return 5.86
	return ROOM_MAX.z - 0.03


## Piso do ponto; o "piso novo" troca o desenho e tira o encardido.
func _floor_material() -> Material:
	var renewed := BarProgress.level(&"piso") > 0
	var fl: Dictionary = loc.floor_new if renewed else loc.floor
	if int(fl.pattern) == 0:
		return BarShaders.floor_texture_material() if GameManager.low_end else BarShaders.material(BarShaders.FLOOR)
	return BarShaders.material(BarShaders.FLOOR_ALT, {
		"pattern": fl.pattern, "col_a": fl.a, "col_b": fl.b, "grime": 0.0 if renewed else 0.5})


## Batente de metal e porta de enrolar recolhida lá em cima (vão de `width` m).
func _roll_door(pos: Vector3, width: float) -> void:
	var d := Node3D.new()
	d.position = pos
	add_child(d)
	# o batente entra 2 cm no vão: se a face dele ficasse no mesmo plano da quina da parede,
	# as duas ficariam piscando uma por cima da outra
	var half := width / 2.0 + 0.04
	Mats.box(d, Vector3(0.12, 2.4, 0.3), Vector3(-half, 1.2, 0), Color(0.45, 0.48, 0.5))
	Mats.box(d, Vector3(0.12, 2.4, 0.3), Vector3(half, 1.2, 0), Color(0.45, 0.48, 0.5))
	var roll := Mats.cylinder(d, 0.2, width + 0.24, Vector3(0, 2.25, 0.05), Color(0.55, 0.58, 0.6))
	roll.rotation_degrees.z = 90
	for i in 3:
		Mats.box(d, Vector3(width, 0.06, 0.04), Vector3(0, 2.05 - i * 0.07, 0.12), Color(0.5, 0.52, 0.55), false)


# =================================================================== lá fora

## O mundo atrás do bar: a rua do bairro, a praia ou a cidade lá embaixo do terraço.
func _build_outside() -> void:
	match shape:
		Shape.PRAIA:
			_outside_beach()
		Shape.ROOFTOP:
			_outside_city()
		_:
			_outside_street()


## Boteco: calçada, rua com faixa de pedestre, casas e comércio do outro lado, postes
## com fiação, carro estacionado, árvore, orelhão, ponto de ônibus e carro passando.
func _outside_street() -> void:
	var walk := loc.sidewalk as Color
	var curb := Color(0.72, 0.72, 0.7)
	# calçada da frente (com meio-fio) e a do outro lado
	Mats.box(self, Vector3(44, 0.14, 2.8), Vector3(1.0, -0.05, 7.8), walk, false)
	Mats.box(self, Vector3(44, 0.18, 0.22), Vector3(1.0, -0.03, 9.1), curb, false)
	Mats.box(self, Vector3(44, 0.14, 3.0), Vector3(1.0, -0.05, STREET_Z.y + 1.5), walk, false)
	Mats.box(self, Vector3(44, 0.18, 0.22), Vector3(1.0, -0.03, STREET_Z.y + 0.1), curb, false)
	var road := MeshInstance3D.new()
	var rm := PlaneMesh.new()
	rm.size = Vector2(60, STREET_Z.y - STREET_Z.x)
	road.mesh = rm
	road.position = Vector3(1.0, -0.1, (STREET_Z.x + STREET_Z.y) / 2.0)
	road.material_override = BarShaders.material(BarShaders.ROAD, {"z_min": STREET_Z.x, "z_max": STREET_Z.y, "cross_x": 3.0})
	add_child(road)
	# chão lá longe (para não ver o vazio por baixo de nada)
	Mats.box(self, Vector3(120, 0.1, 120), Vector3(0, -0.25, 20), Color(0.2, 0.2, 0.22), false)
	# vizinhos do bar, do mesmo lado da rua
	var trim := Mats.toon(Color(0.95, 0.93, 0.86), true, 0.8)
	var win := Mats.toon(Color(1.0, 0.82, 0.48), false, 0.5, 1.6)
	var win_dark := Mats.toon(Color(0.16, 0.2, 0.3), false, 0.3)
	var frame := Mats.toon(Color(0.22, 0.2, 0.2), true, 0.6)
	var door := Mats.toon(Color(0.5, 0.3, 0.16), true, 0.7)
	var steel := Mats.toon(Color(0.58, 0.6, 0.64), true, 0.5)
	var roof := Mats.toon(Color(0.78, 0.33, 0.2), true, 0.9)
	var row := [ # [modelo, x, cor da parede, cor do letreiro/toldo, texto]
		["house_sobrado", -16.5, Color(0.55, 0.78, 0.6), Color.WHITE, ""],
		["shop_padaria", -9.3, Color(0.98, 0.88, 0.62), Color(0.85, 0.2, 0.2), "PADARIA PÃO QUENTE"],
		["house_terrea", -2.6, Color(0.98, 0.62, 0.5), Color.WHITE, ""],
		["shop_lanchonete", 3.3, Color(0.62, 0.75, 0.95), Color(0.95, 0.75, 0.2), "LANCHES"],
		["house_sobrado", 9.4, Color(0.95, 0.8, 0.35), Color.WHITE, ""],
		["house_terrea", 15.6, Color(0.85, 0.7, 0.9), Color.WHITE, ""],
	]
	var hz := STREET_Z.y + 3.0
	for h: Array in row:
		var accent := Mats.toon(h[3], true, 0.7)
		_outside(h[0], {"wall": Mats.toon(h[2], true, 0.9), "trim": trim, "roof": roof, "window": win, "window_dark": win_dark,
			"frame": frame, "door": door, "steel": steel, "awning": accent, "sign": accent,
			"tank": Mats.toon(Color(0.25, 0.5, 0.88), true, 0.6), "gate": Mats.toon(h[2].darkened(0.15), true, 0.9)},
			Vector3(h[1], 0, hz), 180.0)
		if h[4] != "":
			var y := 3.75 if h[0] == "shop_padaria" else 3.15
			var dx := 0.0 if h[0] == "shop_padaria" else 0.6
			var txt := Mats.label3d(self, h[4], Vector3(h[1] + dx, y, hz - 0.16), 110, Color.WHITE, 16)
			txt.rotation_degrees.y = 180
			txt.pixel_size = 0.006
	# vizinhos do lado de cá (só a frente aparece pela porta)
	for side: float in [-1.0, 1.0]:
		var nx := side * 10.2
		_outside("house_sobrado" if side < 0 else "shop_lanchonete", {"wall": Mats.toon(Color(0.9, 0.85, 0.75) if side < 0 else Color(0.6, 0.85, 0.8), true, 0.9),
			"trim": trim, "roof": roof, "window": win, "window_dark": win_dark, "frame": frame, "door": door, "steel": steel,
			"awning": Mats.toon(Color(0.2, 0.5, 0.8), true, 0.7), "sign": Mats.toon(Color(0.2, 0.5, 0.8), true, 0.7),
			"tank": Mats.toon(Color(0.25, 0.5, 0.88), true, 0.6), "gate": trim}, Vector3(nx, 0, ROOM_MAX.z + 0.2), 0.0,
			Vector3(1.3, 1.0, 1.0) if side > 0 else Vector3.ONE)
	# postes com lâmpada virada pra rua e a fiação entre eles
	var pole_mats := {"pole": Mats.toon(Color(0.72, 0.72, 0.7), true, 0.9), "arm": Mats.toon(Color(0.42, 0.42, 0.45), true, 0.6),
		"insulator": Mats.toon(Color(0.45, 0.65, 0.5), false, 0.4), "transformer": Mats.toon(Color(0.5, 0.52, 0.56), true, 0.5),
		"lamp": Mats.toon(Color(1.0, 0.85, 0.55), false, 0.5, 3.0)}
	var poles := [Vector3(-12.5, 0, 8.95), Vector3(-0.5, 0, 8.95), Vector3(11.5, 0, 8.95)]
	for p: Vector3 in poles:
		_outside("power_pole", pole_mats, p, 0.0)
		var sl := OmniLight3D.new()
		sl.position = p + Vector3(0, 6.1, 1.75)
		sl.light_color = Color(1.0, 0.72, 0.4)
		sl.light_energy = 2.2
		sl.omni_range = 11.0
		add_child(sl)
		_omni(sl)
	for p: Vector3 in [Vector3(-6.5, 0, STREET_Z.y + 0.6), Vector3(6.0, 0, STREET_Z.y + 0.6)]:
		_outside("power_pole", pole_mats, p, 180.0)
	for i in poles.size() - 1:
		for wx: float in [-0.8, -0.3, 0.3, 0.8]:
			_cord(poles[i] + Vector3(wx, 7.42, 0), poles[i + 1] + Vector3(wx, 7.42, 0), 0.5, Color(0.08, 0.08, 0.08))
	# fio que desce do poste até a fachada do bar
	_cord(poles[1] + Vector3(0.3, 7.42, 0), Vector3(1.0, 3.25, ROOM_MAX.z + 0.25), 0.35, Color(0.08, 0.08, 0.08))
	# árvore, orelhão, ponto de ônibus e carros estacionados
	_outside("tree", {"trunk": Mats.toon(Color(0.45, 0.3, 0.2), true, 0.9), "leaves": Mats.toon(Color(0.28, 0.58, 0.25), true, 0.9),
		"curb": Mats.toon(curb, true, 0.9)}, Vector3(-7.6, 0, 8.4), 30.0)
	_outside("tree", {"trunk": Mats.toon(Color(0.45, 0.3, 0.2), true, 0.9), "leaves": Mats.toon(Color(0.22, 0.52, 0.22), true, 0.9),
		"curb": Mats.toon(curb, true, 0.9)}, Vector3(12.0, 0, STREET_Z.y + 1.0), 110.0, Vector3.ONE * 1.15)
	_outside("orelhao", {"shell": Mats.toon(Color(1.0, 0.55, 0.12), true, 0.6), "pole": Mats.toon(Color(0.5, 0.5, 0.52), true, 0.5),
		"phone": Mats.toon(Color(0.2, 0.22, 0.26), true, 0.5)}, Vector3(-1.6, 0, 8.6), 180.0)
	_outside("bus_stop", {"frame": Mats.toon(Color(0.3, 0.32, 0.36), true, 0.5), "roof": Mats.toon(Color(0.25, 0.45, 0.75), true, 0.6),
		"bench": Mats.toon(Color(0.6, 0.38, 0.2), true, 0.7), "panel": Mats.toon(Color(1.0, 0.92, 0.65), false, 0.5, 1.4),
		"glass": Mats.glass(Color(0.8, 0.95, 1.0), 0.2)}, Vector3(2.0, 0, STREET_Z.y + 1.6), 180.0)
	_car(Vector3(-4.6, 0, STREET_Z.x + 1.1), 0.0, Color(0.95, 0.35, 0.25))
	_car(Vector3(8.2, 0, STREET_Z.x + 1.1), 180.0, Color(0.3, 0.6, 0.9))
	_car(Vector3(-10.5, 0, STREET_Z.y - 1.1), 180.0, Color(0.98, 0.85, 0.3))
	# carro passando de tempos em tempos (com farol aceso)
	var moving := _car(Vector3(-40, 0, (STREET_Z.x + STREET_Z.y) / 2.0 + 0.9), 0.0, Color(0.95, 0.95, 0.92))
	moving.set_meta("dynamic", true)
	var head := SpotLight3D.new()
	head.position = Vector3(1.9, 0.7, 0)
	head.rotation_degrees.y = -90
	head.light_color = Color(1.0, 0.9, 0.7)
	head.light_energy = 3.0
	head.spot_range = 9.0
	head.spot_angle = 30.0
	moving.add_child(head)
	if GameManager.low_end:
		head.queue_free()
	var tw := create_tween().set_loops()
	tw.tween_interval(6.0)
	tw.tween_property(moving, "position:x", 40.0, 7.0).from(-40.0)


func _car(pos: Vector3, yaw: float, color: Color) -> Node3D:
	return _outside("car", {"body": Mats.toon(color, true, 0.35), "roof": Mats.toon(color.lightened(0.15), true, 0.35),
		"glass": Mats.toon(Color(0.35, 0.5, 0.65), true, 0.2), "tire": Mats.toon(Color(0.1, 0.1, 0.1), true, 0.9),
		"hub": Mats.toon(Color(0.82, 0.82, 0.85), false, 0.3), "chrome": Mats.toon(Color(0.82, 0.82, 0.85), true, 0.3),
		"headlight": Mats.toon(Color(1.0, 0.95, 0.75), false, 0.5, 2.0), "taillight": Mats.toon(Color(0.95, 0.15, 0.1), false, 0.5, 1.0)},
		pos, yaw)


## Praia: areia em volta, mar de verdade (com onda e espuma), morros no horizonte,
## posto de salva-vidas, barco de pesca, guarda-sóis e pedras.
func _outside_beach() -> void:
	var sand := (loc.sidewalk as Color).darkened(0.08)
	var size := SAND_MAX - SAND_MIN
	Mats.box(self, Vector3(size.x, 0.12, size.y), Vector3((SAND_MIN.x + SAND_MAX.x) / 2.0, -0.08, (SAND_MIN.y + SAND_MAX.y) / 2.0), sand, false)
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	pm.subdivide_width = 8
	pm.subdivide_depth = 8
	sea.mesh = pm
	sea.position = Vector3(0, -0.2, 20)
	sea.material_override = BarShaders.material(BarShaders.SEA, {"sand_min": SAND_MIN, "sand_max": SAND_MAX})
	add_child(sea)
	# morros escuros no horizonte, do outro lado da baía
	var hill := Mats.toon(Color(0.1, 0.16, 0.2), false, 0.9)
	for h: Array in [[-70.0, 120.0, 30.0, 10.0], [-25.0, 140.0, 22.0, 200.0], [40.0, 125.0, 34.0, 80.0], [95.0, 90.0, 26.0, 300.0]]:
		_outside("rock", {"rock": hill}, Vector3(h[0], -1.0, h[1]), h[3], Vector3(h[2], h[2] * 0.9, h[2]))
	var rock := Mats.toon(Color(0.5, 0.47, 0.44), true, 0.9)
	_outside("rock", {"rock": rock}, Vector3(11.2, 0, 13.4), 40.0, Vector3.ONE * 1.2)
	_outside("rock", {"rock": rock}, Vector3(-12.0, 0, -2.0), 160.0, Vector3.ONE * 0.9)
	_outside("lifeguard_tower", {"wood": Mats.toon(Color(0.62, 0.45, 0.28), true, 0.8), "cabin": Mats.toon(Color(0.95, 0.3, 0.2), true, 0.7),
		"roof": Mats.toon(Color(0.98, 0.95, 0.88), true, 0.7), "pole": Mats.toon(Color(0.85, 0.85, 0.85), true, 0.5),
		"flag": Mats.toon(Color(0.95, 0.85, 0.2), true, 0.7)}, Vector3(-8.5, 0, 12.8), 200.0)
	_outside("boat", {"hull": Mats.toon(Color(0.2, 0.52, 0.78), true, 0.6), "stripe": Mats.toon(Color(0.98, 0.35, 0.22), true, 0.6),
		"wood": Mats.toon(Color(0.6, 0.42, 0.25), true, 0.8)}, Vector3(8.0, 0, 12.6), 25.0)
	var umbrellas := [[Vector3(-5.2, 0, 10.2), Color(1.0, 0.45, 0.3), 15.0], [Vector3(-1.4, 0, 12.6), Color(0.15, 0.62, 0.72), -20.0],
		[Vector3(6.8, 0, 9.0), Color(1.0, 0.8, 0.2), 170.0], [Vector3(-9.6, 0, 8.4), Color(0.95, 0.35, 0.55), 60.0]]
	for u: Array in umbrellas:
		_outside("beach_umbrella", {"canopy": Mats.toon(u[1], true, 0.7), "canopy2": Mats.toon(Color(0.98, 0.97, 0.92), true, 0.7),
			"pole": Mats.toon(Color(0.9, 0.9, 0.88), true, 0.5), "chair": Mats.toon(Color(0.9, 0.9, 0.92), true, 0.4),
			"fabric": Mats.toon((u[1] as Color).darkened(0.1), true, 0.8)}, u[0], u[2])
	var palm_mats := {"trunk": Mats.toon(Color(0.52, 0.37, 0.22), true, 0.9),
		"frond": Mats.toon(Color(0.24, 0.6, 0.24), false, 0.7), "coconut": Mats.toon(Color(0.42, 0.55, 0.18), true, 0.6)}
	for p: Array in PRAIA_PALMS:
		_model("palm", palm_mats, Vector3(p[0], 0, p[1]), p[2])


## Rooftop: a cidade em volta e lá embaixo. Torres de vários tamanhos com janelas acesas,
## telhados vizinhos com caixa d'água e ar-condicionado, e a rua lá no fundo.
func _outside_city() -> void:
	Mats.box(self, Vector3(400, 0.5, 400), Vector3(0, -45.5, 0), Color(0.08, 0.08, 0.1), false)
	var roofm := Mats.toon(Color(0.22, 0.22, 0.26), true, 0.9)
	var detail := Mats.toon(Color(0.45, 0.45, 0.5), true, 0.5)
	var beacon := Mats.toon(Color(1.0, 0.15, 0.1), false, 0.5, 4.0)
	var walls := [Color(0.3, 0.32, 0.42), Color(0.36, 0.3, 0.34), Color(0.26, 0.3, 0.32), Color(0.4, 0.36, 0.3), Color(0.24, 0.24, 0.32)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var models := ["tower_a", "tower_b", "tower_c"]
	var i := 0
	for ring: Array in [[38.0, 10], [62.0, 14], [95.0, 16]]:
		var radius: float = ring[0]
		var count: int = ring[1]
		for k in count:
			var a := TAU * (k + rng.randf_range(-0.3, 0.3)) / count
			var r := radius + rng.randf_range(-6.0, 6.0)
			var pos := Vector3(sin(a) * r, -45.0, cos(a) * r + 2.0)
			var sc := rng.randf_range(0.75, 1.25)
			var bmat := BarShaders.material(BarShaders.BUILDING, {"wall": walls[i % walls.size()], "seed": float(i) * 7.3,
				"lit_ratio": rng.randf_range(0.3, 0.6)})
			_outside(models[i % 3], {"facade": bmat, "roof": roofm, "detail": detail, "beacon": beacon}, pos,
				rng.randf_range(0.0, 360.0), Vector3(sc, rng.randf_range(1.15, 2.3), sc))
			i += 1
	# prédios vizinhos mais baixos, coladinhos, com as coisas de telhado
	var tank := {"tank": Mats.toon(Color(0.25, 0.5, 0.85), true, 0.6), "legs": Mats.toon(Color(0.35, 0.35, 0.38), true, 0.5)}
	var ac := {"box": Mats.toon(Color(0.86, 0.86, 0.84), true, 0.6), "fan": Mats.toon(Color(0.25, 0.25, 0.28), true, 0.5)}
	for nb: Array in [[Vector3(-15.0, -6.0, 2.0), Vector3(14, 0, 16)], [Vector3(16.0, -9.0, 4.0), Vector3(15, 0, 18)],
			[Vector3(0.0, -12.0, 20.0), Vector3(26, 0, 14)], [Vector3(-14.0, -4.0, -12.0), Vector3(14, 0, 12)],
			[Vector3(15.0, -7.0, -11.0), Vector3(14, 0, 12)]]:
		var top: Vector3 = nb[0]
		var sz: Vector3 = nb[1]
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(sz.x, 45.0 + top.y, sz.z)
		mi.mesh = bm
		mi.position = Vector3(top.x, (top.y - 45.0) / 2.0, top.z)
		mi.material_override = BarShaders.material(BarShaders.BUILDING, {"wall": walls[i % walls.size()], "seed": float(i) * 3.1,
			"lit_ratio": 0.4})
		add_child(mi)
		i += 1
		_outside("water_tank", tank, top + Vector3(-sz.x * 0.25, 0, sz.z * 0.15), rng.randf_range(0.0, 90.0))
		for k in 3:
			_outside("ac_unit", ac, top + Vector3(sz.x * 0.1 + k * 1.2, 0, -sz.z * 0.2), 0.0)


# =================================================================== balcão principal

func _build_main_counter() -> void:
	var length := 7.9
	_solid(Vector3(length, COUNTER_TOP, 0.7), Vector3(0, COUNTER_TOP / 2.0, 0))
	if shape != Shape.BOTECO:
		# gabinete do lado do jogador (a frente bonita do modelo fica virada pro salão)
		Mats.box(self, Vector3(length, 1.0, 0.62), Vector3(0, 0.5, -0.04), _wood_dark)
		for x in [-2.6, 0.0, 2.6]:
			Mats.box(self, Vector3(2.4, 0.72, 0.02), Vector3(x, 0.5, -0.36), _wood, false)
			Mats.sphere(self, 0.02, Vector3(x + 1.0, 0.62, -0.38), Color(0.85, 0.7, 0.3), false)
	match shape:
		Shape.ROOFTOP:
			# tampo de pedra, frente de ripas e fita de LED embaixo da borda
			var led := Mats.toon(Color(1.0, 0.3, 0.75), false, 0.5, 3.0).duplicate() as StandardMaterial3D
			_party_mats.append(led)
			_model("rooftop_counter", {"top": Mats.toon(Color(0.2, 0.2, 0.23), true, 0.25), "slat": Mats.toon(_wood, true, 0.7),
				"dark": Mats.toon(_wood_dark, true, 0.6), "led": led, "steel": Mats.toon(Color(0.75, 0.76, 0.8), false, 0.3)})
		Shape.PRAIA:
			# frente curva de bambu, tampo grosso e o toldo de palha do quiosque
			_model("praia_counter", {"top": Mats.toon(_wood, true, 0.5), "bamboo": Mats.toon(Color(0.82, 0.72, 0.38), true, 0.6),
				"rope": Mats.toon(Color(0.88, 0.78, 0.52), false, 0.9), "wood": Mats.toon(_wood_dark, true, 0.8),
				"thatch": Mats.toon(Color(0.86, 0.68, 0.36), true, 0.95)})
		_:
			_tiled_counter(Vector3(length, COUNTER_TOP, 0.7), Vector3(0, 0, 0), true)
			# balcão em L: o retorno azulejado avança pelo salão na ponta esquerda
			_solid(Vector3(0.7, COUNTER_TOP, 1.4), Vector3(-4.3, COUNTER_TOP / 2.0, 0.35))
			_tiled_counter(Vector3(0.7, COUNTER_TOP, 1.4), Vector3(-4.3, 0, 0.35), false)
			_peanut_bowl(Vector3(-4.3, COUNTER_TOP + 0.04, 0.75))
			var beer := BeverageModels.build_container(BeverageDatabase.get_beverage(&"cerveja"), false)
			beer.position = Vector3(-4.35, COUNTER_TOP + 0.04, 0.3)
			add_child(beer)
	# estações de preparo (lado do jogador)
	for i in PREP_XS.size():
		var p := PrepStation.create(i)
		p.position = Vector3(PREP_XS[i], COUNTER_TOP + 0.04, -0.17)
		add_child(p)
		prep_stations.append(p)
	# estufa de salgados na ponta do balcão
	_build_snack_case(Vector3(3.45, COUNTER_TOP + 0.04, 0.05))
	# porta-guardanapo e amendoim na frente de cada banqueta
	for x: float in seat_xs():
		_napkin_holder(Vector3(x + 0.3, COUNTER_TOP + 0.04, 0.3))
		_peanut_bowl(Vector3(x - 0.3, COUNTER_TOP + 0.04, 0.28))


## Balcão de boteco: corpo de azulejo, tampo de madeira envernizada e, na frente
## principal, rodapé e apoio de pé cromado.
func _tiled_counter(size: Vector3, base: Vector3, main: bool) -> void:
	var front := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(size.x, size.y - 0.06, size.z - 0.04)
	front.mesh = fm
	front.position = base + Vector3(0, (size.y - 0.06) / 2.0, 0)
	front.material_override = BarShaders.material(BarShaders.WALL, {
		"tile_a": loc.counter_tile[0], "tile_b": loc.counter_tile[1], "tile_top": 5.0, "tile_size": 0.12})
	add_child(front)
	if not main:
		Mats.box(self, Vector3(size.x + 0.14, 0.07, size.z + 0.12), base + Vector3(0, COUNTER_TOP + 0.005, 0.02), _wood)
		Mats.box(self, Vector3(size.x, 0.12, size.z - 0.02), base + Vector3(0, 0.06, 0), _wood_dark, false)
		return
	Mats.box(self, Vector3(size.x + 0.1, 0.07, 0.92), Vector3(0, COUNTER_TOP + 0.005, 0.03), _wood)
	Mats.box(self, Vector3(size.x + 0.12, 0.05, 0.06), Vector3(0, COUNTER_TOP - 0.02, 0.5), _wood_dark)
	Mats.box(self, Vector3(size.x, 0.12, 0.04), Vector3(0, 0.06, 0.36), _wood_dark, false)
	var bar := Mats.cylinder(self, 0.025, size.x - 0.2, Vector3(0, 0.25, 0.48), Color(0.8, 0.8, 0.85), false)
	bar.rotation_degrees.z = 90
	for x in [-3.6, -1.2, 1.2, 3.6]:
		Mats.box(self, Vector3(0.04, 0.22, 0.12), Vector3(x, 0.17, 0.42), Color(0.75, 0.75, 0.8), false)


func _build_snack_case(pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	Mats.box(n, Vector3(0.75, 0.04, 0.55), Vector3(0, 0.02, 0), Color(0.75, 0.75, 0.78))
	var glass := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.73, 0.38, 0.53)
	glass.mesh = gm
	glass.position.y = 0.23
	glass.material_override = Mats.glass(Color(0.85, 0.95, 1.0), 0.18)
	n.add_child(glass)
	Mats.box(n, Vector3(0.75, 0.03, 0.55), Vector3(0, 0.43, 0), Color(0.75, 0.75, 0.78))
	var lamp := Mats.box(n, Vector3(0.6, 0.02, 0.04), Vector3(0, 0.41, 0), Color(1.0, 0.8, 0.5), false)
	lamp.material_override = Mats.toon(Color(1.0, 0.75, 0.4), false, 0.5, 2.5)
	# bandejas de salgados (interativas)
	var foods := BeverageDatabase.foods()
	for i in foods.size():
		var tray := SnackTray.create(foods[i])
		tray.position = Vector3(lerpf(-0.18, 0.18, float(i) / maxf(foods.size() - 1, 1)), 0.04, 0.0)
		n.add_child(tray)
		snack_trays[foods[i].id] = tray
	var tag := Mats.label3d(n, "SALGADOS", Vector3(0, 0.25, 0.28), 30, UiTheme.RED, 6)
	tag.pixel_size = 0.0016


func _napkin_holder(pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	Mats.box(n, Vector3(0.12, 0.02, 0.07), Vector3(0, 0.01, 0), Color(0.8, 0.8, 0.82), false)
	Mats.box(n, Vector3(0.11, 0.09, 0.05), Vector3(0, 0.06, 0), Color.WHITE, false)
	Mats.box(n, Vector3(0.12, 0.1, 0.008), Vector3(0, 0.06, 0.03), Color(0.8, 0.8, 0.82), false)


func _peanut_bowl(pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	Mats.cylinder(n, 0.07, 0.04, Vector3(0, 0.02, 0), Color(0.95, 0.95, 0.9), false, 0.09)
	for i in 6:
		var a := i * 1.1
		Mats.sphere(n, 0.018, Vector3(cos(a) * 0.035, 0.045, sin(a) * 0.035), Color(0.75, 0.45, 0.25), false, Vector3(1.4, 1, 1))


# =================================================================== área de trabalho (atrás do jogador)

func _build_back_area() -> void:
	var x0 := -3.95
	var x1 := 2.75
	var w := x1 - x0
	var cx := (x0 + x1) / 2.0
	var z := -2.27
	var body := _solid(Vector3(w, BACK_TOP, 0.66), Vector3(cx, BACK_TOP / 2.0, z))
	var front := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(w, BACK_TOP, 0.66)
	front.mesh = fm
	front.material_override = Mats.toon(_wood_dark)
	body.add_child(front)
	# portinhas do armário
	for i in int(w / 0.6):
		Mats.box(self, Vector3(0.52, 0.7, 0.02), Vector3(x0 + 0.33 + i * 0.6, 0.45, z + 0.335), _wood, false)
		Mats.sphere(self, 0.018, Vector3(x0 + 0.53 + i * 0.6, 0.6, z + 0.35), Color(0.85, 0.7, 0.3), false)
	Mats.box(self, Vector3(w + 0.04, 0.05, 0.7), Vector3(cx, BACK_TOP + 0.025, z), Color(0.22, 0.24, 0.26))
	var top := BACK_TOP + 0.05
	# pia
	sink = TrashBin.create()
	sink.position = Vector3(-3.35, top, z + 0.05)
	add_child(sink)
	# copos
	for gx in [-2.35, 1.95]:
		var g := GlassStack.create()
		g.position = Vector3(gx, top, z + 0.12)
		add_child(g)
		glass_stacks.append(g)
	# lugares das jarras preparadas na hora
	for i in 6:
		_add_slot(self, "bancada", i, Vector3(-0.75 + i * 0.42, top, z + 0.1))
	# decoração da bancada: liquidificador, tábua com limões, caixa registradora
	_blender(Vector3(-1.72, top, z - 0.05))
	_lime_board(Vector3(-1.2, top, z + 0.05))
	cash_register = CashRegister.create()
	cash_register.position = Vector3(2.42, top, z - 0.05)
	add_child(cash_register)
	# prateleiras na parede do fundo
	for i in 2:
		var y := 1.42 + i * 0.45
		Mats.box(self, Vector3(4.6, 0.04, 0.26), Vector3(-1.2, y, -2.47), _wood)
		for bx in [-3.4, 1.0]:
			Mats.box(self, Vector3(0.03, 0.12, 0.2), Vector3(bx, y - 0.07, -2.5), _wood_dark, false)
	# lugares das garrafas na prateleira de baixo (os primeiros recebem as bebidas)
	for i in 8:
		var px := -2.2 + i * 0.55 if i < 6 else -2.2 - (i - 5) * 0.55
		_add_slot(self, "prateleira", i, Vector3(px, 1.44, -2.45))
	# garrafas decorativas na prateleira de cima
	var deco := [Color(0.5, 0.3, 0.1), Color(0.2, 0.45, 0.2), Color(0.85, 0.85, 0.9), Color(0.6, 0.15, 0.1),
		Color(0.9, 0.6, 0.1), Color(0.3, 0.2, 0.5)]
	for i in 14:
		var px := -3.2 + i * 0.32
		var py := 1.44 if i % 2 == 0 else 1.89
		if py < 1.5:
			continue
		_deco_bottle(Vector3(px + randf_range(-0.05, 0.05), py, -2.48), deco[i % deco.size()])
	_radio(Vector3(0.6, 1.91, -2.45))
	_trophy(Vector3(-2.1, 1.91, -2.45))


func _add_slot(parent: Node3D, area: String, index: int, pos: Vector3) -> BottleSlot:
	var area_ids := {"bancada": "counter", "prateleira": "shelf", "geladeira": "fridge"}
	var slot := BottleSlot.create(StringName("%s_%d" % [area_ids[area], index]), area)
	slot.position = pos
	parent.add_child(slot)
	bottle_slots[slot.id] = slot
	return slot


## Cada bebida vai pro lugar salvo (arrumação do jogador) ou, se não tiver, pro primeiro
## lugar livre do móvel de origem dela.
func _place_bottles() -> void:
	var pending: Array[BeverageData] = []
	for bev in BeverageDatabase.drinks():
		var d := BottleDispenser.create(bev)
		dispensers[bev.id] = d
		var saved: BottleSlot = bottle_slots.get(BarProgress.slot_of(bev.id))
		if saved and saved.occupant == null:
			saved.place(d)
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


func _deco_bottle(pos: Vector3, c: Color) -> void:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	var h := randf_range(0.22, 0.32)
	n.add_child(_glass_cyl(0.045, h, Vector3(0, h / 2.0, 0), c))
	n.add_child(_glass_cyl(0.017, 0.09, Vector3(0, h + 0.045, 0), c))
	Mats.box(n, Vector3(0.07, 0.07, 0.005), Vector3(0, h * 0.45, 0.046), Color(0.95, 0.92, 0.8), false)


func _glass_cyl(r: float, h: float, pos: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 12
	mi.mesh = m
	mi.position = pos
	mi.material_override = Mats.glass(c, 0.8)
	return mi


func _blender(pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	Mats.box(n, Vector3(0.16, 0.12, 0.16), Vector3(0, 0.06, 0), Color(0.9, 0.9, 0.92))
	var cup := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.075
	m.bottom_radius = 0.055
	m.height = 0.22
	cup.mesh = m
	cup.position.y = 0.23
	cup.material_override = Mats.glass(Color(1.0, 0.7, 0.85), 0.4)
	n.add_child(cup)
	Mats.cylinder(n, 0.08, 0.03, Vector3(0, 0.355, 0), Color(0.2, 0.2, 0.22), false)


func _lime_board(pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	Mats.box(n, Vector3(0.36, 0.025, 0.22), Vector3(0, 0.012, 0), Color(0.75, 0.55, 0.35))
	for i in 5:
		Mats.sphere(n, 0.03, Vector3(-0.12 + i * 0.06, 0.045, sin(i * 2.0) * 0.05), Color(0.4, 0.78, 0.15), false, Vector3(1.2, 1, 1))
	var knife := Mats.box(n, Vector3(0.18, 0.006, 0.025), Vector3(0.05, 0.03, 0.08), Color(0.8, 0.8, 0.85), false)
	knife.rotation_degrees.y = 20


func _radio(pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	Mats.box(n, Vector3(0.32, 0.18, 0.12), Vector3(0, 0.09, 0), Color(0.55, 0.35, 0.2))
	Mats.cylinder(n, 0.055, 0.01, Vector3(-0.07, 0.09, 0.062), Color(0.2, 0.15, 0.12), false).rotation_degrees.x = 90
	Mats.box(n, Vector3(0.1, 0.05, 0.01), Vector3(0.08, 0.12, 0.062), Color(1.0, 0.85, 0.5), false)
	var antenna := Mats.cylinder(n, 0.005, 0.3, Vector3(0.1, 0.32, 0), Color(0.8, 0.8, 0.85), false)
	antenna.rotation_degrees.z = -25


func _trophy(pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	Mats.box(n, Vector3(0.12, 0.05, 0.12), Vector3(0, 0.025, 0), Color(0.3, 0.2, 0.12))
	Mats.cylinder(n, 0.015, 0.1, Vector3(0, 0.1, 0), Color(1.0, 0.8, 0.2), false)
	Mats.cylinder(n, 0.07, 0.1, Vector3(0, 0.2, 0), Color(1.0, 0.8, 0.2), true, 0.09)


# =================================================================== geladeira

func _build_fridge() -> void:
	var f := Node3D.new()
	f.name = "Fridge"
	f.position = Vector3(3.35, 0, -2.25)
	add_child(f)
	var w := 1.1
	var h := 2.0
	var d := 0.7
	var red: Color = loc.fridge
	# carcaça (aberta na frente) + colisão
	_solid(Vector3(w, h, 0.25), Vector3(3.35, h / 2.0, -2.475))
	_solid(Vector3(w, h, 0.25), Vector3(3.35, h / 2.0, -1.85), PLAYER_BLOCK_LAYER)
	# cervejeira modelada no Blender (tools/blender/model_props.py): porta de vidro,
	# prateleiras aramadas, caixa de luz no topo e LED por dentro
	var chrome := Mats.toon(Color(0.84, 0.85, 0.9), true, 0.25)
	var model := ModelLib.add(f, PROP_MODELS + "cervejeira.glb", {
		"body": Mats.toon(red, true, 0.5), "header": Mats.toon(red.lightened(0.08), true, 0.5),
		"inner": Mats.toon(Color(0.85, 0.92, 1.0), false, 0.4, 0.35), "shelf": Mats.toon(Color(0.78, 0.8, 0.85), false, 0.3),
		"frame": chrome, "glass": Mats.glass(Color(0.8, 0.95, 1.0), 0.14),
		"led": Mats.toon(Color(0.75, 0.92, 1.0), false, 0.5, 3.0), "vent": Mats.toon(red.darkened(0.45), false, 0.6),
		"feet": Mats.toon(Color(0.12, 0.12, 0.13), false, 0.8)})
	model.get_node("Glass").set_meta("no_highlight", true)
	Mats.label3d(f, loc.fridge_label, Vector3(0, h + 0.16, 0.345), 70, UiTheme.PAPER, 10).pixel_size = 0.0022
	var shelves := [0.6, 1.02, 1.44]
	# luz interna
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.6, 0.1)
	light.light_color = Color(0.75, 0.9, 1.0)
	light.light_energy = 0.8
	light.omni_range = 1.4
	f.add_child(light)
	_omni(light)
	# lugares das bebidas geladas: prateleira do meio, depois a de cima
	for i in 6:
		var sy: float = shelves[1] if i < 3 else shelves[2]
		_add_slot(f, "geladeira", i, Vector3(-0.33 + (i % 3) * 0.33, sy + 0.01, 0.12))
	# estoque decorativo na prateleira de baixo
	var stock_x := -0.33
	for bev in BeverageDatabase.drinks():
		if bev.station == &"fridge" and stock_x < 0.4:
			for k in 2:
				var deco := BeverageModels.build_container(bev, false)
				deco.position = Vector3(stock_x - 0.06 + k * 0.12, shelves[0] + 0.01, -0.05 - k * 0.05)
				f.add_child(deco)
			stock_x += 0.33


# =================================================================== cardápio de giz

func _build_menu_board() -> void:
	var n := Node3D.new()
	n.position = Vector3(-1.2, 2.55, -2.56)
	add_child(n)
	Mats.box(n, Vector3(3.2, 0.95, 0.04), Vector3.ZERO, _wood_dark)
	Mats.box(n, Vector3(3.05, 0.82, 0.02), Vector3(0, 0, 0.02), UiTheme.CHALK, false)
	Mats.label3d(n, "CARDÁPIO", Vector3(0, 0.31, 0.035), 64, UiTheme.MUSTARD, 0).pixel_size = 0.0018
	var i := 0
	for bev in BeverageDatabase.all():
		var col := i % 4
		var row := i / 4
		var pos := Vector3(-1.42 + col * 0.76, 0.15 - row * 0.15, 0.035)
		var sym := MeshInstance3D.new()
		sym.mesh = Mats.flat_polygon_mesh(SymbolShapes.polygon(bev.symbol), 0.05)
		sym.material_override = Mats.unshaded(bev.color if bev.color.get_luminance() < 0.85 else Color(0.7, 0.85, 1.0))
		sym.position = pos
		n.add_child(sym)
		var l := Mats.label3d(n, "%s  %s  R$%d" % [bev.letter, bev.display_name, BarProgress.price_of(bev)], pos + Vector3(0.08, 0, 0), 34, Color(0.95, 0.95, 0.9) if not bev.is_food() else Color(1.0, 0.8, 0.5), 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.pixel_size = 0.0013
		i += 1


# =================================================================== salão

const TABLE_SPOTS := [Vector3(-4.6, 0, 2.3), Vector3(-1.7, 0, 4.7), Vector3(5.0, 0, 2.5), Vector3(5.0, 0, 4.6)]


func _build_customer_area() -> void:
	match shape:
		Shape.ROOFTOP: # terraço: mesas altas, sofá, DJ e floreiras
			_table_r = 0.36
			for p: Vector3 in [Vector3(-4.3, 0, 1.9), TABLE_SPOTS[1], TABLE_SPOTS[2], TABLE_SPOTS[3]]:
				_bistro_table(p)
			_dj_booth(ROOF_DJ)
			_model("lounge_sofa", {"frame": Mats.toon(Color(0.9, 0.88, 0.84), true, 0.7),
				"cushion": Mats.toon(Color(0.2, 0.55, 0.62), true, 0.9), "pillow": Mats.toon(loc.stool, true, 0.9)},
				ROOF_SOFA, 90.0)
			_solid(Vector3(0.8, 0.8, 2.1), ROOF_SOFA + Vector3(0, 0.4, 0), PLAYER_BLOCK_LAYER)
			var planter := {"box": Mats.toon(Color(0.3, 0.3, 0.34), true, 0.8), "plant": Mats.toon(Color(0.25, 0.58, 0.28), true, 0.9)}
			_model("planter", planter, Vector3(5.5, 0, -1.6), 90.0)
			_model("planter", planter, Vector3(-5.5, 0, -0.8), 90.0)
			_model("planter", planter, Vector3(5.1, 0, 5.82), 0.0)
		Shape.PRAIA: # beach club: guarda-sol, espreguiçadeiras e pranchas
			var umbrellas := [Color(1.0, 0.45, 0.3), Color(0.15, 0.6, 0.7), Color(1.0, 0.8, 0.2), Color(0.95, 0.35, 0.55)]
			for i in TABLE_SPOTS.size():
				_parasol_table(TABLE_SPOTS[i], umbrellas[i])
			_lounge_chair(Vector3(-4.5, 0, 4.2), Color(0.15, 0.6, 0.7))
			_lounge_chair(Vector3(-4.5, 0, 5.3), Color(1.0, 0.45, 0.3))
			_surfboards(Vector3(-5.82, 0, 3.4))
			_cooler(Vector3(5.2, 0, -1.6))
			_coconuts(Vector3(-5.3, 0, -0.8))
		_: # boteco: mesa de bar de metal, sinuca e engradado
			_bar_table(TABLE_SPOTS[0], Color(1.0, 0.82, 0.1))
			_bar_table(TABLE_SPOTS[1], Color(0.9, 0.15, 0.15))
			_bar_table(TABLE_SPOTS[2], Color(1.0, 0.82, 0.1))
			_bar_table(TABLE_SPOTS[3], Color(0.9, 0.15, 0.15))
			_pool_table(Vector3(-4.3, 0, 4.6))
			_crates(Vector3(5.2, 0, -1.6))
			_crates(Vector3(-5.3, 0, -0.8))


## Mesa de bar dobrável de metal com cadeiras (modelos do Blender), garrafa e copos.
func _bar_table(pos: Vector3, c: Color) -> void:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	var metal := Mats.toon(c, true, 0.4)
	var dark := Mats.toon(c.darkened(0.25), true, 0.4)
	var rubber := Mats.toon(Color(0.1, 0.1, 0.1), false, 0.9)
	ModelLib.add(n, PROP_MODELS + "bar_table.glb", {"top": metal, "frame": dark, "feet": rubber})
	for k in 4:
		var a := k * TAU / 4.0
		# sem cadeira do lado da parede (não cabe)
		if absf(pos.x) > 4.0 and signf(cos(a)) == signf(pos.x) and absf(cos(a)) > 0.5:
			continue
		ModelLib.add(n, PROP_MODELS + "bar_chair.glb", {"seat": metal, "slat": metal, "frame": dark, "feet": rubber},
			Vector3(cos(a), 0, sin(a)) * 0.72, PI / 2.0 - a + (k - 1.5) * 0.12)
	var top := 0.752
	var beer := BeverageModels.build_container(BeverageDatabase.get_beverage(&"cerveja"))
	beer.scale = Vector3.ONE * 1.6
	beer.position = Vector3(0.05, top, 0)
	n.add_child(beer)
	for k in 2:
		var g := BeverageModels.build_glass(BeverageDatabase.get_beverage(&"cerveja"))
		g.scale = Vector3.ONE * 1.3
		g.position = Vector3(-0.18 + k * 0.36, top, 0.16)
		n.add_child(g)
	_peanut_bowl_on(n, Vector3(-0.13, top, -0.18))
	_solid(Vector3(0.9, 0.75, 0.9), pos + Vector3(0, 0.375, 0), PLAYER_BLOCK_LAYER)
	_table_tops.append(pos + Vector3(0, top, 0))


## Mesa alta do rooftop com dois drinques esquecidos em cima.
func _bistro_table(pos: Vector3) -> void:
	_model("bistro_table", {"top": Mats.toon(Color(0.2, 0.2, 0.23), true, 0.3), "base": Mats.toon(Color(0.75, 0.76, 0.8), true, 0.3)}, pos)
	var drinks := BeverageDatabase.drinks()
	for k in 2:
		var g := BeverageModels.build_glass(drinks[(int(absf(pos.x * 3.0 + pos.z)) + k * 3) % drinks.size()])
		g.scale = Vector3.ONE * 1.3
		g.position = pos + Vector3(-0.12 + k * 0.24, 1.08, 0.05 - k * 0.12)
		add_child(g)
	_solid(Vector3(0.7, 1.1, 0.7), pos + Vector3(0, 0.55, 0), PLAYER_BLOCK_LAYER)
	_table_tops.append(pos + Vector3(0, 1.08, 0))


## Cabine do DJ (rooftop): frente de LED e discos girando. As luzes dela são as da balada.
func _dj_booth(pos: Vector3) -> void:
	var led := Mats.toon(Color(0.3, 0.9, 1.0), false, 0.5, 3.0).duplicate() as StandardMaterial3D
	_party_mats.append(led)
	var black := Mats.toon(Color(0.1, 0.1, 0.12), true, 0.6)
	_model("dj_booth", {"booth": Mats.toon(Color(0.14, 0.13, 0.18), true, 0.5), "deck": black, "led": led,
		"steel": Mats.toon(Color(0.7, 0.72, 0.76), true, 0.3), "speaker": black, "cone": Mats.toon(Color(0.32, 0.32, 0.36), true, 0.4)},
		pos, 180.0)
	for sx: float in [-0.48, 0.48]:
		var sp := Spinner.new()
		sp.position = pos + Vector3(sx, 1.1, 0)
		sp.speed = 3.5
		add_child(sp)
		Mats.cylinder(sp, 0.16, 0.012, Vector3.ZERO, Color(0.05, 0.05, 0.06), false)
		Mats.cylinder(sp, 0.055, 0.014, Vector3.ZERO, loc.stool, false)
		Mats.box(sp, Vector3(0.02, 0.016, 0.1), Vector3(0, 0, 0.09), Color(0.9, 0.9, 0.9), false)
		spinners.append(sp)
	_solid(Vector3(3.0, 1.2, 0.9), pos + Vector3(0, 0.6, 0), PLAYER_BLOCK_LAYER)
	var l := OmniLight3D.new()
	l.position = pos + Vector3(0, 2.2, -0.8)
	l.light_color = Color(0.5, 0.6, 1.0)
	l.light_energy = 0.9
	l.omni_range = 4.5
	add_child(l)
	_party_light(l)
	_omni(l)


## Registra uma luz que a luz de balada pinta (guarda a cor e a força normais).
func _party_light(l: Light3D) -> void:
	if shape != Shape.ROOFTOP:
		return
	l.set_meta("base_color", l.light_color)
	l.set_meta("base_energy", l.light_energy)
	_party_lights.append(l)





func _parasol_table(pos: Vector3, c: Color) -> void:
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	Mats.cylinder(n, 0.45, 0.04, Vector3(0, 0.72, 0), Color(0.97, 0.97, 0.94))
	Mats.cylinder(n, 0.05, 0.7, Vector3(0, 0.35, 0), Color(0.9, 0.9, 0.88), false, 0.04)
	# guarda-sol listrado: dois cones sobrepostos
	Mats.cylinder(n, 0.03, 2.3, Vector3(0, 1.15, 0), Color(0.85, 0.78, 0.6), false)
	Mats.cylinder(n, 1.15, 0.36, Vector3(0, 2.2, 0), c, true, 0.03)
	Mats.cylinder(n, 0.6, 0.2, Vector3(0, 2.29, 0), Color(0.98, 0.98, 0.95), false, 0.03)
	for k in 3:
		var a := k * TAU / 3.0 + 0.4
		var wood := Mats.toon(Color(0.85, 0.7, 0.45), true, 0.7)
		ModelLib.add(n, PROP_MODELS + "bar_chair.glb", {"seat": wood, "slat": Mats.toon(c, true, 0.7), "frame": wood,
			"feet": Mats.toon(Color(0.3, 0.22, 0.14), false, 0.9)}, Vector3(cos(a), 0, sin(a)) * 0.85, PI / 2.0 - a)
	# coco com canudinho
	Mats.sphere(n, 0.08, Vector3(0.12, 0.82, 0.05), Color(0.45, 0.6, 0.2))
	Mats.cylinder(n, 0.006, 0.16, Vector3(0.12, 0.92, 0.05), Color(1.0, 0.4, 0.5), false).rotation_degrees.z = 15
	_solid(Vector3(1.0, 0.75, 1.0), pos + Vector3(0, 0.375, 0), PLAYER_BLOCK_LAYER)
	_table_tops.append(pos + Vector3(0, 0.74, 0))


func _lounge_chair(pos: Vector3, c: Color) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = 90
	add_child(n)
	Mats.box(n, Vector3(1.3, 0.05, 0.55), Vector3(0, 0.3, 0), Color(0.95, 0.95, 0.92))
	Mats.box(n, Vector3(1.0, 0.06, 0.5), Vector3(-0.15, 0.35, 0), c)
	var back := Mats.box(n, Vector3(0.55, 0.06, 0.5), Vector3(0.6, 0.55, 0), c)
	back.rotation_degrees.z = 40
	for sx in [-0.55, 0.5]:
		for sz in [-0.22, 0.22]:
			Mats.box(n, Vector3(0.04, 0.3, 0.04), Vector3(sx, 0.15, sz), Color(0.95, 0.95, 0.92), false)


func _surfboards(pos: Vector3) -> void:
	var colors := [Color(1.0, 0.45, 0.3), Color(0.2, 0.7, 0.85), Color(1.0, 0.85, 0.25)]
	for i in colors.size():
		var b := Mats.sphere(self, 0.9, pos + Vector3(0.08, 0.95, i * 0.5), colors[i], true, Vector3(0.06, 1.0, 0.27))
		b.rotation_degrees.z = -8
		Mats.box(self, Vector3(0.02, 1.4, 0.04), pos + Vector3(0.14, 0.95, i * 0.5), Color(1, 1, 1), false).rotation_degrees.z = -8


func _cooler(pos: Vector3) -> void:
	Mats.box(self, Vector3(0.7, 0.45, 0.45), pos + Vector3(0, 0.225, 0), Color(0.95, 0.95, 0.95))
	Mats.box(self, Vector3(0.72, 0.08, 0.47), pos + Vector3(0, 0.48, 0), Color(0.15, 0.45, 0.85))
	Mats.box(self, Vector3(0.3, 0.04, 0.06), pos + Vector3(0, 0.54, 0), Color(0.95, 0.95, 0.95), false)


func _coconuts(pos: Vector3) -> void:
	for i in 6:
		var a := i * 1.3
		var r := 0.0 if i == 5 else 0.18
		Mats.sphere(self, 0.12, pos + Vector3(cos(a) * r, 0.12 + (0.18 if i == 5 else 0.0), sin(a) * r), Color(0.4, 0.55, 0.18))


func _peanut_bowl_on(parent: Node3D, pos: Vector3) -> void:
	Mats.cylinder(parent, 0.09, 0.04, pos + Vector3(0, 0.02, 0), Color(0.95, 0.95, 0.9), false, 0.11)
	for i in 5:
		Mats.sphere(parent, 0.022, pos + Vector3(cos(i) * 0.04, 0.045, sin(i) * 0.04), Color(0.75, 0.45, 0.25), false)



## Sinuca de boteco (modelo do Blender): pano verde, caçapas, bolas armadas, taco
## e a luminária comprida pendurada em cima.
func _pool_table(pos: Vector3) -> void:
	var ball := func(c: Color) -> Material: return Mats.toon(c, false, 0.2)
	_prop("pool_table", {
		"wood": Mats.toon(_wood_dark, true, 0.5), "legs": Mats.toon(_wood_dark.darkened(0.15), true, 0.5),
		"cloth": Mats.toon(Color(0.1, 0.5, 0.25), false, 0.95), "pocket": Mats.toon(Color(0.05, 0.04, 0.04), false, 0.9),
		"diamond": Mats.toon(Color(0.95, 0.92, 0.8), false, 0.3),
		"ball_white": ball.call(Color(0.98, 0.97, 0.92)), "ball_yellow": ball.call(Color(1.0, 0.8, 0.1)),
		"ball_blue": ball.call(Color(0.1, 0.25, 0.8)), "ball_red": ball.call(Color(0.85, 0.1, 0.1)),
		"ball_purple": ball.call(Color(0.5, 0.15, 0.6)), "ball_orange": ball.call(Color(1.0, 0.5, 0.1)),
		"ball_green": ball.call(Color(0.1, 0.55, 0.25)), "ball_maroon": ball.call(Color(0.5, 0.1, 0.1)),
		"ball_black": ball.call(Color(0.05, 0.05, 0.06)),
		"cue": Mats.toon(Color(0.9, 0.75, 0.5), false, 0.5), "cue_butt": Mats.toon(Color(0.25, 0.12, 0.06), false, 0.5),
		"chalk": Mats.toon(Color(0.2, 0.45, 0.9), false, 0.8)}, pos, 90.0)
	_prop("pool_lamp", {"shade": Mats.toon(Color(0.1, 0.42, 0.25), true, 0.4), "inner": Mats.toon(Color(1.0, 0.95, 0.8), false, 0.5, 0.8),
		"bulb": Mats.toon(Color(1.0, 0.92, 0.7), false, 0.5, 5.0), "chain": Mats.toon(Color(0.7, 0.7, 0.72), false, 0.3)},
		pos + Vector3(0, _ceil(pos.x, pos.z), 0), 90.0)
	var l := OmniLight3D.new()
	l.position = pos + Vector3(0, 1.85, 0)
	l.light_color = Color(1.0, 0.9, 0.65)
	l.light_energy = 1.1
	l.omni_range = 3.2
	add_child(l)
	_omni(l)
	_solid(Vector3(1.2, 0.9, 2.1), pos + Vector3(0, 0.45, 0), PLAYER_BLOCK_LAYER)


func _crates(pos: Vector3) -> void:
	for i in 3:
		var c := Node3D.new()
		c.position = pos + Vector3((i % 2) * 0.05, i * 0.3, 0)
		c.rotation_degrees.y = i * 7.0
		add_child(c)
		var col := Color(0.95, 0.75, 0.1) if i % 2 == 0 else Color(0.85, 0.15, 0.15)
		Mats.box(c, Vector3(0.6, 0.3, 0.42), Vector3(0, 0.15, 0), col)
		for k in 6:
			var b := Node3D.new()
			b.position = Vector3(-0.2 + (k % 3) * 0.2, 0.3, -0.1 + (k / 3) * 0.2)
			c.add_child(b)
			Mats.cylinder(b, 0.012, 0.08, Vector3(0, 0.03, 0), Color(0.35, 0.18, 0.06), false)


# =================================================================== decoração

func _build_decor() -> void:
	# letreiro do bar na parede da frente (o jogador vê enquanto atende)
	var sign := Node3D.new()
	sign.position = Vector3(-1.2, 2.45, _front_z())
	sign.rotation_degrees.y = 180
	add_child(sign)
	Mats.box(sign, Vector3(3.6, 0.9, 0.06), Vector3.ZERO, loc.sign_bg)
	var title := Mats.label3d(sign, String(loc.name).to_upper(), Vector3(0, 0.07, 0.04), 150, Color(1.0, 0.82, 0.3), 24)
	title.pixel_size = 0.0028 if String(loc.name).length() <= 15 else 0.0022
	title.modulate = loc.sign_fg
	var sub := Mats.label3d(sign, loc.subtitle, Vector3(0, -0.28, 0.04), 60, Color(1.0, 0.45, 0.6), 10)
	sub.pixel_size = 0.0022
	sub.modulate = loc.sign_sub
	var sign_light := OmniLight3D.new()
	sign_light.position = Vector3(-1.2, 2.4, _front_z() - 0.57)
	if _open_air():
		_hang(Vector3(-1.2, 2.9, _front_z()), 3.0)
	sign_light.light_color = Color(1.0, 0.6, 0.4)
	sign_light.light_energy = 0.8
	sign_light.omni_range = 2.5
	add_child(sign_light)
	_omni(sign_light)

	# TV no suporte passando o jogo: de tubo no começo, telão depois da reforma
	if BarProgress.level(&"tv") > 0:
		_tv(_on_side(Vector3(5.5, 2.3, 1.4)), -115, Vector2(1.5, 0.86), false)
		_tv(_on_side(Vector3(-5.5, 2.3, 0.3)), 115, Vector2(1.2, 0.7), false)
	else:
		# a de tubo é funda: fica um palmo para dentro, em cima do suporte
		_tv(_on_side(Vector3(5.5, 2.35, 1.4)) - Vector3(0.3, 0, 0), -115, Vector2(0.5, 0.38), true)

	# cartazes (o texto muda conforme o ponto)
	var posters: Array = loc.posters
	var spots := [
		[Vector3(-5.97, 1.9, 1.6), 90], [Vector3(-5.97, 1.85, 3.6), 90], [Vector3(5.97, 1.9, 3.6), -90],
		[Vector3(1.3, 1.95, _front_z()), 180], [Vector3(-3.97, 1.95, -1.4), 90],
	]
	for i in mini(posters.size(), spots.size()):
		_poster(_on_side(spots[i][0]), spots[i][1], posters[i][0], posters[i][1], posters[i][2])
	_calendar(Vector3(3.93, 1.75, -1.1), -90)
	_wall_clock(Vector3(3.93, 2.5, -0.9), -90)
	_bead_curtain(Vector3(-3.97, 0, -1.0))

	match shape:
		Shape.ROOFTOP:
			# pendentes sobre as mesas e os canhões de luz da balada nas vigas
			for p: Vector3 in [Vector3(-4.3, 2.45, 1.9), Vector3(-1.7, 2.45, 4.7), Vector3(5.0, 2.45, 2.5), Vector3(5.0, 2.45, 4.6)]:
				_pendant(p)
			var cols := [Color(1.0, 0.3, 0.7), Color(0.3, 0.85, 1.0), Color(0.3, 0.85, 1.0), Color(1.0, 0.3, 0.7)]
			var spots_xz := [Vector2(-3.0, 3.25), Vector2(3.0, 3.25), Vector2(-3.0, 5.9), Vector2(3.0, 5.9)]
			for i in 4:
				var q := Vector3(spots_xz[i].x, 3.08, spots_xz[i].y)
				Mats.cylinder(self, 0.09, 0.2, q, Color(0.12, 0.12, 0.14), true, 0.06)
				var lens := Mats.toon(cols[i], false, 0.5, 4.0).duplicate() as StandardMaterial3D
				_party_mats.append(lens)
				Mats.cylinder(self, 0.085, 0.02, q - Vector3(0, 0.11, 0), cols[i], false).material_override = lens
				var pl := OmniLight3D.new()
				pl.position = q - Vector3(0, 0.5, 0)
				pl.light_color = cols[i]
				pl.light_energy = 0.55
				pl.omni_range = 5.0
				add_child(pl)
				_party_light(pl)
				_omni(pl)
		Shape.PRAIA:
			_pennant_flags([Color(0.15, 0.6, 0.7), Color(1.0, 0.98, 0.9), Color(1.0, 0.8, 0.2), Color(1.0, 0.45, 0.3)])
			_life_ring(_on_side(Vector3(5.96, 2.3, 4.9)), -90)
			for p in [Vector3(-5.5, 0, 5.8), Vector3(1.8, 0, 5.9), Vector3(5.5, 0, 5.8)]:
				_tiki_torch(p)
		_:
			_pennant(Vector3(-5.96, 2.5, 2.6), 90)
			_halloween_decor()

	# ventiladores de teto
	for p in [Vector3(-2.5, 3.2, 3.2), Vector3(2.0, 3.2, 3.6)]:
		_fan(p)


func _pennant_flags(colors: Array) -> void:
	# bandeirinhas atravessando o teto
	for line in 4:
		var z := 0.8 + line * 1.4
		_bunting(Vector3(-5.8, 2.85, z), Vector3(5.8, 2.85, z + 0.3), colors)


## Decoração de Halloween do boteco: bandeirinhas laranja/preto/roxo, morcegos, abóboras e teias.
func _halloween_decor() -> void:
	_pennant_flags([Color(1.0, 0.5, 0.08), Color(0.08, 0.06, 0.1), Color(0.5, 0.2, 0.65)])
	# morcegos pendurados entre as fileiras de bandeirinhas (longe dos ventiladores)
	for b in [Vector3(-4.2, 2.6, 1.5), Vector3(-0.8, 2.5, 1.6), Vector3(3.3, 2.65, 1.5), Vector3(0.4, 2.55, 2.9),
			Vector3(4.4, 2.5, 3.0), Vector3(-4.6, 2.6, 4.3), Vector3(-1.0, 2.5, 4.4), Vector3(4.2, 2.6, 4.9)]:
		_bat(b)
	# abóboras acesas viradas para o jogador
	_jack_o_lantern(Vector3(-3.55, COUNTER_TOP + 0.04, 0.0), 0.13)
	_jack_o_lantern(Vector3(-3.15, COUNTER_TOP + 0.04, 0.1), 0.09)
	_jack_o_lantern(Vector3(1.9, 0.0, 5.75), 0.17)
	_jack_o_lantern(Vector3(-5.5, 0.0, 5.7), 0.15)
	# teias nos cantos do teto
	var top := ROOM_MAX.y - 0.02
	_cobweb(Vector3(ROOM_MIN.x + 0.02, top, ROOM_MAX.z - 0.02), Vector3.RIGHT, Vector3.DOWN)
	_cobweb(Vector3(ROOM_MIN.x + 0.02, top, ROOM_MAX.z - 0.02), Vector3.FORWARD, Vector3.DOWN)
	_cobweb(Vector3(ROOM_MAX.x - 0.02, top, ROOM_MAX.z - 0.02), Vector3.LEFT, Vector3.DOWN)
	_cobweb(Vector3(-3.93, top, ROOM_MIN.z + 0.02), Vector3.RIGHT, Vector3.DOWN)
	_cobweb(Vector3(3.93, top, ROOM_MIN.z + 0.02), Vector3.LEFT, Vector3.DOWN)


func _bat(pos: Vector3) -> void:
	var top := _ceil(pos.x, pos.z)
	Mats.cylinder(self, 0.004, top - pos.y, Vector3(pos.x, (top + pos.y) / 2.0, pos.z), Color(0.1, 0.1, 0.1), false)
	var bat := MeshInstance3D.new()
	# silhueta com y para baixo (flat_polygon_mesh inverte o y)
	bat.mesh = Mats.flat_polygon_mesh(PackedVector2Array([
		Vector2(0, -0.15), Vector2(0.1, -0.35), Vector2(0.15, -0.1), Vector2(0.5, -0.3), Vector2(1.0, -0.15),
		Vector2(0.85, 0.0), Vector2(0.7, 0.1), Vector2(0.55, 0.0), Vector2(0.4, 0.15), Vector2(0.25, 0.05),
		Vector2(0.12, 0.3), Vector2(0, 0.2), Vector2(-0.12, 0.3), Vector2(-0.25, 0.05), Vector2(-0.4, 0.15),
		Vector2(-0.55, 0.0), Vector2(-0.7, 0.1), Vector2(-0.85, 0.0), Vector2(-1.0, -0.15), Vector2(-0.5, -0.3),
		Vector2(-0.15, -0.1), Vector2(-0.1, -0.35)]), 0.2)
	bat.material_override = Mats.unshaded(Color(0.07, 0.05, 0.09))
	bat.position = pos
	bat.rotation.y = randf_range(-0.6, 0.6)
	bat.rotation.z = randf_range(-0.15, 0.15)
	add_child(bat)
	# olhinhos
	for side in [-1.0, 1.0]:
		var eye := Mats.sphere(bat, 0.008, Vector3(side * 0.018, 0.035, 0.006), Color(1.0, 0.8, 0.2), false)
		eye.material_override = Mats.unshaded(Color(1.0, 0.8, 0.2))


## Abóbora de Halloween com rosto aceso, virada para -z (o lado do jogador).
func _jack_o_lantern(pos: Vector3, r: float) -> void:
	var n := Node3D.new()
	n.position = pos + Vector3(0, r * 0.8, 0)
	n.rotation_degrees.y = randf_range(-15.0, 15.0)
	add_child(n)
	# gomos
	for i in 6:
		var a := i * TAU / 6.0
		Mats.sphere(n, r * 0.62, Vector3(cos(a) * r * 0.42, 0, sin(a) * r * 0.42), Color(1.0, 0.5, 0.1), true, Vector3(1, 1.25, 1))
	Mats.sphere(n, r * 0.75, Vector3.ZERO, Color(0.95, 0.45, 0.08), false, Vector3(1, 1.05, 1))
	Mats.cylinder(n, r * 0.09, r * 0.35, Vector3(0, r * 0.85, 0), Color(0.3, 0.4, 0.15), true, r * 0.06)
	# rosto recortado, brilhando por dentro
	var glow := Mats.unshaded(Color(1.0, 0.85, 0.25))
	var front := -r * 1.06
	var shapes := [
		[PackedVector2Array([Vector2(-1, 0.6), Vector2(1, 0.6), Vector2(0, -0.8)]), Vector3(-r * 0.32, r * 0.22, front)],
		[PackedVector2Array([Vector2(-1, 0.6), Vector2(1, 0.6), Vector2(0, -0.8)]), Vector3(r * 0.32, r * 0.22, front)],
		[PackedVector2Array([Vector2(-1, 0.6), Vector2(1, 0.6), Vector2(0, -0.6)]), Vector3(0, 0.0, front)],
		[PackedVector2Array([Vector2(-3, -0.3), Vector2(-2, 0.2), Vector2(-1, -0.2), Vector2(0, 0.3), Vector2(1, -0.2),
			Vector2(2, 0.2), Vector2(3, -0.3), Vector2(2, 0.9), Vector2(0, 1.2), Vector2(-2, 0.9)]), Vector3(0, -r * 0.3, front)],
	]
	for s in shapes:
		var f := MeshInstance3D.new()
		f.mesh = Mats.flat_polygon_mesh(s[0], r * 0.16)
		f.material_override = glow
		f.position = s[1]
		n.add_child(f)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 0, -r * 1.6)
	l.light_color = Color(1.0, 0.55, 0.15)
	l.light_energy = 0.5
	l.omni_range = 1.2
	n.add_child(l)
	_omni(l)


## Teia no canto: fios saindo do canto entre as direções u e v, com anéis ligando os fios.
func _cobweb(corner: Vector3, u: Vector3, v: Vector3) -> void:
	var color := Color(0.92, 0.92, 0.95)
	var strands := 5
	var length := 0.6
	var rings := [0.18, 0.33, 0.48]
	var dirs: Array[Vector3] = []
	for i in strands:
		var a := float(i) / (strands - 1) * PI / 2.0
		var d := (u * cos(a) + v * sin(a)).normalized()
		dirs.append(d)
		_strand(corner, corner + d * length, color)
	for rr: float in rings:
		for i in strands - 1:
			# anel levemente caído para o canto, como teia de verdade
			var mid := (dirs[i] + dirs[i + 1]).normalized() * rr * 0.9
			_strand(corner + dirs[i] * rr, corner + mid, color)
			_strand(corner + mid, corner + dirs[i + 1] * rr, color)


func _strand(a: Vector3, b: Vector3, color: Color) -> void:
	var dir := b - a
	var seg := Mats.cylinder(self, 0.003, a.distance_to(b), (a + b) / 2.0, color, false)
	seg.look_at_from_position((a + b) / 2.0, b, Vector3.UP if absf(dir.normalized().y) < 0.9 else Vector3.RIGHT)
	seg.rotate_object_local(Vector3.RIGHT, PI / 2.0)


## TV modelada no Blender (tools/blender/model_props.py): a de tubo com antena, botões e
## suporte de parede, ou o telão fino com braço. A imagem é um shader (jogo de futebol).
func _tv(pos: Vector3, yaw: float, screen_size: Vector2, crt: bool) -> void:
	var tv := Node3D.new()
	tv.position = pos
	tv.rotation_degrees.y = yaw
	add_child(tv)
	var dark := Mats.toon(Color(0.1, 0.1, 0.12), true, 0.4)
	var metal := Mats.toon(Color(0.25, 0.25, 0.28), true, 0.5)
	if crt:
		ModelLib.add(tv, PROP_MODELS + "tv_crt.glb", {"body": Mats.toon(Color(0.62, 0.5, 0.38), true, 0.6), "bezel": dark,
			"knob": Mats.toon(Color(0.88, 0.86, 0.8), true, 0.3), "grille": Mats.toon(Color(0.22, 0.18, 0.14), false, 0.8),
			"antenna": Mats.toon(Color(0.82, 0.83, 0.88), false, 0.3), "bracket": metal})
	else:
		ModelLib.add(tv, PROP_MODELS + "tv_flat.glb", {"frame": dark, "back": Mats.toon(Color(0.14, 0.14, 0.16), true, 0.6),
			"led": Mats.toon(Color(1.0, 0.2, 0.15), false, 0.5, 4.0), "logo": Mats.toon(Color(0.7, 0.7, 0.75), false, 0.3),
			"bracket": metal}, Vector3.ZERO, 0.0, Vector3.ONE * (screen_size.x / 1.5))
	var screen := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = screen_size
	screen.mesh = q
	screen.position.z = 0.003
	screen.material_override = BarShaders.material(BarShaders.TV, {"crt": 1.0 if crt else 0.0,
		"aspect": screen_size.x / screen_size.y})
	_tv_mats.append(screen.material_override)
	tv.add_child(screen)
	# a luz da tela no salão
	var l := OmniLight3D.new()
	l.position = Vector3(0, 0, 0.5)
	l.light_color = Color(0.6, 0.95, 0.65)
	l.light_energy = 0.35
	l.omni_range = 2.5
	tv.add_child(l)
	_omni(l)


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




func _pendant(pos: Vector3) -> void:
	_hang(pos, 0.0)
	Mats.cylinder(self, 0.16, 0.18, pos, Color(0.88, 0.52, 0.26), true, 0.05)
	var bulb := Mats.sphere(self, 0.045, pos - Vector3(0, 0.08, 0), Color(1.0, 0.85, 0.6), false)
	bulb.material_override = Mats.toon(Color(1.0, 0.85, 0.6), false, 0.5, 5.0)


func _life_ring(pos: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = yaw
	add_child(n)
	var ring := Mats.torus(n, 0.14, 0.26, Vector3.ZERO, Color(1.0, 0.35, 0.25), true)
	ring.rotation_degrees.x = 90
	for i in 4:
		var band := Mats.box(n, Vector3(0.06, 0.13, 0.13), Vector3(cos(i * PI / 2.0 + PI / 4.0) * 0.2, sin(i * PI / 2.0 + PI / 4.0) * 0.2, 0), Color(0.98, 0.98, 0.95), false)
		band.rotation.z = i * PI / 2.0 + PI / 4.0


func _tiki_torch(pos: Vector3) -> void:
	Mats.cylinder(self, 0.035, 1.6, pos + Vector3(0, 0.8, 0), Color(0.6, 0.45, 0.25))
	Mats.cylinder(self, 0.07, 0.18, pos + Vector3(0, 1.65, 0), Color(0.35, 0.25, 0.15), true, 0.09)
	var flame := Mats.sphere(self, 0.07, pos + Vector3(0, 1.8, 0), Color(1.0, 0.6, 0.2), false, Vector3(1, 1.6, 1))
	flame.material_override = Mats.toon(Color(1.0, 0.6, 0.2), false, 0.5, 6.0)
	var l := OmniLight3D.new()
	l.position = pos + Vector3(0, 1.9, -0.2)
	l.light_color = Color(1.0, 0.6, 0.3)
	l.light_energy = 0.6
	l.omni_range = 2.5
	add_child(l)
	_omni(l)


func _poster(pos: Vector3, yaw: float, text: String, bg: Color, fg: Color) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = yaw
	add_child(n)
	var lines := text.count("\n") + 1
	var h := 0.22 + lines * 0.16
	var board := Mats.box(n, Vector3(0.8, h, 0.02), Vector3.ZERO, bg)
	board.rotation_degrees.z = randf_range(-3.0, 3.0)
	var l := Mats.label3d(n, text, Vector3(0, 0, 0.015), 64, fg, 0)
	l.pixel_size = 0.0021
	l.rotation_degrees.z = board.rotation_degrees.z
	l.width = 340
	l.autowrap_mode = TextServer.AUTOWRAP_OFF


func _pennant(pos: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = yaw
	add_child(n)
	var tri := MeshInstance3D.new()
	tri.mesh = Mats.flat_polygon_mesh(PackedVector2Array([Vector2(-1, -0.45), Vector2(1, 0), Vector2(-1, 0.45)]), 0.45)
	tri.material_override = Mats.unshaded(Color(0.1, 0.1, 0.1))
	n.add_child(tri)
	var inner := MeshInstance3D.new()
	inner.mesh = Mats.flat_polygon_mesh(PackedVector2Array([Vector2(-0.9, -0.36), Vector2(0.8, 0), Vector2(-0.9, 0.36)]), 0.45)
	inner.material_override = Mats.unshaded(Color.WHITE)
	inner.position.z = 0.004
	n.add_child(inner)
	var l := Mats.label3d(n, "TIMÃO DA VILA", Vector3(-0.05, 0, 0.01), 40, Color(0.1, 0.1, 0.1), 0)
	l.pixel_size = 0.0018


func _calendar(pos: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = yaw
	add_child(n)
	Mats.box(n, Vector3(0.42, 0.6, 0.01), Vector3.ZERO, Color(0.98, 0.98, 0.95))
	Mats.box(n, Vector3(0.42, 0.22, 0.012), Vector3(0, 0.19, 0), Color(0.2, 0.6, 0.9), false)
	Mats.label3d(n, "MERCADINHO\nDA DONA ROSA", Vector3(0, 0.19, 0.01), 26, UiTheme.PAPER, 0).pixel_size = 0.0016
	Mats.label3d(n, "OUTUBRO", Vector3(0, 0.0, 0.01), 30, UiTheme.RED, 0).pixel_size = 0.0016
	for r in 3:
		for c in 6:
			Mats.box(n, Vector3(0.045, 0.035, 0.012), Vector3(-0.15 + c * 0.06, -0.08 - r * 0.06, 0), Color(0.85, 0.85, 0.82), false)


func _wall_clock(pos: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.name = "Clock"
	n.position = pos
	n.rotation_degrees.y = yaw
	add_child(n)
	var face := Mats.cylinder(n, 0.22, 0.04, Vector3.ZERO, Color(0.98, 0.97, 0.92))
	face.rotation_degrees.x = 90
	for i in 12:
		var a := i * TAU / 12.0
		Mats.box(n, Vector3(0.02, 0.04, 0.01), Vector3(sin(a) * 0.18, cos(a) * 0.18, 0.025), UiTheme.INK, false).rotation.z = -a
	clock_hand_h = Node3D.new()
	clock_hand_h.position.z = 0.03
	n.add_child(clock_hand_h)
	Mats.box(clock_hand_h, Vector3(0.022, 0.11, 0.008), Vector3(0, 0.05, 0), UiTheme.INK, false)
	clock_hand_m = Node3D.new()
	clock_hand_m.position.z = 0.035
	n.add_child(clock_hand_m)
	Mats.box(clock_hand_m, Vector3(0.014, 0.16, 0.008), Vector3(0, 0.075, 0), UiTheme.RED, false)


func set_clock(hours: float) -> void:
	if clock_hand_h:
		clock_hand_h.rotation.z = -fmod(hours, 12.0) / 12.0 * TAU
		clock_hand_m.rotation.z = -fmod(hours, 1.0) * TAU


func _bead_curtain(pos: Vector3) -> void:
	# cortina de miçanga da "cozinha" (porta falsa na divisória)
	var colors := [Color(0.95, 0.3, 0.3), Color(1.0, 0.8, 0.2), Color(0.2, 0.7, 0.4), Color(0.3, 0.5, 0.95)]
	Mats.box(self, Vector3(0.1, 2.1, 0.9), Vector3(pos.x + 0.02, 1.05, pos.z), Color(0.3, 0.12, 0.08), false)
	Mats.box(self, Vector3(0.12, 0.1, 1.05), Vector3(pos.x + 0.04, 2.15, pos.z), _wood_dark)
	for side in [-1.0, 1.0]:
		Mats.box(self, Vector3(0.12, 2.2, 0.08), Vector3(pos.x + 0.04, 1.1, pos.z + side * 0.49), _wood_dark)
	var sign := Mats.label3d(self, "COZINHA", Vector3(pos.x + 0.11, 2.15, pos.z), 40, UiTheme.MUSTARD, 6)
	sign.rotation_degrees.y = 90
	for i in 7:
		for k in 12:
			Mats.sphere(self, 0.018, Vector3(pos.x + 0.09, 2.0 - k * 0.16, pos.z - 0.36 + i * 0.12), colors[(i + k) % 4], false)


func _bunting(a: Vector3, b: Vector3, colors: Array) -> void:
	var count := 26
	for i in count:
		var t := (i + 0.5) / count
		var p := a.lerp(b, t)
		p.y -= sin(t * PI) * 0.35
		var flag := MeshInstance3D.new()
		flag.mesh = Mats.flat_polygon_mesh(PackedVector2Array([Vector2(-1, -0.2), Vector2(1, -0.2), Vector2(0, 1.2)]), 0.11)
		flag.material_override = Mats.unshaded(colors[i % colors.size()])
		flag.position = p
		flag.rotation.y = atan2(b.x - a.x, b.z - a.z) + PI / 2.0
		flag.rotation.z = randf_range(-0.12, 0.12)
		add_child(flag)
	_cord(a, b, 0.35, Color(0.9, 0.9, 0.85))


## Fio pendurado entre dois pontos, com barriga para baixo.
func _cord(a: Vector3, b: Vector3, sag: float, color: Color) -> void:
	var dir := b - a
	for i in 12:
		var t0 := float(i) / 12.0
		var t1 := float(i + 1) / 12.0
		var p0 := a.lerp(b, t0) - Vector3(0, sin(t0 * PI) * sag, 0)
		var p1 := a.lerp(b, t1) - Vector3(0, sin(t1 * PI) * sag, 0)
		var seg := Mats.cylinder(self, 0.006, p0.distance_to(p1), (p0 + p1) / 2.0, color, false)
		seg.look_at_from_position((p0 + p1) / 2.0, p1, Vector3.UP if absf(dir.normalized().y) < 0.9 else Vector3.RIGHT)
		seg.rotate_object_local(Vector3.RIGHT, PI / 2.0)


## Fio(s) do ponto até o teto. width > 0 → dois fios, nas pontas de algo dessa largura.
func _hang(pos: Vector3, width: float) -> void:
	var xs := [pos.x] if width <= 0.0 else [pos.x - width * 0.42, pos.x + width * 0.42]
	for x: float in xs:
		var top := _ceil(x, pos.z)
		if top - pos.y > 0.02:
			Mats.cylinder(self, 0.007, top - pos.y, Vector3(x, (top + pos.y) / 2.0, pos.z), Color(0.1, 0.1, 0.1), false)


# =================================================================== reformas

## Tudo que o caderninho compra e aparece no salão.
func _build_reforms() -> void:
	var luz := BarProgress.level(&"luz")
	if luz >= 1:
		# varal de lâmpadas atravessando o teto
		for line in 3:
			var z := 1.2 + line * 1.8
			var a := Vector3(-5.8, 2.98, z + 0.4)
			var b := Vector3(5.8, 2.98, z - 0.4)
			_cord(a, b, 0.22, Color(0.12, 0.12, 0.12))
			for i in 18:
				var t := (i + 0.5) / 18.0
				var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.22 + 0.05, 0)
				var bulb := Mats.sphere(self, 0.035, p, Color(1.0, 0.85, 0.55), false)
				bulb.material_override = Mats.toon([Color(1.0, 0.8, 0.45), Color(1.0, 0.6, 0.4), Color(1.0, 0.92, 0.7)][i % 3], false, 0.5, 5.0)
		for x in [-3.0, 3.0]:
			var l := OmniLight3D.new()
			l.position = Vector3(x, 2.6, 3.0)
			l.light_color = Color(1.0, 0.78, 0.5)
			l.light_energy = 0.6
			l.omni_range = 5.0
			add_child(l)
			_omni(l)
	if luz >= 2:
		# neon colorido contornando o salão
		var pink := Color(1.0, 0.3, 0.7)
		var cyan := Color(0.3, 0.9, 1.0)
		var tube_pink := Mats.box(self, Vector3(0.04, 0.04, 6.6), Vector3(-5.95, 3.0, 2.9), pink, false)
		tube_pink.material_override = Mats.toon(pink, false, 0.5, 4.0)
		var tube_cyan := Mats.box(self, Vector3(0.04, 0.04, 6.6), Vector3(5.95, 3.0, 2.9), cyan, false)
		tube_cyan.material_override = Mats.toon(cyan, false, 0.5, 4.0)
		var tube_front := Mats.box(self, Vector3(7.8, 0.04, 0.04), Vector3(-2.1, 3.0, _front_z() - 0.02), pink, false)
		tube_front.material_override = Mats.toon(pink, false, 0.5, 4.0)
		for pair in [[Vector3(-5.5, 2.8, 3.0), pink], [Vector3(5.5, 2.8, 3.0), cyan]]:
			var l := OmniLight3D.new()
			l.position = pair[0]
			l.light_color = pair[1]
			l.light_energy = 0.7
			l.omni_range = 4.0
			add_child(l)
			_omni(l)
	var deco := BarProgress.level(&"decoracao")
	if deco >= 1:
		var plants := [Vector3(-5.55, 0, 5.75), Vector3(5.55, 0, 5.75), Vector3(5.55, 0, 0.3)]
		if shape == Shape.ROOFTOP:
			plants = [Vector3(-5.5, 0, 1.3), Vector3(3.9, 0, 5.8), Vector3(5.5, 0, 0.3)]
		for p: Vector3 in plants:
			_plant(p)
		if shape == Shape.ROOFTOP:
			_frame(Vector3(-5.78, 2.0, 6.0), 90)
			_frame(Vector3(5.78, 2.0, 6.0), -90)
		elif shape == Shape.PRAIA:
			# sem parede: os quadros vão nos troncos que sobram livres
			_frame(Vector3(-5.86, 2.0, 4.95), 90)
			_frame(Vector3(5.86, 2.0, 2.65), -90)
		else:
			for z in [4.7, 5.5]:
				_frame(Vector3(-5.97, 2.0, z), 90)
			_frame(Vector3(5.97, 2.0, 5.3), -90)
	if deco >= 2:
		_jukebox(Vector3(0.5, 0, _front_z() - 0.27))
	if BarProgress.level(&"neon") >= 1:
		var neon := Node3D.new()
		neon.position = Vector3(4.9, 2.2, _front_z() - 0.01)
		if _open_air():
			_hang(Vector3(4.9, 2.41, _front_z()), 1.0)
		neon.rotation_degrees.y = 180
		add_child(neon)
		Mats.box(neon, Vector3(1.2, 0.42, 0.03), Vector3.ZERO, Color(0.06, 0.05, 0.08))
		var txt := Mats.label3d(neon, "ABERTO", Vector3(0, 0, 0.025), 110, Color(1.0, 0.35, 0.35), 18)
		txt.pixel_size = 0.0022
		txt.modulate = Color(2.0, 0.5, 0.5)
		var l := OmniLight3D.new()
		l.position = Vector3(4.9, 2.2, ROOM_MAX.z - 0.5)
		l.light_color = Color(1.0, 0.3, 0.3)
		l.light_energy = 0.6
		l.omni_range = 2.2
		add_child(l)
		_omni(l)
	if BarProgress.level(&"mobilia") >= 1:
		for top in _table_tops:
			var k := _table_r / 0.5
			Mats.cylinder(self, _table_r, 0.012, top + Vector3(0, 0.006, 0), Color(0.95, 0.95, 0.92), false)
			Mats.cylinder(self, _table_r * 0.72, 0.014, top + Vector3(0, 0.008, 0), UiTheme.RED.darkened(0.1), false)
			Mats.cylinder(self, 0.025, 0.08, top + Vector3(-0.3 * k, 0.05, -0.25 * k), Color(1.0, 0.97, 0.9), false)
			var flame := Mats.sphere(self, 0.014, top + Vector3(-0.3 * k, 0.105, -0.25 * k), Color(1.0, 0.7, 0.3), false, Vector3(1, 1.7, 1))
			flame.material_override = Mats.toon(Color(1.0, 0.7, 0.3), false, 0.5, 6.0)


func _plant(pos: Vector3) -> void:
	Mats.cylinder(self, 0.2, 0.4, pos + Vector3(0, 0.2, 0), Color(0.75, 0.38, 0.22), true, 0.24)
	var greens := [Color(0.2, 0.55, 0.25), Color(0.28, 0.65, 0.3), Color(0.15, 0.45, 0.2)]
	for i in 6:
		var a := i * TAU / 6.0
		var leaf := Mats.sphere(self, 0.16, pos + Vector3(cos(a) * 0.14, 0.62 + (i % 2) * 0.2, sin(a) * 0.14), greens[i % 3], true, Vector3(0.7, 1.4, 0.7))
		leaf.rotation = Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5)
	Mats.sphere(self, 0.18, pos + Vector3(0, 0.95, 0), greens[1], true, Vector3(0.8, 1.3, 0.8))


func _frame(pos: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = yaw
	add_child(n)
	Mats.box(n, Vector3(0.5, 0.4, 0.03), Vector3.ZERO, Color(0.8, 0.62, 0.25))
	var sky: Color = [Color(0.45, 0.7, 0.95), Color(1.0, 0.6, 0.35), Color(0.3, 0.3, 0.55)][randi() % 3]
	Mats.box(n, Vector3(0.42, 0.18, 0.01), Vector3(0, 0.07, 0.016), sky, false)
	Mats.box(n, Vector3(0.42, 0.14, 0.01), Vector3(0, -0.09, 0.016), Color(0.3, 0.6, 0.3), false)
	Mats.sphere(n, 0.04, Vector3(0.1, 0.1, 0.02), Color(1.0, 0.9, 0.4), false, Vector3(1, 1, 0.2))


## Jukebox de arco (modelo do Blender): tubos de luz, janela dos discos e botoeira.
func _jukebox(pos: Vector3) -> void:
	has_jukebox = true
	_prop("jukebox", {
		"body": Mats.toon(_wood_dark.lerp(Color(0.55, 0.16, 0.12), 0.5), true, 0.5), "chrome": Mats.toon(Color(0.86, 0.87, 0.92), true, 0.2),
		"glow": Mats.toon(Color(1.0, 0.6, 0.15), false, 0.5, 3.5), "glow2": Mats.toon(Color(1.0, 0.3, 0.6), false, 0.5, 3.5),
		"glass": Mats.glass(Color(0.85, 0.95, 1.0), 0.2), "record": Mats.toon(Color(0.05, 0.05, 0.06), false, 0.3),
		"label": Mats.toon(Color(1.0, 0.8, 0.2), false, 0.5), "panel": Mats.toon(Color(0.96, 0.92, 0.78), true, 0.5),
		"button": Mats.toon(Color(0.88, 0.16, 0.16), false, 0.4), "grille": Mats.toon(Color(0.16, 0.1, 0.08), false, 0.8)},
		pos, 180.0)
	_solid(Vector3(0.9, 1.5, 0.6), pos + Vector3(0, 0.75, 0), PLAYER_BLOCK_LAYER)
	var l := OmniLight3D.new()
	l.position = pos + Vector3(0, 1.0, -0.5)
	l.light_color = Color(1.0, 0.6, 0.35)
	l.light_energy = 0.7
	l.omni_range = 2.5
	add_child(l)
	_omni(l)


func _fan(pos: Vector3) -> void:
	# a haste desce do teto (que é mais alto na abóbada e no telhado de palha)
	var top := _ceil(pos.x, pos.z)
	Mats.cylinder(self, 0.02, top - pos.y + 0.4, Vector3(pos.x, (top + pos.y - 0.4) / 2.0, pos.z), Color(0.3, 0.3, 0.3), false)
	var base := Node3D.new()
	base.position = pos
	add_child(base)
	Mats.cylinder(base, 0.12, 0.12, Vector3(0, -0.45, 0), Color(0.85, 0.85, 0.8))
	var spinner := Spinner.new()
	spinner.position.y = -0.48
	spinner.speed = 7.0
	base.add_child(spinner)
	for i in 4:
		var blade := Node3D.new()
		blade.rotation.y = i * TAU / 4.0
		spinner.add_child(blade)
		var b := Mats.box(blade, Vector3(0.7, 0.015, 0.15), Vector3(0.45, 0, 0), _wood)
		b.rotation.x = 0.15
	spinners.append(spinner)


# =================================================================== luzes

## Em GPUs fracas cada OmniLight redesenha a cena; lá usamos uma luz direcional
## quente + ambiente mais forte e mantemos só o brilho visual das lâmpadas.
func _omni(l: OmniLight3D) -> void:
	if GameManager.low_end:
		l.queue_free()


func _build_lights() -> void:
	if GameManager.low_end:
		var key := DirectionalLight3D.new()
		key.rotation_degrees = Vector3(-62, 160, 0)
		key.light_color = Color(1.0, 0.8, 0.6)
		key.light_energy = 0.55
		add_child(key)
		_party_light(key)
		# Environment mínimo: os efeitos de pós-processamento custavam metade do frame.
		var we := find_children("*", "WorldEnvironment", false, false)[0] as WorldEnvironment
		var env := Environment.new()
		_apply_sky(env)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = loc.ambient
		env.ambient_light_energy = 0.5
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		we.environment = env
	for x in [-2.6, 0.0, 2.6]:
		_bulb(Vector3(x, 2.35, 0.05), Color(1.0, 0.72, 0.42), 0.9, 4.2, x == 0.0)
	_bulb(Vector3(-3.4, 2.4, 3.5), Color(1.0, 0.7, 0.45), 0.8, 4.5, false)
	_bulb(Vector3(3.2, 2.4, 3.8), Color(1.0, 0.7, 0.45), 0.8, 4.5, false)
	# luminária fluorescente sobre a bancada (bebidas legíveis)
	var tube := Mats.box(self, Vector3(1.6, 0.05, 0.08), Vector3(-1.0, 3.08, -1.8), Color(0.95, 1.0, 1.0), false)
	tube.material_override = Mats.toon(Color(0.9, 1.0, 1.0), false, 0.5, 3.0)
	_hang(Vector3(-1.0, 3.1, -1.8), 1.6)
	var l := OmniLight3D.new()
	l.position = Vector3(-1.0, 2.7, -1.6)
	l.light_color = Color(0.95, 0.95, 1.0)
	l.light_energy = 0.5
	l.omni_range = 3.2
	add_child(l)
	_omni(l)


func _bulb(pos: Vector3, color: Color, energy: float, rng: float, shadows: bool) -> void:
	_hang(pos, 0.0)
	var shade := Mats.cylinder(self, 0.06, 0.14, pos + Vector3(0, 0.08, 0), Color(0.15, 0.35, 0.25), true, 0.025)
	shade.name = "Shade"
	var bulb := Mats.sphere(self, 0.055, pos, color, false)
	bulb.material_override = Mats.toon(Color(1.0, 0.9, 0.7), false, 0.5, 6.0)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := OmniLight3D.new()
	l.position = pos - Vector3(0, 0.08, 0)
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 0.8
	l.shadow_enabled = shadows and RenderingServer.get_current_rendering_method() != "gl_compatibility"
	l.shadow_blur = 2.0
	add_child(l)
	_omni(l)


# =================================================================== banquetas

## Banquetas espalhadas pelo balcão; compram-se mais no caderninho de investimentos.
static func seat_xs() -> Array[float]:
	var n := BarProgress.seat_count()
	var spacing := minf(1.6, 6.6 / maxf(n - 1, 1))
	var out: Array[float] = []
	for i in n:
		out.append((i - (n - 1) / 2.0) * spacing)
	return out


func _build_seats() -> void:
	var xs := seat_xs()
	for i in xs.size():
		var x: float = xs[i]
		var s := Seat.new()
		s.index = i
		s.position = Vector3(x, 0, 0.9)
		s.approach = Vector3(x, 0, 1.7)
		seats.append(s)
		var stool := Node3D.new()
		stool.position = Vector3(x, 0, 0.9)
		add_child(stool)
		Mats.cylinder(stool, 0.23, 0.03, Vector3(0, 0.015, 0), Color(0.75, 0.75, 0.8))
		Mats.cylinder(stool, 0.035, 0.72, Vector3(0, 0.38, 0), Color(0.8, 0.8, 0.85), false)
		var ring := Mats.torus(stool, 0.15, 0.18, Vector3(0, 0.3, 0), Color(0.8, 0.8, 0.85))
		ring.name = "FootRing"
		if BarProgress.level(&"mobilia") > 0:
			# estofada, com encosto
			Mats.cylinder(stool, 0.25, 0.12, Vector3(0, 0.79, 0), loc.stool.darkened(0.15), true, 0.24)
			# encosto baixo: não pode tapar a visão do salão de trás do balcão
			Mats.box(stool, Vector3(0.34, 0.12, 0.05), Vector3(0, 0.98, 0.26), loc.stool.darkened(0.15))
			for sx in [-0.14, 0.14]:
				Mats.cylinder(stool, 0.012, 0.14, Vector3(sx, 0.89, 0.25), Color(0.8, 0.8, 0.85), false)
		else:
			Mats.cylinder(stool, 0.22, 0.09, Vector3(0, 0.77, 0), loc.stool, true, 0.21)


# =================================================================== otimização

## Junta todas as malhas estáticas (fora de interativos e peças animadas) em uma malha
## por material. Reduz ~1000 draw calls para algumas dezenas — essencial em GPUs antigas.
static func merge_static_meshes(root: Node3D) -> void:
	var groups: Dictionary = {} # Material -> Array[MeshInstance3D]
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not _is_static(mi, root) or mi.mesh == null or mi.material_override == null:
			continue
		if not groups.has(mi.material_override):
			groups[mi.material_override] = []
		groups[mi.material_override].append(mi)
	var inv := root.global_transform.affine_inverse()
	for mat: Material in groups:
		var list: Array = groups[mat]
		if list.size() < 2:
			continue
		var st := SurfaceTool.new()
		for mi: MeshInstance3D in list:
			for surf in mi.mesh.get_surface_count():
				st.append_from(mi.mesh, surf, inv * mi.global_transform)
		var merged := MeshInstance3D.new()
		merged.name = "Merged"
		merged.mesh = st.commit()
		merged.material_override = mat
		merged.set_meta("no_highlight", true)
		root.add_child(merged)
		for mi: MeshInstance3D in list:
			mi.queue_free()


static func _is_static(n: Node, root: Node) -> bool:
	var p := n
	while p != null and p != root:
		if p is Interactable or p is Spinner or p.name == "Clock" or p.has_meta("dynamic"):
			return false
		p = p.get_parent()
	return true


# =================================================================== util

class Spinner extends Node3D:
	var speed := 5.0

	func _process(delta: float) -> void:
		rotation.y += speed * delta
