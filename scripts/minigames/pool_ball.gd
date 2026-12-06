class_name PoolBall
## Bola de sinuca: uma esfera com a textura pintada (cor, faixa, círculo e número).
## As texturas saem de tools/make_pool_ball_textures.py, no mapeamento UV do SphereMesh.
## Usada no minijogo (PoolGame) e no triângulo arrumado na mesa do bar (MinigameSpot).

const TEX_DIR := "res://assets/textures/pool_balls/ball_%d.png"

static var _mesh: SphereMesh
static var _mats: Dictionary = {} # n -> StandardMaterial3D


## Bola número n (0 = branca) com o raio dado.
static func make(n: int, radius: float = 0.03) -> MeshInstance3D:
	if _mesh == null or not is_equal_approx(_mesh.radius, radius):
		_mesh = SphereMesh.new()
		_mesh.radius = radius
		_mesh.height = radius * 2.0
		_mesh.radial_segments = 32
		_mesh.rings = 16
	var mi := MeshInstance3D.new()
	mi.name = "Bola%d" % n
	mi.mesh = _mesh
	mi.material_override = material(n)
	return mi


static func material(n: int) -> StandardMaterial3D:
	if _mats.has(n):
		return _mats[n]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX_DIR % n)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = 0.5 # brilho pequeno de bola envernizada, sem estourar sob a luminária
	m.metallic_specular = 0.15
	m.rim_enabled = true
	m.rim = 0.2
	m.rim_tint = 0.7
	_mats[n] = m
	return m
