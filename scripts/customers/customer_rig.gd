class_name CustomerRig
extends Node3D
## Freguês modelado: malha contínua de plástico liso (estilo bonequinho de vinil),
## esculpida por campo de distância em tools/bake_customers.py e gravada em
## assets/customers/<perfil>.bin. O corpo é uma malha só com pele de esqueleto; cabeça,
## mãos, sobrancelhas, lábios, chapéu e acessório de mão são peças rígidas presas aos nós.
## Olhos, pálpebras e o interior da boca são montados aqui (são animados).
## Cada freguês sorteia tom de pele e roupa: as regiões da malha recebem as cores dele.
## Frente do boneco = -Z local. Origem = chão.

const SKIN_TONES := [Color(0.98, 0.8, 0.66), Color(0.93, 0.72, 0.56), Color(0.8, 0.56, 0.4),
	Color(0.66, 0.44, 0.3), Color(0.5, 0.33, 0.22), Color(0.38, 0.25, 0.17)]
const INK := Color(0.1, 0.06, 0.05)
## Raio do branco do olho (olhão saltado).
const EYE_R := 0.078
const DATA_DIR := "res://assets/customers/"
const FILES := {
	CustomerProfile.Body.TIOZAO: "tiozao", CustomerProfile.Body.VALENTAO: "valentao",
	CustomerProfile.Body.FALANTE: "falante", CustomerProfile.Body.FOFOQUEIRA: "fofoqueira",
	CustomerProfile.Body.UNIVERSITARIO: "universitario", CustomerProfile.Body.MALANDRO: "malandro",
}

## Papéis de cor gravados pelo bake (região < FIXED_BASE); acima disso, cor fixa do arquivo.
enum Role { SKIN, SKIN_DARK, NOSE, SHIRT, SHIRT_DARK, SHIRT_LIGHT, PANTS, PANTS_DARK, HAIR, HAIR_DARK, HAIR_SKIN, LIP, HAIR_DEEP }
const FIXED_BASE := 32
## Cores fixas do modelo que voltam a ser pele (as tatuagens saíram).
const SKIN_GROUPS := ["tribal"]

## Modelos já lidos (um por perfil, compartilhados entre fregueses).
static var _models: Dictionary = {}

var profile: CustomerProfile
var skeleton: Skeleton3D
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var fore_l: Node3D
var fore_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var knee_l: Node3D
var knee_r: Node3D
var hand_l: Node3D
var hand_r: Node3D
## Barriga do Tiozão (osso próprio; balança na risada). Pode ser null.
var belly: Node3D
var mouth: Node3D
var mouth_mesh: MeshInstance3D
## Dentes de cima (abrem junto com a boca; fechada, somem).
var teeth: Node3D
var lip_low: Node3D
var lip_low_l: Node3D
var lip_low_r: Node3D
## Metades do lábio de cima, presas no centro da boca (giram para sorrir ou fechar a cara).
var lip_up_l: Node3D
var lip_up_r: Node3D
## Pálpebras de baixo (sobem no sorriso e na cara de bravo) e maçãs do rosto do sorriso.
var lower_lid_l: MeshInstance3D
var lower_lid_r: MeshInstance3D
var apple_l: MeshInstance3D
var apple_r: MeshInstance3D
var brow_l: Node3D
var brow_r: Node3D
var lid_l: MeshInstance3D
var lid_r: MeshInstance3D
## Risco escuro na beirada da pálpebra (os cílios): é o que faz o olho fechado ler como fechado.
var lash_l: MeshInstance3D
var lash_r: MeshInstance3D
## Fofoqueira: pálpebra pintada de sombra azul e delineado sempre à mostra.
var _made_up := false
## Saliência da pálpebra (o Falante usa menos, para ela não encostar na lente dos óculos).
var _lid_z := 0.98
var pupil_l: Node3D
var pupil_r: Node3D
## Acessório de mão animado por perfil (celular, leque...). Pode ser null.
var prop: Node3D
var hat: Node3D
## Altura de descanso do chapéu (o Malandro levanta o panamá quando fica feliz).
var hat_rest_y := 0.0
var cheek_mat: StandardMaterial3D
var nose_mat: StandardMaterial3D
var face_mat: StandardMaterial3D
var skin: Color
var shirt: Color
var _base_skin: Color
var _eye_y := 0.0
var _eye_x := 0.0
var _brow_y := 0.0
var _mouth_y := 0.0
# expressão atual (0..1 cada): feliz, bravo, bêbado
var _x_happy := 0.0
var _x_angry := 0.0
var _x_drunk := 0.0
var _rng := RandomNumberGenerator.new()
var _model: Dictionary
var _nodes: Dictionary = {}
## Nó de controle de cada osso (o controlador gira os nós; o esqueleto copia).
var _bone_nodes: Array[Node3D] = []
var _mats: Dictionary = {}
var _variant: Dictionary = {}
## Braços com articulação: o controlador diz para onde o ombro aponta e quanto o cotovelo
## dobra (pose_arms) e o boneco vai até lá aos poucos, sem tranco.
const ARM_SMOOTH := 11.0
var _arms_posed := false
var _shoulder_goal: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _shoulder: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## O balcão na frente do freguês sentado (em coordenadas do mundo): a altura do tampo e
## até onde ele vem (o freguês olha para -z; o balcão ocupa z < table_edge_z).
## table_top < 0 = sem balcão por perto (andando).
var table_top := -1.0
var table_edge_z := 0.0
## Volumes do próprio corpo que os braços não podem atravessar (medidos no esqueleto):
## o tronco e a barriga (no espaço do nó `torso`) e a cabeça (no espaço do nó `head`).
var _torso_c := Vector3.ZERO
var _torso_r := Vector3.ONE
var _belly_c := Vector3.ZERO
var _belly_r := 0.0
const HEAD_C := Vector3(0, 0.2, 0)
const HEAD_R := 0.235
var _elbow_goal: Array[float] = [0.0, 0.0]
var _elbow: Array[float] = [0.0, 0.0]
var _fore_rest: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _hand_rest: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## Apoio no balcão (0..1 por braço): o braço deixa a pose pedida e vai até a mão ficar
## deitada no tampo, palma para baixo. Também vai aos poucos (sem tranco).
var _table_goal: Array[float] = [0.0, 0.0]
var _table: Array[float] = [0.0, 0.0]
## Última solução do apoio (ombro, cotovelo): o quadro seguinte parte dela.
var _rest_sh: Array[Vector3] = [Vector3(0.6, 0, 0), Vector3(0.6, 0, 0)]
var _rest_el: Array[float] = [0.9, 0.9]
## Quanto o pulso fica além da beirada do balcão (m, antes da escala).
const TABLE_REACH := 0.05
## Quanto a mão apoiada vem do ombro para o meio do corpo (0 = na frente do ombro).
const TABLE_INWARD := 0.65
## Da linha do pulso até a palma, por mão (medido nas malhas em build): com a mão deitada,
## o pulso fica isso acima do tampo para a palma encostar nele. Conta o que está preso na
## palma (o celular do Universitário): a mão deita em cima dele, e ele no tampo.
var _palm_depth: Array[float] = [0.045, 0.045]
## Objeto segurado na mão direita (copo): o rig mantém ele EM PÉ no mundo (senão herdava
## a rotação da mão e virava de ponta-cabeça ao dobrar o cotovelo), inclinado só por
## held_tilt (rad, a boca do copo vai para o rosto). held_center: altura do meio do objeto.
var held: Node3D
var held_tilt := 0.0
var held_center := 0.0


## variation_seed: mesmo valor → mesmo visual (ex.: hash do apelido).
func build(p: CustomerProfile, variation_seed := 0) -> void:
	profile = p
	_rng.seed = variation_seed if variation_seed != 0 else randi()
	skin = p.skin_color if _rng.randf() < 0.45 else SKIN_TONES[_rng.randi_range(0, SKIN_TONES.size() - 1)]
	shirt = p.shirt_color if p.shirt_variants.is_empty() else p.shirt_variants[_rng.randi_range(0, p.shirt_variants.size() - 1)]
	_base_skin = skin
	# materiais próprios do cliente (mudam de cor com a bebedeira)
	face_mat = Mats.plastic_mat(skin).duplicate()
	nose_mat = Mats.plastic_mat(skin.darkened(0.04)).duplicate()
	cheek_mat = StandardMaterial3D.new()
	cheek_mat.albedo_color = Color(1.0, 0.3, 0.35, 0.0)
	cheek_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cheek_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# um pouquinho de variação de altura entre fregueses
	scale = Vector3.ONE * _rng.randf_range(0.97, 1.03)

	_model = load_model(FILES[p.body])
	_build_nodes()
	_build_meshes()
	Mats.plastic = true
	_build_face(p)
	_build_extras(p)
	Mats.plastic = false
	_sync_bones()


func _process(delta: float) -> void:
	if _arms_posed:
		var k := 1.0 - exp(-ARM_SMOOTH * delta)
		_rest_head_on_table()
		for i in 2:
			_shoulder[i] = _shoulder[i].lerp(_shoulder_goal[i], k)
			_elbow[i] = lerpf(_elbow[i], _elbow_goal[i], k)
			_table[i] = lerpf(_table[i], _table_goal[i], k)
			_solve_arm(i)
	_place_held()
	_sync_bones()


## Apoio dos braços no balcão (0 = pose livre, 1 = mão deitada no tampo).
func rest_on_table(left: float, right: float) -> void:
	_table_goal[0] = clampf(left, 0.0, 1.0)
	_table_goal[1] = clampf(right, 0.0, 1.0)


func _place_held() -> void:
	if not is_instance_valid(held):
		held = null
		return
	var up := global_transform.basis.orthonormalized() * Basis(Vector3.RIGHT, held_tilt)
	var sc := held.scale.x * global_transform.basis.get_scale().x
	var palm := hand_r.global_transform * hold_offset()
	var pos := palm - up.y * held_center * sc
	# em cima do balcão o fundo do copo pousa no tampo (com a mão deitada ele afundava)
	if table_top > 0.0 and pos.z < table_edge_z:
		pos.y = maxf(pos.y, table_top + 0.002)
	held.global_transform = Transform3D(up.scaled_local(Vector3.ONE * sc), pos)


func _set_arm(i: int, shoulder: Vector3, elbow: float) -> void:
	var arm := arm_l if i == 0 else arm_r
	var fore := fore_l if i == 0 else fore_r
	var hand := hand_l if i == 0 else hand_r
	arm.rotation = shoulder
	# o cotovelo só dobra para um lado, como o de gente; o pulso compensa um pouco
	fore.rotation = _fore_rest[i] + Vector3(elbow, 0, 0)
	hand.rotation = _hand_rest[i] + Vector3(-elbow * 0.12, 0, 0)


## Põe o braço na pose pedida e, se a mão, o pulso, o antebraço ou o cotovelo ficarem
## dentro do balcão, do tronco, da barriga ou da cabeça, corrige aos poucos até sair:
## sobe o ombro para sair do balcão ou da frente do corpo, abre o braço para sair do
## lado do corpo e estica o cotovelo para a mão não entrar no rosto.
func _solve_arm(i: int) -> void:
	var fore := fore_l if i == 0 else fore_r
	var hand := hand_l if i == 0 else hand_r
	var out := -1.0 if i == 0 else 1.0
	var sh := _shoulder[i]
	var el := _elbow[i]
	var s := global_transform.basis.get_scale().x
	var w := _table[i] if table_top > 0.0 else 0.0
	if w > 0.01:
		_reach_table(i, s)
		sh = sh.lerp(_rest_sh[i], w)
		el = lerpf(el, _rest_el[i], w)
	var torso_inv := torso.global_transform.affine_inverse()
	var head_c := head.global_transform * HEAD_C
	for step in 26:
		_set_arm(i, sh, el)
		var elbow_p := fore.global_position
		var wrist := hand.global_position
		var tip := hand.global_transform * Vector3(0, -0.1, 0)
		var mid := elbow_p.lerp(wrist, 0.5)
		var hit := false
		if table_top > 0.0:
			# mão apoiada: ela é deitada no fim (a ponta do FK, apontando para baixo, não
			# vale), e o pulso só precisa ficar a espessura da palma acima do tampo
			var pts := PackedVector3Array([wrist, mid, elbow_p] if w > 0.5 else [tip, wrist, mid, elbow_p])
			for p: Vector3 in pts:
				var margin := (_palm_depth[i] - 0.008 if w > 0.5 and p == wrist else 0.035) * s
				if p.z < table_edge_z + 0.03 and p.y < table_top + margin:
					sh.x += 0.03
					hit = true
					break
		if not hit:
			for p: Vector3 in [wrist, mid, tip]:
				var q := torso_inv * p
				var d := (q - _torso_c) / (_torso_r + Vector3.ONE * 0.035)
				if d.length_squared() < 1.0 or (_belly_r > 0.0 and q.distance_to(_belly_c) < _belly_r + 0.035):
					if q.z < _torso_c.z - 0.03:
						sh.x += 0.03 # está na frente do corpo: afasta para a frente
					else:
						sh.z += out * 0.04 # está do lado: abre o braço
					hit = true
					break
		if not hit and (tip.distance_to(head_c) < HEAD_R * s * 0.86 or wrist.distance_to(head_c) < HEAD_R * s * 0.86):
			el -= 0.05
			hit = el > 0.1
		if not hit:
			break
	_set_arm(i, sh, el)
	if w > 0.01:
		# mão deitada: dedos para a frente, palma para o tampo (a palma é o lado -x da
		# mão direita e +x da esquerda; os dedos apontam para -y)
		var body := global_transform.basis.orthonormalized()
		var flat := Basis(body.y * (1.0 if i == 1 else -1.0), body.z, body.x * (1.0 if i == 1 else -1.0))
		flat = flat * Basis(Vector3.RIGHT, -0.12) # dedos levemente caídos
		var cur := Quaternion(hand.global_basis.orthonormalized())
		var q := cur.slerp(Quaternion(flat.orthonormalized()), w)
		hand.global_basis = Basis(q).scaled(hand.global_basis.get_scale())


## IK do apoio: procura (a partir da última solução) o ombro (levantar e fechar) e o
## cotovelo que põem o pulso logo além da beirada do balcão, na altura do tampo, um
## pouco para dentro da linha do ombro.
func _reach_table(i: int, s: float) -> void:
	var arm := arm_l if i == 0 else arm_r
	var hand := hand_l if i == 0 else hand_r
	var shoulder_p := arm.global_position
	# a mão vai um pouco para dentro da linha do ombro: os lados do lugar no balcão têm
	# o pote de amendoim e o porta-guardanapo (cenas dos bares, Lugares/LugarN)
	var cx := lerpf(shoulder_p.x, global_position.x, TABLE_INWARD)
	var target := Vector3(cx, table_top + (_palm_depth[i] + 0.002) * s, table_edge_z - TABLE_REACH * s)
	var sh := Vector3(_rest_sh[i].x, _shoulder[i].y, _rest_sh[i].z)
	var el := _rest_el[i]
	_set_arm(i, sh, el)
	var best := _table_err(hand.global_position, target)
	var step := 0.08
	for it in 10:
		for axis in 3:
			for dir: float in [1.0, -1.0]:
				var tsh := sh
				var tel := el
				if axis == 0:
					tsh.x += step * dir
				elif axis == 1:
					tsh.z += step * dir
				else:
					tel = clampf(el + step * dir, 0.0, 2.4)
				_set_arm(i, tsh, tel)
				var d := _table_err(hand.global_position, target)
				if d < best:
					best = d
					sh = tsh
					el = tel
		step *= 0.7
	_rest_sh[i] = sh
	_rest_el[i] = el


## Erro do apoio: errar a altura pesa mais que errar a distância (braço curto que não
## alcança o alvo deita a mão mais perto da beirada em vez de ficar no ar).
func _table_err(p: Vector3, target: Vector3) -> float:
	var d := p - target
	return d.x * d.x + d.z * d.z + 6.0 * d.y * d.y


## Capotado, a cabeça deita NO balcão: se o tronco tombou a ponto de ela afundar no
## tampo, ele volta um pouco até a cabeça só encostar.
func _rest_head_on_table() -> void:
	if table_top <= 0.0:
		return
	var s := global_transform.basis.get_scale().x
	for step in 30:
		var c := head.global_transform * HEAD_C
		if c.z > table_edge_z + HEAD_R * s * 0.5 or c.y - HEAD_R * s * 0.78 >= table_top:
			return
		if absf(torso.rotation.x) < 0.03 and absf(head.rotation.x) < 0.03:
			return
		torso.rotation.x = move_toward(torso.rotation.x, 0.0, 0.03)
		head.rotation.x = move_toward(head.rotation.x, 0.0, 0.015)


## Pose dos braços: rotação de cada ombro (x = levantar para a frente, z = abrir/fechar)
## e quanto cada cotovelo dobra (0 = braço esticado; ~2.3 = mão no ombro).
func pose_arms(shoulder_l: Vector3, shoulder_r: Vector3, elbow_l: float, elbow_r: float, snap := false) -> void:
	_shoulder_goal[0] = shoulder_l
	_shoulder_goal[1] = shoulder_r
	_elbow_goal[0] = clampf(elbow_l, 0.0, 2.4)
	_elbow_goal[1] = clampf(elbow_r, 0.0, 2.4)
	if snap or not _arms_posed:
		_table = _table_goal.duplicate()
		_shoulder[0] = shoulder_l
		_shoulder[1] = shoulder_r
		_elbow[0] = _elbow_goal[0]
		_elbow[1] = _elbow_goal[1]
		_arms_posed = true
		if is_inside_tree():
			_solve_arm(0)
			_solve_arm(1)
	_arms_posed = true


## Onde fica o copo/salgado segurado (no lado da palma, em coordenadas da mão).
func hold_offset(right := true) -> Vector3:
	return Vector3((-0.075 if right else 0.075), -0.11, 0.0)


## Dobra os joelhos (0 = perna esticada). Usado ao sentar e ao andar.
func set_knees(left: float, right: float) -> void:
	knee_l.rotation.x = -left
	knee_r.rotation.x = -right


# ------------------------------------------------------------------ montagem

func _build_nodes() -> void:
	var list: Array[Node3D] = []
	var bone_of: Dictionary = {}
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton"
	add_child(skeleton)
	for i in _model.nodes.size():
		var n: Dictionary = _model.nodes[i]
		var nd := Node3D.new()
		nd.name = n.name
		nd.transform = n.xform
		(self as Node3D if n.parent < 0 else list[n.parent]).add_child(nd)
		list.append(nd)
		_nodes[n.name] = nd
		if n.bone:
			var b := skeleton.add_bone(n.name)
			if n.parent >= 0 and bone_of.has(n.parent):
				skeleton.set_bone_parent(b, bone_of[n.parent])
			# repouso = pose A em que a malha foi esculpida; o nó começa na pose neutra
			skeleton.set_bone_rest(b, n.bind)
			bone_of[i] = b
			_bone_nodes.append(nd)
	skeleton.reset_bone_poses()
	process_priority = 10 # depois do controlador mexer nos nós
	torso = _nodes.torso
	head = _nodes.head
	arm_l = _nodes.arm_l
	arm_r = _nodes.arm_r
	fore_l = _nodes.fore_l
	fore_r = _nodes.fore_r
	hand_l = _nodes.hand_l
	hand_r = _nodes.hand_r
	leg_l = _nodes.leg_l
	leg_r = _nodes.leg_r
	knee_l = _nodes.knee_l
	knee_r = _nodes.knee_r
	belly = _nodes.get("belly")
	hat = _nodes.get("hat")
	prop = _nodes.get("prop")
	brow_l = _nodes.brow_l
	brow_r = _nodes.brow_r
	mouth = _nodes.mouth
	lip_up_l = _nodes.lip_up_l
	lip_up_r = _nodes.lip_up_r
	lip_low = _nodes.lip_low
	lip_low_l = _nodes.lip_low_l
	lip_low_r = _nodes.lip_low_r
	if hat:
		hat_rest_y = hat.position.y
	_fore_rest = [fore_l.rotation, fore_r.rotation]
	_hand_rest = [hand_l.rotation, hand_r.rotation]
	# espessura da palma: o lado -x da mão direita e +x da esquerda (os dedos apontam
	# para -y); peças presas a um nó filho da mão (o celular) entram na conta
	_palm_depth = [0.03, 0.03]
	for part: Dictionary in _model.parts:
		if part.skinned or part.node < 0:
			continue
		var nd: Node3D = _nodes[_model.nodes[part.node].name]
		var xf := Transform3D.IDENTITY
		while nd and nd != self and nd != hand_l and nd != hand_r:
			xf = nd.transform * xf
			nd = nd.get_parent() as Node3D
		if nd == null or nd == self:
			continue
		var side := 0 if nd == hand_l else 1
		var box := xf * (part.mesh as ArrayMesh).get_aabb()
		var depth := box.end.x if side == 0 else -box.position.x
		_palm_depth[side] = maxf(_palm_depth[side], depth)
	# o tronco como um ovo entre o quadril e os ombros (os ombros dão a largura)
	var shoulder := arm_r.position
	_torso_c = Vector3(0, shoulder.y * 0.5, -0.01)
	_torso_r = Vector3(absf(shoulder.x) * 0.86, shoulder.y * 0.62, 0.135)
	if belly:
		_belly_c = belly.position
		_belly_r = 0.2


func _build_meshes() -> void:
	var skin_res := skeleton.create_skin_from_rest_transforms()
	for part: Dictionary in _model.parts:
		var mi := MeshInstance3D.new()
		mi.name = part.name
		mi.mesh = part.mesh
		var regions: PackedInt32Array = part.regions
		for i in regions.size():
			mi.set_surface_override_material(i, _region_mat(regions[i]))
		if part.skinned:
			skeleton.add_child(mi)
			mi.skeleton = NodePath("..")
			mi.skin = skin_res
		else:
			_nodes[_model.nodes[part.node].name].add_child(mi)


func _sync_bones() -> void:
	for i in _bone_nodes.size():
		var n := _bone_nodes[i]
		skeleton.set_bone_pose_position(i, n.position)
		skeleton.set_bone_pose_rotation(i, n.quaternion)
		skeleton.set_bone_pose_scale(i, n.scale)


func _region_mat(r: int) -> Material:
	if _mats.has(r):
		return _mats[r]
	var m: Material
	if r == Role.SKIN or r == Role.SKIN_DARK or r == Role.HAIR_SKIN:
		# pele de uma cor só: as regiões de "pele escura" e "barba rala" do modelo ficavam
		# como manchas (e não coravam junto com o resto quando o freguês bebia)
		m = face_mat
	elif r == Role.NOSE:
		m = nose_mat
	elif r >= FIXED_BASE and SKIN_GROUPS.has(_model.fixed[r - FIXED_BASE].group):
		m = face_mat # tatuagem pintada no modelo: volta a ser pele
	elif r >= FIXED_BASE:
		var e: Dictionary = _model.fixed[r - FIXED_BASE]
		var colors: Array = e.colors
		if not _variant.has(e.group):
			_variant[e.group] = _rng.randi_range(0, colors.size() - 1)
		var c: Color = colors[mini(_variant[e.group], colors.size() - 1)]
		m = Mats.plastic_mat(c, e.rough if e.rough >= 0.0 else 0.8, e.emission)
	else:
		m = Mats.plastic_mat(_role_color(r))
	_mats[r] = m
	return m


func _role_color(r: int) -> Color:
	var hair := profile.hair_color
	match r:
		Role.SKIN_DARK:
			return skin.darkened(0.15)
		Role.SHIRT:
			return shirt
		Role.SHIRT_DARK:
			return shirt.darkened(0.15)
		Role.SHIRT_LIGHT:
			return shirt.lightened(0.2)
		Role.PANTS:
			return profile.pants_color
		Role.PANTS_DARK:
			return profile.pants_color.darkened(0.18)
		Role.HAIR:
			return hair
		Role.HAIR_DARK:
			return hair.darkened(0.15)
		Role.HAIR_SKIN:
			return hair.lerp(skin, 0.35)
		Role.LIP:
			return skin.darkened(0.32).lerp(Color(0.55, 0.22, 0.2), 0.2)
		Role.HAIR_DEEP:
			return hair.darkened(0.45)
	return skin


func _anchor(n: String) -> Vector3:
	return _model.anchors[n].pos


# ------------------------------------------------------------------ rosto

func _build_face(p: CustomerProfile) -> void:
	# olhões: bolas brancas saltadas, quase encostadas, com pupila pretinha que olha em volta
	var er := EYE_R
	var ecs: Array[Vector3] = [_anchor("eye_l"), _anchor("eye_r")]
	_eye_x = ecs[1].x
	_eye_y = ecs[1].y
	_brow_y = brow_l.position.y
	_mouth_y = mouth.position.y
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var ec := ecs[i]
		var white := Mats.sphere(head, er, ec, Color(0.98, 0.98, 0.96), false, Vector3(1.0, 1.12, 0.78))
		white.material_override = Mats.plastic_mat(Color(0.98, 0.98, 0.96), 0.25)
		white.name = "EyeWhite"
		var look := Node3D.new()
		look.position = ec
		head.add_child(look)
		var front := er * 0.78
		Mats.sphere(look, 0.017, Vector3(0, 0, -front + 0.002), Color(0.05, 0.04, 0.04), false, Vector3(1.0, 1.1, 0.5))
		Mats.sphere(look, 0.0045, Vector3(0.006, 0.007, -front - 0.004), Color.WHITE, false)
		# pálpebra de cima: escondida em cima do olho; desce para piscar
		var lid := Mats.sphere(head, er * 1.04, ec + Vector3(0, 0.004, -0.002), skin.darkened(0.06), false)
		# mais saliente que o olho E que a pupila (z 0.98), senão a bolinha preta aparecia
		# por cima da pálpebra fechada
		_lid_z = 0.86 if p.body == CustomerProfile.Body.FALANTE else 0.98
		lid.scale = Vector3(1.05, 0.2, _lid_z)
		lid.position.y = _eye_y + er * 0.95
		lid.visible = false
		lid.material_override = face_mat
		var lash := Mats.sphere(head, er, ec + Vector3(0, 0, -0.002), INK, false, Vector3(1.0, 0.04, 1.0))
		lash.visible = false
		# pálpebra de baixo: escondida; sobe para "apertar" o olho (sorriso, raiva)
		var low := Mats.sphere(head, er * 1.02, ec + Vector3(0, -er * 0.8, -0.002), skin, false, Vector3(1.05, 0.2, 0.84))
		low.material_override = face_mat
		low.visible = false
		# maçã do rosto que só aparece no sorriso (bochecha levantada)
		var apple := Mats.sphere(head, 0.045, ec + Vector3(side * 0.03, -er * 1.3, 0.03), skin, false, Vector3(1.2, 0.8, 0.5))
		apple.material_override = face_mat
		apple.visible = false
		if p.body == CustomerProfile.Body.FOFOQUEIRA:
			# sombra azul: é a própria pálpebra pintada (desce e sobe junto com o olho)
			_made_up = true
			lid.material_override = Mats.plastic_mat(Color(0.45, 0.6, 0.95))
		if i == 0:
			pupil_l = look
			lid_l = lid
			lash_l = lash
			lower_lid_l = low
			apple_l = apple
		else:
			pupil_r = look
			lid_r = lid
			lash_r = lash
			lower_lid_r = low
			apple_r = apple
	# bochechas coradas (aparecem com a bebedeira)
	for n in ["cheek_l", "cheek_r"]:
		var cheek := Mats.sphere(head, 0.045, _anchor(n) + Vector3(0, 0, -0.004), Color.WHITE, false, Vector3(1.0, 0.6, 0.3))
		cheek.material_override = cheek_mat
		cheek.set_meta("no_highlight", true)
	# interior da boca: fundo escuro, língua e dentes (os lábios vêm do modelo)
	mouth_mesh = Mats.sphere(mouth, 0.042, Vector3.ZERO, Color(0.3, 0.07, 0.08), false, Vector3(1.4, 0.35, 0.5))
	Mats.sphere(mouth_mesh, 0.028, Vector3(0, -0.02, -0.008), Color(0.9, 0.4, 0.45), false)
	teeth = Node3D.new()
	teeth.position = Vector3(0, 0.008, -0.012)
	mouth.add_child(teeth)
	Mats.box(teeth, Vector3(0.05, 0.012, 0.018), Vector3.ZERO, Color.WHITE, false)
	if p.body == CustomerProfile.Body.MALANDRO:
		Mats.box(teeth, Vector3(0.012, 0.0125, 0.019), Vector3(0.016, 0.0, -0.0005), Color(1.0, 0.8, 0.2), false)
	if p.body == CustomerProfile.Body.FOFOQUEIRA:
		mouth_mesh.material_override = Mats.plastic_mat(Color(0.45, 0.05, 0.1))
	if p.body == CustomerProfile.Body.FALANTE:
		# lentes dos óculos (a armação vem do modelo)
		for ec: Vector3 in ecs:
			var glass := Mats.cylinder(head, _eye_x * 0.9, 0.003, Vector3(ec.x, ec.y, ec.z - EYE_R * 0.8 - 0.008), Color(0.8, 0.9, 1.0), false)
			glass.material_override = Mats.glass(Color(0.8, 0.9, 1.0), 0.22)
			glass.rotation_degrees.x = 90
			glass.set_meta("no_highlight", true)


func _build_extras(p: CustomerProfile) -> void:
	match p.body:
		CustomerProfile.Body.FOFOQUEIRA:
			# leque na mão esquerda
			prop = Node3D.new()
			prop.name = "Fan"
			prop.position = Vector3(0.05, -0.08, -0.02)
			hand_l.add_child(prop)
			var fan := MeshInstance3D.new()
			var pts := PackedVector2Array([Vector2(0, 0)])
			for i in 13:
				var a := lerpf(-0.95, 0.95, i / 12.0) - PI / 2.0
				pts.append(Vector2(cos(a), sin(a)) * (1.0 if i % 2 == 0 else 0.93))
			fan.mesh = Mats.flat_polygon_mesh(pts, 0.14)
			fan.material_override = Mats.unshaded(Color(0.95, 0.35, 0.5))
			fan.rotation = Vector3(0, PI / 2.0, PI)
			prop.add_child(fan)
			var ribs := MeshInstance3D.new()
			var rp := PackedVector2Array([Vector2(0, 0)])
			for i in 13:
				var a := lerpf(-0.95, 0.95, i / 12.0) - PI / 2.0
				rp.append(Vector2(cos(a), sin(a)) * 0.35)
			ribs.mesh = Mats.flat_polygon_mesh(rp, 0.14)
			ribs.material_override = Mats.unshaded(Color(0.45, 0.25, 0.12))
			ribs.rotation = Vector3(0, PI / 2.0, PI)
			ribs.position.x = 0.001
			prop.add_child(ribs)
		CustomerProfile.Body.UNIVERSITARIO:
			Mats.label3d(torso, "UFPZ", _anchor("ufpz"), 40, Color(1, 1, 1), 0).rotation.y = PI


# ------------------------------------------------------------------ arquivo

## Lê (uma vez por perfil) o modelo esculpido: nós, âncoras, cores fixas e malhas.
static func load_model(id: String, dir := DATA_DIR) -> Dictionary:
	if _models.has(id):
		return _models[id]
	var raw := FileAccess.get_file_as_bytes(dir + id + ".bin")
	assert(not raw.is_empty(), "Modelo de freguês ausente: rode tools/bake_customers.py")
	var r := _Reader.new(raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP))
	# A leitura fica fora do assert: build de lançamento remove o assert inteiro, e sem
	# ela o leitor não avança os 4 bytes do cabeçalho.
	var magic := r.bytes(4).get_string_from_ascii()
	assert(magic == "PGC1", "Modelo de freguês em formato desconhecido: %s" % id)
	var model := {"nodes": [], "anchors": {}, "fixed": [], "parts": []}
	for i in r.u16():
		var n := {"name": r.str8(), "parent": r.s16(), "bone": r.u8() == 1}
		n.xform = _xform(r.floats(12))
		n.bind = _xform(r.floats(12))
		model.nodes.append(n)
	for i in r.u16():
		var a_name := r.str8()
		var node := r.s16()
		var f := r.floats(6)
		model.anchors[a_name] = {"node": node, "pos": Vector3(f[0], f[1], f[2]), "normal": Vector3(f[3], f[4], f[5])}
	for i in r.u16():
		var e := {"group": r.str8()}
		var f := r.floats(2)
		e.emission = f[0]
		e.rough = f[1]
		var colors := []
		for k in r.u8():
			var c := r.floats(3)
			colors.append(Color(c[0], c[1], c[2]))
		e.colors = colors
		model.fixed.append(e)
	for i in r.u16():
		var part := {"name": r.str8(), "node": r.s16(), "skinned": r.u8() == 1}
		var mesh := ArrayMesh.new()
		var regions := PackedInt32Array()
		for s in r.u8():
			regions.append(r.u8())
			var nv := r.u32()
			var ni := r.u32()
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = _vec3(r.floats(nv * 3))
			arrays[Mesh.ARRAY_NORMAL] = _vec3(r.floats(nv * 3))
			if part.skinned:
				arrays[Mesh.ARRAY_BONES] = r.ints(nv * 4)
				arrays[Mesh.ARRAY_WEIGHTS] = r.floats(nv * 4)
			arrays[Mesh.ARRAY_INDEX] = r.ints(ni)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		part.mesh = mesh
		part.regions = regions
		model.parts.append(part)
	_models[id] = model
	return model


static func _xform(f: PackedFloat32Array) -> Transform3D:
	return Transform3D(Basis(Vector3(f[0], f[1], f[2]), Vector3(f[3], f[4], f[5]), Vector3(f[6], f[7], f[8])),
		Vector3(f[9], f[10], f[11]))


static func _vec3(f: PackedFloat32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(f.size() / 3)
	for i in out.size():
		out[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	return out


class _Reader:
	var b: PackedByteArray
	var o := 0

	func _init(data: PackedByteArray) -> void:
		b = data

	func bytes(n: int) -> PackedByteArray:
		o += n
		return b.slice(o - n, o)

	func u8() -> int:
		o += 1
		return b.decode_u8(o - 1)

	func u16() -> int:
		o += 2
		return b.decode_u16(o - 2)

	func s16() -> int:
		o += 2
		return b.decode_s16(o - 2)

	func u32() -> int:
		o += 4
		return b.decode_u32(o - 4)

	func str8() -> String:
		return bytes(u8()).get_string_from_utf8()

	func floats(n: int) -> PackedFloat32Array:
		return bytes(n * 4).to_float32_array()

	func ints(n: int) -> PackedInt32Array:
		return bytes(n * 4).to_int32_array()


# ------------------------------------------------------------------ expressão

## Aplica as cores e a "cara" da embriaguez (0..1).
func apply_drunk_look(f: float, flush: float) -> void:
	var skin_now := _base_skin.lerp(Color(0.9, 0.3, 0.25), clampf(flush * 0.4, 0.0, 0.4))
	face_mat.albedo_color = skin_now
	# bochecha e nariz coram a partir da cor da própria pele (um rosado, não uma mancha)
	var blush := skin_now.lerp(Color(1.0, 0.32, 0.36), 0.75)
	cheek_mat.albedo_color = Color(blush.r, blush.g, blush.b, clampf(f * 0.5 + flush * 0.3, 0.0, 0.5))
	nose_mat.albedo_color = skin_now.lerp(Color(0.95, 0.25, 0.25), clampf(f * 0.8, 0.0, 0.8))


## Expressão do rosto (0..1 cada). Só visual: quem decide o humor é o CustomerController.
## Feliz: maçãs sobem, olhos apertados por baixo, cantos da boca para cima.
## Bravo: olhos apertados, sobrancelhas tortas, boca prensada e caída de lado.
## Bêbado: pálpebras desiguais, uma sobrancelha erguida, boca torta e meio aberta.
func set_expression(happy: float, angry: float, drunk: float) -> void:
	_x_happy = clampf(happy, 0.0, 1.0)
	_x_angry = clampf(angry, 0.0, 1.0)
	_x_drunk = clampf(drunk, 0.0, 1.0)
	var low := clampf(_x_happy * 0.6 + _x_angry * 0.35, 0.0, 1.0)
	for l: MeshInstance3D in [lower_lid_l, lower_lid_r]:
		l.visible = low > 0.04
		l.scale.y = lerpf(0.2, 0.5, low)
		l.position.y = _eye_y - EYE_R * 0.8 + low * EYE_R * 0.3
	for a: MeshInstance3D in [apple_l, apple_r]:
		a.visible = _x_happy > 0.05
		a.scale = Vector3(1.2, 0.8, 0.5) * lerpf(0.4, 1.0, _x_happy)
		a.position.y = _eye_y - EYE_R * 1.3 + _x_happy * 0.01


## lid = 0 aberto … 1 fechado
func set_eyelids(lid: float) -> void:
	# bravo aperta por cima; bêbado deixa um olho mais caído que o outro
	var base := lid + _x_angry * 0.22
	var sides := [clampf(base + _x_drunk * 0.14, 0.0, 1.0), clampf(base - _x_drunk * 0.06, 0.0, 1.0)]
	var lids: Array[MeshInstance3D] = [lid_l, lid_r]
	var lashes: Array[MeshInstance3D] = [lash_l, lash_r]
	for i in 2:
		var l := lids[i]
		var v: float = sides[i]
		if _made_up:
			v = maxf(v, 0.2) # a sombra fica sempre um pouco à mostra
		l.visible = v > 0.04
		l.scale.y = lerpf(0.2, 1.25, v)
		l.position.y = lerpf(_eye_y + EYE_R * 0.95, _eye_y + 0.004, v)
		# bravo: pálpebra um pouco inclinada para dentro (olhar de raiva); fechando o olho
		# ela endireita, senão sobrava uma fresta de olho de um lado
		l.rotation.z = (-1.0 if i == 0 else 1.0) * _x_angry * 0.2 * (1.0 - v)
		# cílios: um risco escuro na beirada da pálpebra, NA superfície dela (largura e
		# saliência saem do corte da pálpebra e do olho naquela altura, para o risco não
		# passar do olho nem ficar solto). Só aparece com o olho bem fechado (ou sempre,
		# em quem usa delineado).
		var half := EYE_R * 1.04 * l.scale.y
		var edge := l.position.y - half
		var y := maxf(edge + half * 0.12, _eye_y - EYE_R * 0.42)
		var lid_cut := sqrt(maxf(0.0, 1.0 - pow((y - l.position.y) / half, 2.0)))
		var eye_cut := sqrt(maxf(0.0, 1.0 - pow((y - _eye_y) / (EYE_R * 1.12), 2.0)))
		var lash := lashes[i]
		lash.visible = (v > 0.6 or _made_up) and lid_cut > 0.05
		lash.position.y = y
		lash.rotation.z = l.rotation.z
		lash.scale = Vector3(maxf(eye_cut, 1.09 * lid_cut) * 1.02, 0.04, maxf(0.78 * eye_cut, (_lid_z + 0.01) * 1.04 * lid_cut) * 1.01)
		# a pupila some quando a pálpebra passa por ela (garantia: nunca fica por cima)
		(pupil_l if i == 0 else pupil_r).visible = edge > _eye_y - EYE_R * 0.3


func set_brows(angle: float, raise: float) -> void:
	brow_l.rotation.z = -angle
	brow_r.rotation.z = angle
	# assimetria cartunesca: bravo ergue uma; bêbado ergue a outra ("hã?")
	brow_l.position.y = _brow_y + raise + _x_drunk * 0.022 - _x_angry * 0.006
	brow_r.position.y = _brow_y + raise + _x_angry * 0.012 - _x_drunk * 0.006
	brow_l.rotation.z -= _x_drunk * 0.2


func set_mouth(open: float, smile: float) -> void:
	smile = clampf(smile + _x_happy * 0.5 - _x_angry * 0.7, -1.0, 1.0)
	# bravo prensa a boca (a não ser falando); bêbado deixa meio aberta
	open = clampf(maxf(open * (1.0 - _x_angry * 0.4), _x_drunk * 0.35 + maxf(smile, 0.0) * 0.4), 0.0, 1.0)
	var h := 0.3 + open * 1.1
	mouth_mesh.scale = Vector3(1.4 + smile * 0.3, h, 0.5)
	# dentes só com a boca aberta, e nunca mais largos que ela (não vazam pelos cantos)
	teeth.visible = open > 0.12
	teeth.scale = Vector3(clampf(0.7 + smile * 0.3 + open * 0.3, 0.6, 1.1), clampf(open * 1.5, 0.3, 1.0), 1.0)
	mouth.position.y = _mouth_y - open * 0.015
	# boca torta: bêbado (sorriso de lado) e bravo (cantinho caído)
	mouth.rotation.z = _x_drunk * 0.2 - _x_angry * 0.1
	mouth.position.x = _x_drunk * 0.012
	# sorriso: o de baixo faz o "U" e o de cima acompanha de leve; cara feia: o de cima faz o "∩"
	var up := smile * (0.3 if smile > 0.0 else 0.6)
	var down := smile * (0.55 if smile > 0.0 else 0.15)
	lip_up_l.rotation.z = -up
	lip_up_r.rotation.z = up
	lip_low.position.y = -0.05 * h - 0.004
	lip_low_l.rotation.z = -down
	lip_low_r.rotation.z = down


func look_pupils(offset: Vector2) -> void:
	pupil_l.position.x = -_eye_x + offset.x * 0.022
	pupil_r.position.x = _eye_x + offset.y * 0.022
