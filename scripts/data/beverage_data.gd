class_name BeverageData
extends Resource
## Definição de uma bebida. Instâncias são registradas no BeverageDatabase.
## Cor, letra e símbolo são pistas redundantes: nenhuma depende só da cor.
## Salgados usam o mesmo recurso (category = FOOD): força negativa = deixa o freguês sóbrio.

enum Vessel { BOTTLE, LONGNECK, JAR, CAN, WINE, SQUARE, POT, PLATE, FLASK }
enum Category { DRINK, FOOD }

@export var id: StringName = &""
@export var category: Category = Category.DRINK
@export var display_name: String = ""
@export var color: Color = Color.WHITE
## Cor do rótulo/garrafa (pode diferir do líquido, ex.: pinga em garrafa verde-clara).
@export var bottle_color: Color = Color.WHITE
@export var letter: String = "?"
## Chave de SymbolShapes (star, diamond, circle, lemon, heart, bolt, flame, crown, sun,
## moon, drop, leaf, coxinha, pastel).
@export var symbol: StringName = &"circle"
@export var vessel: Vessel = Vessel.BOTTLE
## Segundos segurando E para servir/preparar.
@export var prep_time: float = 1.0
## Quanto sobe a embriaguez (antes do multiplicador do perfil do cliente).
@export var strength: float = 20.0
@export var price: int = 8
## Gírias usadas por clientes mais bêbados (o nome formal é usado quando sóbrios).
@export var slang: PackedStringArray = []
## Artigo para frases ("uma cerveja", "um vinho").
@export var article: String = "uma"
## Verbo da preparação mostrado ao jogador ("Servindo", "Amassando limão").
@export var prep_verb: String = "Servindo"
## Onde o dispenser fica no cenário: "fridge", "shelf", "counter", "snack".
@export var station: StringName = &"shelf"
## Bebida de evento (o absinto da garrafa rara): fica fora do cardápio, das prateleiras e
## do gosto dos fregueses; só aparece quando o evento dela acontece (ver ShiftPerks).
@export var special := false


func is_food() -> bool:
	return category == Category.FOOD


## Nome na língua do jogo (o display_name é o português, que é a chave da tradução).
func local_name() -> String:
	return TranslationServer.translate(display_name)


func local_prep_verb() -> String:
	return TranslationServer.translate(prep_verb)
