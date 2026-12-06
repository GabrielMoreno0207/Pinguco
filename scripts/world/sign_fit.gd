class_name SignFit
## Faz o texto dos cartazes, placas e lousas caber na peça em que está escrito.
##
## Para cada Label3D do bar procura a placa atrás dele: a menor malha que fica no plano
## do texto (até alguns centímetros de profundidade) e cobre o centro dele. Mede o texto
## já traduzido e acerta o `pixel_size` para ele caber com margem. Quando o texto é o único
## da placa, ele também cresce um pouco se estiver miúdo demais (proporcional à placa).
## Rótulos que flutuam (billboard, marcadores) e os sem placa ficam como estão.
##
## Chame com o bar na árvore e ANTES de juntar as malhas (Bar.merge_static_meshes): as
## placas são lidas na hora e o ajuste acontece no quadro seguinte, quando o Label3D já
## montou o texto.

## Margem entre o texto e a borda da placa (fração do lado menor da placa).
const PAD := 0.09
## Quanto o texto pode crescer, no máximo, quando está sozinho na placa.
const MAX_GROW := 1.35
## O texto só cresce se estiver ocupando menos que isto da placa (nas duas direções).
const GROW_BELOW := 0.6
## Distância máxima (em metros) entre o plano do texto e a frente da placa.
const MAX_DEPTH := 0.12

static var debug := false


static func fit_all(root: Node3D) -> void:
	var jobs: Array = [] # [Label3D, Rect2 da placa no espaço do texto]
	var per_board: Dictionary = {} # id da placa -> quantos textos
	for l: Label3D in root.find_children("*", "Label3D", true, false):
		if l.billboard != BaseMaterial3D.BILLBOARD_DISABLED or l.top_level or l.fixed_size:
			continue
		if l.has_meta("no_fit"):
			continue
		var found := _board_for(l, root)
		if found.is_empty():
			continue
		jobs.append([l, found[0], found[1]])
		per_board[found[1]] = int(per_board.get(found[1], 0)) + 1
	if jobs.is_empty():
		return
	root.get_tree().process_frame.connect(func() -> void:
		for j: Array in jobs:
			# o bar pode ter sido desmontado nesse meio-tempo (testes, troca de ponto)
			if is_instance_valid(j[0]):
				_fit(j[0] as Label3D, j[1], int(per_board[j[2]]) == 1), CONNECT_ONE_SHOT)


## [Rect2 da placa no plano do texto, id da placa] ou [] se não achou.
static func _board_for(l: Label3D, root: Node3D) -> Array:
	var inv := l.global_transform.affine_inverse()
	var best: Rect2
	var best_id := 0
	var best_area := INF
	# a placa costuma ser irmã do texto (ou estar dentro de um irmão)
	var scope: Node = l.get_parent()
	for mi: MeshInstance3D in scope.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var box := _box_in(inv * mi.global_transform, mi.get_aabb())
		# precisa estar logo atrás do texto (ou um tico à frente, nas placas em relevo)
		if box.end.z < -MAX_DEPTH or box.position.z > 0.03:
			continue
		var r := Rect2(box.position.x, box.position.y, box.size.x, box.size.y)
		if r.size.x < 0.05 or r.size.y < 0.03 or not r.has_point(Vector2.ZERO):
			continue
		# uma parede ou chão inteiro não é placa
		if r.size.x > 4.0 or r.size.y > 2.5:
			continue
		var area := r.get_area()
		if area < best_area:
			best_area = area
			best = r
			best_id = mi.get_instance_id()
	return [] if best_area == INF else [best, best_id]


static func _box_in(xf: Transform3D, aabb: AABB) -> AABB:
	var out := AABB(xf * aabb.position, Vector3.ZERO)
	for i in 8:
		out = out.expand(xf * aabb.get_endpoint(i))
	return out


static func _fit(l: Label3D, board: Rect2, alone: bool) -> void:
	var t := l.get_aabb()
	if t.size.x <= 0.0 or t.size.y <= 0.0:
		return
	var pad := clampf(minf(board.size.x, board.size.y) * PAD, 0.012, 0.04)
	var inner := board.grow(-pad)
	var text := Rect2(t.position.x, t.position.y, t.size.x, t.size.y)
	# só mexe em texto que está na placa: se a maior parte dele já fica fora, não é dela
	if text.intersection(board).get_area() < text.get_area() * 0.5:
		return
	# quem já cabe na placa fica onde o cenário pôs (mesmo rente à borda, como o PREPARO
	# do tapete); o que vaza dela, ou é maior que a parte útil (sem a margem), encolhe
	var overflows := not board.grow(0.004).encloses(text) 		or text.size.x > inner.size.x or text.size.y > inner.size.y
	# maior escala (em volta da origem do texto) que mantém o texto dentro da placa
	var s := INF
	if t.end.x > 0.0:
		s = minf(s, inner.end.x / t.end.x)
	if t.position.x < 0.0:
		s = minf(s, inner.position.x / t.position.x)
	if t.end.y > 0.0:
		s = minf(s, inner.end.y / t.end.y)
	if t.position.y < 0.0:
		s = minf(s, inner.position.y / t.position.y)
	if s == INF or s <= 0.0:
		return
	var fill := maxf(t.size.x / inner.size.x, t.size.y / inner.size.y)
	var k := 1.0
	if overflows:
		k = minf(s, 1.0)
	elif alone and fill < GROW_BELOW:
		k = minf(minf(s, MAX_GROW), 0.85 / maxf(fill, 0.01))
		k = maxf(k, 1.0)
	if debug:
		print("[sign_fit] %s  placa %.2fx%.2f  texto %.2fx%.2f  x%.2f" % [l.get_path(), board.size.x,
			board.size.y, t.size.x, t.size.y, k])
	if absf(k - 1.0) > 0.01:
		l.pixel_size *= k
