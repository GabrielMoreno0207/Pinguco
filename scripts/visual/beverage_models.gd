class_name BeverageModels
extends RefCounted
## Modelos 3D das bebidas, dos salgados e do copo americano.
## Tudo vem pronto do Blender (tools/blender/model_drinks.py → assets/models/drinks/):
## cada bebida é um .glb completo, com o recipiente nas cores dela e o rótulo com as
## pistas do pedido (cor, símbolo e letra). Aqui só se instancia o modelo certo e, no
## copo, se acerta o nível e a cor do líquido e a guarnição.
## Todos olham para +Z (o rótulo fica na frente). Origem = base apoiada.

const MODEL_DIR := "res://assets/models/drinks/"
## Bebida nova sem modelo próprio usa o de outra com o mesmo recipiente (o rótulo fica
## errado: modele a bebida em tools/blender/model_drinks.py).
const VESSEL_FALLBACK := {
	BeverageData.Vessel.LONGNECK: "cerveja", BeverageData.Vessel.BOTTLE: "pinga", BeverageData.Vessel.WINE: "vinho",
	BeverageData.Vessel.SQUARE: "whisky", BeverageData.Vessel.JAR: "caipirinha", BeverageData.Vessel.POT: "quentao",
	BeverageData.Vessel.CAN: "refrigerante", BeverageData.Vessel.PLATE: "coxinha",
	BeverageData.Vessel.FLASK: "absinto",
}
## Onde o líquido começa dentro do copo e a altura dele com o copo cheio.
const LIQUID_BASE := 0.016
const LIQUID_HEIGHT := 0.0845

static var _scenes: Dictionary = {} # nome do modelo -> PackedScene (ou null)


static func _scene(model: String) -> PackedScene:
	if not _scenes.has(model):
		var path := MODEL_DIR + model + ".glb"
		_scenes[model] = load(path) as PackedScene if ResourceLoader.exists(path) else null
	return _scenes[model]


## Instancia um modelo de assets/models/drinks/ (null se não existe).
static func instance(model: String) -> Node3D:
	var scene := _scene(model)
	if scene == null:
		return null
	var n := scene.instantiate() as Node3D
	Mats.canonicalize(n)
	return n


## A bebida (ou o salgado no pratinho) como fica na prateleira e na mão do jogador.
static func build_container(bev: BeverageData, _detailed := true) -> Node3D:
	var root := instance(String(bev.id))
	if root == null:
		push_warning("BeverageModels: sem modelo para %s (usando o do recipiente)" % bev.id)
		root = instance(VESSEL_FALLBACK[bev.vessel])
	root.name = "Bev_%s" % bev.id
	return root


## Só o salgado (sem prato): usado na mão do freguês.
static func build_snack(parent: Node3D, bev: BeverageData, pos: Vector3) -> Node3D:
	var n := instance("snack_%s" % bev.id)
	if n == null:
		n = instance("snack_coxinha")
	n.position = pos
	parent.add_child(n)
	return n


# ------------------------------------------------------------------ copo

## Copo americano. fill_bev = null → vazio.
static func build_glass(fill_bev: BeverageData = null) -> Node3D:
	var root := instance("glass")
	root.name = "Copo"
	var liquid := root.get_node("liquid") as MeshInstance3D
	liquid.position.y = LIQUID_BASE
	liquid.set_meta("no_highlight", true)
	(root.get_node("surface") as MeshInstance3D).set_meta("no_highlight", true)
	set_glass_fill(root, fill_bev, 1.0 if fill_bev else 0.0)
	return root


## Nível (0..1) e cor do líquido; com o copo cheio entra a guarnição da bebida
## (colarinho, gelo, rodela de limão, canudinho...).
static func set_glass_fill(glass: Node3D, bev: BeverageData, amount: float) -> void:
	var liquid := glass.get_node_or_null("liquid") as MeshInstance3D
	var surface := glass.get_node_or_null("surface") as MeshInstance3D
	if liquid == null or surface == null:
		return
	for c in glass.get_children():
		if c.has_meta("garnish"):
			c.queue_free()
	if bev == null or amount <= 0.01:
		liquid.visible = false
		surface.visible = false
		return
	liquid.visible = true
	surface.visible = true
	var clear := bev.color.get_luminance() > 0.85 or bev.id == &"agua"
	liquid.material_override = Mats.glass(bev.color.lerp(Color(0.7, 0.9, 1.0), 0.3), 0.32, false, -2) if clear else Mats.toon(bev.color, false, 0.15, 0.25)
	# a superfície é um tom mais claro e sobe junto com o nível
	surface.material_override = Mats.glass(bev.color.lerp(Color.WHITE, 0.4), 0.5, false, -1) if clear else Mats.toon(bev.color.lightened(0.28), false, 0.1, 0.35)
	liquid.scale = Vector3(1, amount, 1)
	surface.position.y = LIQUID_BASE + LIQUID_HEIGHT * amount
	if amount < 0.99:
		return
	var garnish := instance("garnish_%s" % bev.id)
	if garnish:
		garnish.name = "Garnish"
		garnish.set_meta("garnish", true)
		for mi in garnish.find_children("*", "MeshInstance3D", true, false):
			mi.set_meta("no_highlight", true)
		glass.add_child(garnish)
