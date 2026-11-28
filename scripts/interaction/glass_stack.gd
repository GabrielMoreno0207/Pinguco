class_name GlassStack
extends Interactable
## Pilha de copos americanos no balcão. Estoque infinito (é protótipo, o patrão é rico).

var visual: Node3D


func _ready() -> void:
	visual = get_node("Visual") as Node3D
	highlight_root = visual


func get_prompt(player: PlayerController) -> String:
	if player.held.is_empty():
		return "Pegar copo"
	if player.held.is_empty_glass():
		return "Guardar copo"
	return ""


func get_hint(player: PlayerController) -> String:
	if not player.held.is_empty():
		return "Copos  (mãos ocupadas)"
	return ""


func interact(player: PlayerController) -> void:
	if player.held.is_empty():
		player.set_held(HeldItem.glass())
		AudioManager.play_at("clink", global_position)
	elif player.held.is_empty_glass():
		player.set_held(HeldItem.empty())
		AudioManager.play_at("clink", global_position, 0.9, -4.0)
