@tool
class_name ToonKey
extends RefCounted
## Materiais do jogo descritos pelo NOME. Os modelos do Blender (tools/blender/*.py) saem
## com um material por peça, e o nome do material diz como ele é:
##
##   toon_RRGGBB_r80_e000_o1    cartum: cor, aspereza (0..100), brilho próprio (x100), contorno
##   glass_RRGGBB_a35_o0        vidro: cor, opacidade (0..100), contorno; um "_p-1" no fim
##                              é a ordem de desenho (o que está DENTRO de outro vidro
##                              desenha antes: líquido -1, garrafa 0, brilho +1); "_c1" =
##                              peça fechada (garrafa, copo), só as faces da frente
##   flat_RRGGBB_a100           chapado, sem luz (rótulos, símbolos); a < 100 = transparente
##   ext_nome                   material pronto em res://assets/materials/nome.tres (shaders)
##   tex_reboco_RRGGBB_o1       textura desenhada pelo shader assets/shaders/textura.gdshader
##                              na cor dada: reboco, telha, madeira, portao, lataria,
##                              calcada, folhagem, casca, areia (o cenário de fora do bar)
##
## Um "@etiqueta" no fim (ex.: toon_..._o0@balada) deixa o material separado dos outros de
## mesma cor, para o jogo achá-lo e animá-lo.
## Quem usa: tools/godot/toon_import.gd (na importação dos .glb, para o editor mostrar o
## visual do jogo) e Mats.from_key (no jogo, para todo mundo dividir o mesmo material).

const EXT_DIR := "res://assets/materials/"
const OUTLINE_COLOR := Color(0.12, 0.07, 0.05)
const OUTLINE_GROW := 0.012
const OUTLINE_SHADER := "res://assets/shaders/contorno.gdshader"
const TEXTURE_SHADER := "res://assets/shaders/textura.gdshader"
## Os desenhos do shader de textura, na ordem do `tipo` dele.
const TEXTURES := ["reboco", "telha", "madeira", "portao", "lataria", "calcada", "folhagem", "casca", "areia"]


static func is_key(name: String) -> bool:
	return name.begins_with("toon_") or name.begins_with("glass_") or name.begins_with("flat_") \
		or name.begins_with("ext_") or name.begins_with("tex_")


## Nome do material a partir dos parâmetros (o mesmo formato que o Blender escreve).
static func toon(color: Color, outline := true, rough := 0.8, emission := 0.0, tag := "") -> String:
	return "toon_%s_r%d_e%03d_o%d%s" % [_hex(color), roundi(rough * 100.0), roundi(emission * 100.0), int(outline), _tag(tag)]


static func glass(color: Color, alpha := 0.35, outline := false, tag := "", priority := 0, closed := false) -> String:
	return "glass_%s_a%d_o%d%s%s%s" % [_hex(color), roundi(alpha * 100.0), int(outline), "_c1" if closed else "",
		"" if priority == 0 else "_p%d" % priority, _tag(tag)]


static func flat(color: Color, alpha := 1.0, tag := "") -> String:
	return "flat_%s_a%d%s" % [_hex(color), roundi(alpha * 100.0), _tag(tag)]


static func tex(texture: String, color: Color, outline := true) -> String:
	return "tex_%s_%s_o%d" % [texture, _hex(color), int(outline)]


## Para chaves "tex_": o nome da textura ("" se não é uma).
static func texture_of(key: String) -> String:
	return key.get_slice("_", 1) if key.begins_with("tex_") else ""


static func _hex(c: Color) -> String:
	return Color(c.r, c.g, c.b).to_html(false).to_upper()


static func _tag(tag: String) -> String:
	return "" if tag == "" else "@" + tag


## Etiqueta do material ("" se não tem).
static func tag_of(name: String) -> String:
	return name.get_slice("@", 1) if name.contains("@") else ""


## Monta o material descrito por `key`. `outline_mat` = material de contorno a dividir
## (sem ele, cada material ganha o seu). null se o nome não é uma chave.
static func make(key: String, outline_mat: Material = null) -> Material:
	if key.begins_with("ext_"):
		var path := EXT_DIR + key.trim_prefix("ext_").get_slice("@", 0) + ".tres"
		return load(path) as Material if ResourceLoader.exists(path) else null
	var parts := key.get_slice("@", 0).split("_")
	if parts[0] == "tex":
		if parts.size() < 3 or not parts[2].is_valid_html_color() or not TEXTURES.has(parts[1]):
			return null
		var t := ShaderMaterial.new()
		t.resource_name = key
		t.shader = load(TEXTURE_SHADER)
		t.set_shader_parameter("cor", Color.html(parts[2]))
		t.set_shader_parameter("tipo", TEXTURES.find(parts[1]))
		if has_outline(key):
			t.next_pass = outline_mat if outline_mat else make_outline()
		return t
	if parts.size() < 2 or not parts[1].is_valid_html_color():
		return null
	var color := Color.html(parts[1])
	var opt := {}
	for i in range(2, parts.size()):
		if parts[i].length() >= 2:
			opt[parts[i][0]] = parts[i].substr(1).to_float()
	var m := StandardMaterial3D.new()
	m.resource_name = key
	match parts[0]:
		"toon":
			m.albedo_color = color
			m.roughness = float(opt.get("r", 80.0)) / 100.0
			m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			m.specular_mode = BaseMaterial3D.SPECULAR_TOON
			m.rim_enabled = true
			m.rim = 0.25
			m.rim_tint = 0.6
			var e := float(opt.get("e", 0.0)) / 100.0
			if e > 0.0:
				m.emission_enabled = true
				m.emission = color
				m.emission_energy_multiplier = e
		"glass":
			m.albedo_color = Color(color, float(opt.get("a", 35.0)) / 100.0)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.05
			m.metallic_specular = 1.0
			m.rim_enabled = true
			m.rim = 0.8
			# Peça fechada desenha só a frente: com os dois lados, a parede do fundo e a da
			# frente se misturam na ordem dos triângulos e o vidro fica manchado em degraus.
			m.cull_mode = BaseMaterial3D.CULL_BACK if int(opt.get("c", 0.0)) == 1 else BaseMaterial3D.CULL_DISABLED
			# transparências uma dentro da outra (líquido na garrafa) piscam se o motor
			# escolhe a ordem pela distância: a ordem vem escrita no nome
			m.render_priority = int(opt.get("p", 0.0))
		"flat":
			var a := float(opt.get("a", 100.0)) / 100.0
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(color, a)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			if a < 0.995:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.render_priority = 1 # brilhos e reflexos ficam por cima do vidro
		_:
			return null
	if int(opt.get("o", 0.0)) == 1:
		m.next_pass = outline_mat if outline_mat else make_outline()
	return m


static func has_outline(key: String) -> bool:
	return key.get_slice("@", 0).contains("_o1")


static func make_outline() -> ShaderMaterial:
	var o := ShaderMaterial.new()
	o.resource_name = "contorno"
	o.shader = load(OUTLINE_SHADER)
	o.set_shader_parameter("cor", OUTLINE_COLOR)
	o.set_shader_parameter("espessura", OUTLINE_GROW)
	return o


## Grava em cada vértice (na cor, com alfa 0) a normal SUAVE: a média das normais de todos
## os vértices que estão no mesmo ponto. É por ela que o contorno engorda (ver o shader):
## nas quinas vivas os modelos têm vértices repetidos com normais diferentes, e engordar
## por elas abriria a casca do contorno em pedaços.
static func add_smooth_normals(arrays: Array) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if arrays[Mesh.ARRAY_NORMAL] == null:
		return
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	if normals.size() != verts.size():
		return
	var sum := {}
	var keys: Array[Vector3i] = []
	keys.resize(verts.size())
	for i in verts.size():
		var k := Vector3i((verts[i] * 20000.0).round())
		keys[i] = k
		var acc: Vector3 = sum.get(k, Vector3.ZERO)
		sum[k] = acc + normals[i]
	var colors := PackedColorArray()
	colors.resize(verts.size())
	for i in verts.size():
		var n: Vector3 = sum[keys[i]]
		n = n.normalized() if n.length_squared() > 1e-8 else normals[i]
		colors[i] = Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 0.0)
	arrays[Mesh.ARRAY_COLOR] = colors
