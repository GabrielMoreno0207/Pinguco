extends SceneTree
## Grava tools/blender/data/game_data.json com o que os scripts do Blender precisam saber
## do jogo: as bebidas (cor, letra, símbolo, recipiente) e o contorno de cada símbolo.
## Assim o rótulo modelado no Blender é igual à ficha que aparece na tela.
##
##   godot --headless --path . --script tools/godot/dump_blender_data.gd
##
## Rode de novo (e depois o tools/blender/model_drinks.py) quando mudar o catálogo de
## bebidas em BeverageDatabase ou um desenho em SymbolShapes.

const OUT := "res://tools/blender/data/game_data.json"


func _init() -> void:
	var catalog: Array = (load("res://scripts/systems/beverage_database.gd") as GDScript).get_script_constant_map()["CATALOG"]
	var vessels := BeverageData.Vessel.keys()
	var bevs := []
	var symbols := {}
	for e: Dictionary in catalog:
		bevs.append({
			"id": String(e.id), "name": e.display_name, "letter": e.letter, "symbol": String(e.symbol),
			"color": _rgb(e.color), "bottle_color": _rgb(e.bottle_color),
			"vessel": String(vessels[e.vessel]).to_lower(), "station": String(e.station),
			"food": int(e.get("category", BeverageData.Category.DRINK)) == BeverageData.Category.FOOD,
			"price": e.price,
		})
		symbols[String(e.symbol)] = {
			"fill": _pts(SymbolShapes.polygon(e.symbol)),
			"outline": _pts(SymbolShapes.outline_polygon(e.symbol)),
		}
	var data := {
		"beverages": bevs, "symbols": symbols,
		"colors": {"ink": _rgb(UiTheme.INK), "paper": _rgb(UiTheme.PAPER), "mustard": _rgb(UiTheme.MUSTARD),
			"red": _rgb(UiTheme.RED), "chalk": _rgb(UiTheme.CHALK), "cream": _rgb(UiTheme.CREAM)},
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	print("gravado: ", ProjectSettings.globalize_path(OUT), " (", bevs.size(), " bebidas)")
	quit()


func _rgb(c: Color) -> Array:
	return [snappedf(c.r, 0.0001), snappedf(c.g, 0.0001), snappedf(c.b, 0.0001)]


func _pts(poly: PackedVector2Array) -> Array:
	var out := []
	for p in poly:
		out.append([snappedf(p.x, 0.0001), snappedf(p.y, 0.0001)])
	return out
