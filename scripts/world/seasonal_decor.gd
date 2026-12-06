class_name SeasonalDecor
extends Node3D
## Enfeites de época do bar. Halloween (outubro até 2 de novembro) usa o grupo
## Decoracao/Halloween das cenas; Natal (1º de dezembro até Reis, 6 de janeiro) é montado
## aqui, com os modelos de assets/models/decor (tools/blender/model_decor.py): pisca-pisca e
## bandeirinhas no teto, pinheirinho com presentes perto da porta, guirlanda na parede e um
## gorro de Papai Noel no balcão. O pisca-pisca pisca (fica fora da junção de malhas).
## Forçar uma época: argumentos `--natal`, `--halloween` ou `--sem-epoca` depois de `--`.

const DECOR := "res://assets/models/decor/%s.glb"

enum Season { NONE, HALLOWEEN, NATAL }

var _bulbs: Array[StandardMaterial3D] = []
var _t := 0.0


static func current() -> Season:
	var args := OS.get_cmdline_user_args()
	if args.has("--natal"):
		return Season.NATAL
	if args.has("--halloween"):
		return Season.HALLOWEEN
	if args.has("--sem-epoca"):
		return Season.NONE
	var d := Time.get_date_dict_from_system()
	return season_of(d.month, d.day)


static func season_of(month: int, day: int) -> Season:
	if month == 10 or (month == 11 and day <= 2):
		return Season.HALLOWEEN
	if month == 12 or (month == 1 and day <= 6):
		return Season.NATAL
	return Season.NONE


## Liga a época de hoje no bar (chamado por Bar.setup antes de juntar as malhas).
static func apply(bar: Node3D) -> void:
	var season := current()
	var halloween := bar.find_child("Halloween", true, false) as Node3D
	if halloween:
		halloween.visible = season == Season.HALLOWEEN
	if season == Season.NATAL:
		var decor := bar.find_child("Decoracao", false, false) as Node3D
		var natal := SeasonalDecor.new()
		natal.name = "Natal"
		(decor if decor else bar).add_child(natal)
		natal._build(bar)


func _build(bar: Node3D) -> void:
	# medidas do salão tiradas da própria cena (os três pontos variam uns centímetros)
	var front := 5.9
	var side := 5.9
	var sign_node := bar.get_node_or_null("Decoracao/Letreiro") as Node3D
	if sign_node:
		front = sign_node.position.z
	var poster := bar.get_node_or_null("Decoracao/Cartaz3") as Node3D
	if poster:
		side = absf(poster.position.x)
	# no teto: pisca-pisca e bandeirinhas alternados (acima das bandeirinhas do ponto)
	for z: float in [1.6, 3.9]:
		_put("christmas_lights", Vector3(0, 3.0, z))
	# bandeirinhas só onde o ponto não tem as suas (na praia ficaria embolado)
	if bar.find_child("Bandeirinhas", true, false) == null:
		for z: float in [2.75, 5.0]:
			_put("bunting_natal", Vector3(0, 2.95, z))
	# pinheirinho encostado na parede da frente, entre a mesa do meio e a porta (x = 3):
	# os cantos já têm sinuca (boteco), espreguiçadeiras (praia) e o DJ (rooftop)
	var tree_pos := Vector3(0.35, 0, front - 0.6)
	# o ponto pode marcar o lugar na cena (Ambiente_e_Marcadores/MarcaPinheiro)
	var tree_mark := bar.find_child("MarcaPinheiro", true, false) as Node3D
	if tree_mark:
		tree_pos = tree_mark.position
	_put("christmas_tree", tree_pos)
	var gifts := [[Vector3(0.38, 0, 0.1), 0.4, Color(0.85, 0.12, 0.12)], [Vector3(-0.35, 0, 0.2), -0.3, Color(0.15, 0.45, 0.75)],
		[Vector3(0.1, 0, 0.42), 0.9, Color(0.1, 0.5, 0.22)]]
	for i in gifts.size():
		var g: Array = gifts[i]
		var box := _put("gift_box", tree_pos + g[0], g[1], 0.8 - 0.15 * i)
		var mi := box.find_child("box*", true, false) as MeshInstance3D
		if mi:
			mi.material_override = Mats.toon(g[2])
	# guirlanda na parede da direita, ao lado do cartaz (perto da porta a parede tem vão)
	var wreath_mark := bar.find_child("MarcaGuirlanda", true, false) as Node3D
	if wreath_mark:
		_put("wreath", wreath_mark.position, wreath_mark.rotation.y)
	else:
		var wreath_z := (poster.position.z if poster else 3.5) - 1.05
		_put("wreath", Vector3(side - 0.05, 1.95, wreath_z), -PI / 2)
	# gorro de Papai Noel esquecido na ponta do balcão
	_put("santa_hat", Vector3(-3.55, Bar.COUNTER_TOP, 0.05), 0.6, 0.9)
	Mats.canonicalize(self)
	# cada cor do pisca-pisca com material próprio, para piscar em tempos diferentes
	# (uma cópia por cor, compartilhada pelos dois fios)
	var by_color := {}
	for mi: MeshInstance3D in find_children("bulb_*", "MeshInstance3D", true, false):
		var m := Mats.surface_material(mi, 0)
		if not (m is StandardMaterial3D):
			continue
		var key := mi.name.left(6)
		if not by_color.has(key):
			var own := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
			own.set_meta("base", own.emission_energy_multiplier)
			by_color[key] = own
			_bulbs.append(own)
		mi.material_override = by_color[key]
	for n: Node in find_children("ChristmasLights*", "", false, false):
		n.add_to_group(&"dinamico")


func _put(model: String, pos: Vector3, yaw := 0.0, s := 1.0) -> Node3D:
	var ps := load(DECOR % model) as PackedScene
	var n: Node3D = ps.instantiate() if ps else Node3D.new()
	n.name = model.to_pascal_case()
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * s
	add_child(n, true)
	return n


func _process(delta: float) -> void:
	if _bulbs.is_empty():
		return
	_t += delta
	# cada cor acende na sua vez, como pisca-pisca de verdade (sequência lenta)
	for i in _bulbs.size():
		var k := 0.5 + 0.5 * sin(_t * 2.4 - i * TAU / _bulbs.size())
		_bulbs[i].emission_energy_multiplier = _bulbs[i].get_meta("base") * (0.15 + 0.85 * k * k)
