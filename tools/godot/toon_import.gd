@tool
extends EditorScenePostImport
## Roda na importação de cada .glb (ver "import_script/path" nos .import e o padrão em
## project.godot > importer_defaults). Os modelos saem do Blender com um material por
## peça, e o NOME do material descreve o visual do jogo (ver ToonKey). Aqui cada um vira
## o material de verdade (cartum com contorno, vidro, chapado ou um shader de
## res://assets/materials/), para o modelo aparecer no editor igual aparece no jogo.

const Key := preload("res://scripts/visual/toon_key.gd")


func _post_import(scene: Node) -> Object:
	var made := {}
	var outline := Key.make_outline()
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi.mesh
		if mesh == null:
			continue
		var needs_smooth := false
		for s in mesh.get_surface_count():
			var old := mesh.surface_get_material(s)
			if old == null or not Key.is_key(old.resource_name):
				continue
			var key := old.resource_name
			if not made.has(key):
				made[key] = Key.make(key, outline)
			if made[key] != null:
				mesh.surface_set_material(s, made[key])
				needs_smooth = needs_smooth or Key.has_outline(key)
		if needs_smooth:
			mi.mesh = _with_smooth_normals(mesh)
	return scene


## A mesma malha, com a normal suave gravada nas peças que têm contorno (ver ToonKey).
func _with_smooth_normals(mesh: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	out.resource_name = mesh.resource_name
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var mat := mesh.surface_get_material(s)
		if mat and Key.has_outline(mat.resource_name):
			Key.add_smooth_normals(arrays)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(s, mat)
		if mesh is ArrayMesh:
			out.surface_set_name(s, (mesh as ArrayMesh).surface_get_name(s))
	return out
