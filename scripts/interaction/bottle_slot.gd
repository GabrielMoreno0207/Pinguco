class_name BottleSlot
extends Interactable
## Um lugar onde uma garrafa pode morar (geladeira, prateleira ou bancada).
## Fora do expediente o jogador leva garrafas de um lugar para outro; o arranjo é salvo
## no BarProgress e recriado no próximo turno.

const SCENE := "res://scenes/interactables/bottle_slot.tscn"

@export var id: StringName
## Nome do móvel para o prompt ("geladeira", "prateleira", "bancada").
@export var area_name := ""
var occupant: BottleDispenser

var _marker: Node3D
var _player: PlayerController


func _ready() -> void:
	_marker = get_node("Marker") as Node3D
	_marker.visible = false
	highlight_root = _marker
	# garrafa que já vem da cena em cima deste lugar
	for c in get_children():
		if c is BottleDispenser and occupant == null:
			occupant = c
			c.slot = self
			collision_layer = 0


func place(d: BottleDispenser) -> void:
	if d.slot and d.slot != self and d.slot.occupant == d:
		d.slot.occupant = null
	occupant = d
	d.slot = self
	if d.get_parent() != self:
		if d.get_parent():
			d.get_parent().remove_child(d)
		add_child(d)
	d.position = Vector3.ZERO
	# a área vazia só existe para o raycast quando não tem garrafa em cima
	collision_layer = 0
	BarProgress.set_slot(d.beverage.id, id)


func _process(_delta: float) -> void:
	if occupant and occupant.slot != self:
		occupant = null
	collision_layer = 0 if occupant else LAYER
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	_marker.visible = occupant == null and _can_receive(_player)


func _can_receive(player: PlayerController) -> bool:
	return player != null and GameManager.is_closed() and player.held.is_bottle() \
		and player.held.source is BottleDispenser


func get_prompt(player: PlayerController) -> String:
	if occupant == null and _can_receive(player):
		return tr("Guardar %s aqui (%s)") % [player.held.beverage.local_name(), tr(area_name)]
	return ""


func interact(player: PlayerController) -> void:
	if not _can_receive(player) or occupant:
		return
	var d := player.held.source as BottleDispenser
	place(d)
	player.set_held(HeldItem.empty())
	d.set_taken(false)
	BarProgress.save_layout()
