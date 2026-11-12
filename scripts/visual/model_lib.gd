class_name ModelLib
extends RefCounted
## Malhas modeladas no Blender (tools/blender/*.py) e exportadas como .glb com uma peça
## por papel ("glass", "brick", "thatch"...). Os .glb vêm sem material: quem usa escolhe
## o material de cada peça (toon do jogo, com as cores do ponto ou da bebida).

static var _cache: Dictionary = {} # caminho -> {peça: Mesh}


## Malhas do modelo, por nome de peça (carregadas uma vez só).
static func parts(path: String) -> Dictionary:
	if _cache.has(path):
		return _cache[path]
	var out := {}
	var scene := load(path) as PackedScene
	if scene:
		var inst := scene.instantiate()
		for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			out[String(mi.name).get_slice(".", 0)] = mi.mesh
		inst.free()
	else:
		push_warning("ModelLib: modelo %s não encontrado" % path)
	_cache[path] = out
	return out


## Põe as peças pedidas em `parent`, cada uma com o seu material ({peça: Material}).
## Com `strict` falso, peça que o modelo não tem é só ignorada (a mesma paleta serve
## para vários modelos parecidos, como as casas da rua).
static func add(parent: Node3D, path: String, mats: Dictionary, pos := Vector3.ZERO, yaw := 0.0,
		scale := Vector3.ONE, strict := true) -> Node3D:
	var n := Node3D.new()
	n.name = path.get_file().get_basename().to_pascal_case()
	n.position = pos
	n.rotation.y = yaw
	n.scale = scale
	parent.add_child(n)
	var p := parts(path)
	for key: String in mats:
		var mesh: Mesh = p.get(key)
		if mesh == null:
			if strict:
				push_warning("ModelLib: peça %s não existe em %s" % [key, path])
			continue
		var mi := MeshInstance3D.new()
		mi.name = key.to_pascal_case()
		mi.mesh = mesh
		mi.material_override = mats[key]
		n.add_child(mi)
	return n
