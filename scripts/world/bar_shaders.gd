class_name BarShaders
extends RefCounted
## Os shaders do cenário moram em res://assets/shaders/*.gdshader e os materiais prontos
## em res://assets/materials/*.tres (piso, parede, rua, mar, prédios, TV, céu). Aqui só
## sobra o piso "assado" para GPUs fracas.

## Versão pré-calculada do piso de caquinhos (mesmo algoritmo do shader FLOOR), para
## GPUs fracas: uma textura 256² que repete a cada 2,5 m (8 células, bordas cíclicas).
static func floor_texture_material() -> StandardMaterial3D:
	var cells := 8
	var res := 256
	var rng := RandomNumberGenerator.new()
	rng.seed = 1987
	var pts := []
	var cols := []
	for y in cells:
		for x in cells:
			pts.append(Vector2(x + rng.randf_range(0.08, 0.92), y + rng.randf_range(0.08, 0.92)))
			var c := Color(0.72, 0.16, 0.12).lerp(Color(0.6, 0.11, 0.09), rng.randf())
			if rng.randf() < 0.08:
				c = Color(0.85, 0.75, 0.62)
			cols.append(c * rng.randf_range(0.9, 1.1))
	var img := Image.create(res, res, false, Image.FORMAT_RGB8)
	var grout := Color(0.86, 0.82, 0.74)
	for py in res:
		for px in res:
			var uv := Vector2(px, py) * cells / float(res)
			var cx := int(uv.x)
			var cy := int(uv.y)
			var d1 := 99.0
			var d2 := 99.0
			var id := 0
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var gx := posmod(cx + ox, cells)
					var gy := posmod(cy + oy, cells)
					var p: Vector2 = pts[gy * cells + gx] + Vector2(cx + ox - gx, cy + oy - gy)
					var d := uv.distance_squared_to(p)
					if d < d1:
						d2 = d1
						d1 = d
						id = gy * cells + gx
					elif d < d2:
						d2 = d
			var edge := sqrt(d2) - sqrt(d1)
			img.set_pixel(px, py, grout.lerp(cols[id], smoothstep(0.035, 0.08, edge)))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_world_triplanar = true
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * (3.2 / cells)
	m.roughness = 0.5
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	return m
