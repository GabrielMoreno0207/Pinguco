class_name SnackTray
extends Interactable
## Bandeja de salgados dentro da estufa. Pegar = salgado no pratinho, pronto pra entregar.
## Salgado mata a fome do freguês mas CORTA O PORRE (embriaguez cai) — use com moderação.

## Qual salgado é (id do BeverageDatabase).
@export var beverage_id: StringName
var beverage: BeverageData
var visual: Node3D


func _ready() -> void:
	beverage = BeverageDatabase.get_beverage(beverage_id)
	visual = get_node("Visual") as Node3D
	highlight_root = visual


func get_prompt(player: PlayerController) -> String:
	if player.held.is_empty():
		return "Pegar %s" % beverage.display_name
	if player.held.is_food() and player.held.beverage == beverage:
		return "Devolver %s" % beverage.display_name
	return ""


func get_hint(player: PlayerController) -> String:
	if not player.held.is_empty():
		return "%s  (mãos ocupadas)" % beverage.display_name
	return "Salgado corta o porre!"


func interact(player: PlayerController) -> void:
	if player.held.is_empty():
		player.set_held(HeldItem.food(beverage, self))
		AudioManager.play_at("clink", global_position, 0.7, -4.0)
	elif player.held.is_food() and player.held.beverage == beverage:
		player.set_held(HeldItem.empty())
