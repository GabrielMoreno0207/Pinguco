class_name BarLocations
extends RefCounted
## Os pontos onde o Pinguço pode ter bar. Cada um é um bar novo: tema visual completo
## (paredes, piso, móveis, decoração, vista lá de fora) e economia própria.
## A área de trabalho atrás do balcão tem sempre o mesmo formato, então a jogabilidade
## e os testes não dependem do ponto.

const ORDER: Array[StringName] = [&"boteco", &"praia", &"rooftop"]
## Saves antigos: a choperia saiu do jogo e quem estava lá vai para o 2º ponto.
const LEGACY := {&"choperia": &"praia"}

const DATA := {
	&"boteco": {
		"name": "Bar do Pinguço",
		"place": "Vila Esperança",
		"subtitle": "desde 1987  •  gelada de verdade",
		"blurb": "O buteco de bairro onde tudo começou: mesa de bar, sinuca e fiado proibido.",
		# requisitos para mudar PARA este ponto
		"min_day": 1, "min_reforms": 0, "cost": 0,
		# o que deixa este ponto difícil (ver BarChallenge)
		"challenge": {"id": &"jogo", "name": "Dia de jogo",
			"desc": "Quando sai gol na TV, todo mundo no balcão pede junto: rodada geral!"},
		# economia
		"price_mult": 1.0, "cost_mult": 1.0, "base_seats": 4, "spawn_mult": 1.0,
		# visual
		"wall": {"tile_a": Color(0.93, 0.95, 0.92), "tile_b": Color(0.35, 0.7, 0.62),
			"paint": Color(0.98, 0.84, 0.45), "stripe": Color(0.16, 0.5, 0.36), "tile_top": 1.25},
		"wall_new": {"tile_a": Color(0.97, 0.98, 0.96), "tile_b": Color(0.22, 0.62, 0.78),
			"paint": Color(1.0, 0.68, 0.36), "stripe": Color(0.12, 0.36, 0.6), "tile_top": 1.25},
		"floor": {"pattern": 0},
		"floor_new": {"pattern": 1, "a": Color(0.92, 0.9, 0.84), "b": Color(0.62, 0.14, 0.12)},
		"counter_tile": [Color(0.18, 0.5, 0.38), Color(0.24, 0.6, 0.45)],
		"wood": Color(0.55, 0.3, 0.16), "wood_dark": Color(0.36, 0.19, 0.1),
		"ceiling": Color(0.5, 0.32, 0.2),
		"fridge": Color(0.85, 0.15, 0.15), "fridge_label": "GELADA",
		"stool": Color(0.85, 0.15, 0.15),
		"ambient": Color(0.85, 0.62, 0.45), "fog": Color(0.55, 0.38, 0.25),
		"outside": 0, "sidewalk": Color(0.45, 0.45, 0.48),
		"sign_bg": Color(0.12, 0.08, 0.16), "sign_fg": Color(1.6, 1.15, 0.45), "sign_sub": Color(1.6, 0.6, 0.8),
		"posters": [
			["FIADO?\nSÓ AMANHÃ!", Color(1.0, 0.95, 0.75), Color(0.86, 0.2, 0.2)],
			["PROIBIDO\nFALAR DE\nPOLÍTICA", Color(0.98, 0.85, 0.3), Color(0.16, 0.09, 0.06)],
			["TEM\nTORRESMO", Color(0.95, 0.4, 0.2), Color(1.0, 0.98, 0.9)],
			["CERVEJA\nESTUPIDAMENTE\nGELADA", Color(0.2, 0.45, 0.85), Color(1.0, 0.98, 0.9)],
			["PENDURA\nNÃO!", Color(0.95, 0.95, 0.9), Color(0.86, 0.2, 0.2)],
		],
	},
	&"praia": {
		"name": "Pinguço Beach Club",
		"place": "Orla da praia",
		"subtitle": "pé na areia  •  sol, mar e caipirinha",
		"blurb": "Quiosque de palha pé na areia, com o mar dos dois lados. Preços 50% maiores.",
		"min_day": 5, "min_reforms": 3, "cost": 1200,
		"price_mult": 1.5, "cost_mult": 1.6, "base_seats": 5, "spawn_mult": 0.9,
		"challenge": {"id": &"calor", "name": "Sol de rachar",
			"desc": "Drinque pronto esquenta em 20 s fora do gelo. Quente, o freguês devolve!"},
		"wall": {"tile_a": Color(0.95, 0.92, 0.82), "tile_b": Color(0.42, 0.78, 0.82),
			"paint": Color(0.98, 0.94, 0.86), "stripe": Color(0.15, 0.55, 0.65), "tile_top": 1.1},
		"wall_new": {"tile_a": Color(1.0, 0.97, 0.9), "tile_b": Color(1.0, 0.55, 0.42),
			"paint": Color(0.6, 0.9, 0.92), "stripe": Color(1.0, 0.75, 0.25), "tile_top": 1.1},
		"floor": {"pattern": 3, "a": Color(0.93, 0.82, 0.6), "b": Color(0.85, 0.72, 0.5)},
		"floor_new": {"pattern": 2, "a": Color(0.72, 0.55, 0.38), "b": Color(0.64, 0.47, 0.32)},
		"counter_tile": [Color(0.12, 0.55, 0.62), Color(0.95, 0.95, 0.9)],
		"wood": Color(0.78, 0.62, 0.4), "wood_dark": Color(0.55, 0.4, 0.24),
		"ceiling": Color(0.78, 0.65, 0.38),
		"fridge": Color(0.1, 0.6, 0.68), "fridge_label": "GELADA",
		"stool": Color(1.0, 0.55, 0.3),
		"ambient": Color(0.75, 0.72, 0.8), "fog": Color(0.3, 0.32, 0.45),
		"outside": 2, "sidewalk": Color(0.9, 0.8, 0.58),
		"sign_bg": Color(0.06, 0.2, 0.26), "sign_fg": Color(0.6, 1.6, 1.7), "sign_sub": Color(1.7, 0.9, 0.5),
		"posters": [
			["ÁGUA DE\nCOCO\nGELADA", Color(0.42, 0.78, 0.4), Color(1.0, 0.98, 0.9)],
			["PROIBIDO\nAREIA NO\nBALCÃO", Color(1.0, 0.75, 0.25), Color(0.16, 0.09, 0.06)],
			["LUAU\nSEXTA", Color(0.06, 0.2, 0.26), Color(0.6, 0.95, 1.0)],
			["CAIPIRINHA\nDE FRUTA\nDA ESTAÇÃO", Color(1.0, 0.55, 0.42), Color(1.0, 0.98, 0.9)],
			["SALVA-VIDAS\nNÃO BEBE", Color(0.95, 0.2, 0.2), Color(1.0, 0.98, 0.9)],
		],
	},
	&"rooftop": {
		"name": "Pinguço Rooftop",
		"place": "Cobertura no Centro",
		"subtitle": "DJ toda noite  •  a cidade aos seus pés",
		"blurb": "Terraço no alto de um prédio do Centro: DJ, luz de balada e a cidade lá embaixo. Preços dobrados.",
		"min_day": 10, "min_reforms": 4, "cost": 3200,
		"price_mult": 2.2, "cost_mult": 2.4, "base_seats": 5, "spawn_mult": 0.8,
		"challenge": {"id": &"balada", "name": "Luz de balada",
			"desc": "No drop do DJ a luz colorida troca a cor dos pedidos: confie na letra e no símbolo."},
		"wall": {"tile_a": Color(0.2, 0.2, 0.24), "tile_b": Color(0.14, 0.14, 0.17),
			"paint": Color(0.16, 0.15, 0.22), "stripe": Color(0.95, 0.3, 0.7), "tile_top": 1.2},
		"wall_new": {"tile_a": Color(0.28, 0.26, 0.34), "tile_b": Color(0.2, 0.18, 0.26),
			"paint": Color(0.12, 0.2, 0.3), "stripe": Color(0.3, 0.9, 1.0), "tile_top": 1.2},
		"floor": {"pattern": 2, "a": Color(0.36, 0.3, 0.27), "b": Color(0.3, 0.25, 0.22)},
		"floor_new": {"pattern": 1, "a": Color(0.85, 0.85, 0.88), "b": Color(0.12, 0.12, 0.14)},
		"counter_tile": [Color(0.12, 0.12, 0.14), Color(0.18, 0.18, 0.2)],
		"wood": Color(0.5, 0.36, 0.24), "wood_dark": Color(0.16, 0.15, 0.17),
		"ceiling": Color(0.2, 0.2, 0.24),
		"fridge": Color(0.12, 0.12, 0.14), "fridge_label": "GELADA",
		"stool": Color(0.95, 0.3, 0.65),
		"ambient": Color(0.62, 0.55, 0.85), "fog": Color(0.2, 0.16, 0.32),
		"outside": 1, "sidewalk": Color(0.32, 0.32, 0.36),
		"sign_bg": Color(0.05, 0.04, 0.09), "sign_fg": Color(1.7, 0.6, 1.4), "sign_sub": Color(0.6, 1.5, 1.8),
		"posters": [
			["DJ
SEXTA E
SÁBADO", Color(0.12, 0.1, 0.2), Color(1.0, 0.4, 0.8)],
			["DRINQUE
AUTORAL", Color(0.95, 0.3, 0.65), Color(1.0, 0.98, 0.9)],
			["NÃO SE
DEBRUCE NO
PARAPEITO", Color(1.0, 0.85, 0.2), Color(0.12, 0.1, 0.2)],
			["HAPPY
HOUR
18H", Color(0.3, 0.9, 1.0), Color(0.12, 0.1, 0.2)],
			["VISTA
PRA CIDADE
GRÁTIS", Color(0.95, 0.95, 0.9), Color(0.5, 0.2, 0.7)],
		],
	},
}


static func get_location(id: StringName) -> Dictionary:
	return DATA.get(id, DATA[&"boteco"])


## O ponto seguinte na escada de mudanças ("" se já está no último).
static func next_after(id: StringName) -> StringName:
	var i := ORDER.find(id)
	return ORDER[i + 1] if i >= 0 and i + 1 < ORDER.size() else &""
