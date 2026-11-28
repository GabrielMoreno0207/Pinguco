class_name TrashBin
extends Interactable
## Pia/lixeira: descarta o copo (ou devolve a garrafa). Q faz o mesmo de qualquer lugar.


func _ready() -> void:
	highlight_root = get_node("Visual") as Node3D


func get_prompt(player: PlayerController) -> String:
	match player.held.kind:
		HeldItem.Kind.GLASS, HeldItem.Kind.FOOD:
			return "Jogar fora"
		HeldItem.Kind.BOTTLE:
			return tr("Devolver %s") % player.held.beverage.local_name()
	return ""


func interact(player: PlayerController) -> void:
	player.discard_held()
