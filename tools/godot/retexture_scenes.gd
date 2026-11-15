extends Node
## Acerta as cores trocadas por instância nas cenas dos bares depois que um modelo ganha
## textura. Nas cenas, cada casa e cada carro tem a SUA cor num `material_override`; se a
## peça do modelo passou a usar uma textura do shader (material "tex_reboco_...", ver
## ToonKey), o override antigo (cartum liso) esconderia a textura. Aqui cada override
## desses vira a mesma textura do modelo, na cor que a cena já tinha.
##
##   godot --headless --path . res://tools/godot/retexture_scenes.tscn
##
## (Roda como cena, e não com --script, porque as cenas dos bares usam scripts que precisam
## dos autoloads do jogo; sem eles os scripts não compilam e a cena seria salva sem eles.)
##
## Rode depois de mudar, em tools/blender/, uma peça de T(...) para TX(...).

const SCENES := ["res://scenes/bars/boteco.tscn", "res://scenes/bars/praia.tscn", "res://scenes/bars/rooftop.tscn"]


func _ready() -> void:
	for path: String in SCENES:
		var packed := load(path) as PackedScene
		var top := packed.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
		var made := {}
		var outline := ToonKey.make_outline()
		var changed := 0
		for mi: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false):
			var over := mi.material_override
			if over == null or mi.mesh == null or mi.mesh.get_surface_count() == 0:
				continue
			var base := mi.mesh.surface_get_material(0)
			if base == null or ToonKey.texture_of(base.resource_name) == "":
				continue
			var color: Color
			if over is StandardMaterial3D and over.resource_name.begins_with("toon_"):
				color = (over as StandardMaterial3D).albedo_color
			elif over is ShaderMaterial and over.resource_name.begins_with("tex_"):
				color = (over as ShaderMaterial).get_shader_parameter("cor")
			else:
				continue
			var key := ToonKey.tex(ToonKey.texture_of(base.resource_name), color, ToonKey.has_outline(base.resource_name))
			if over.resource_name == key:
				continue
			if not made.has(key):
				made[key] = ToonKey.make(key, outline)
			mi.material_override = made[key]
			changed += 1
		if changed > 0:
			var out := PackedScene.new()
			out.pack(top)
			ResourceSaver.save(out, path)
		print(path, ": ", changed, " peças com textura")
		top.free()
	get_tree().quit()
