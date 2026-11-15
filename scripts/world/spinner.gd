class_name Spinner
extends Node3D
## Gira sem parar em torno do eixo y (pás do ventilador, discos do DJ).

## Radianos por segundo.
@export var speed := 5.0


func _process(delta: float) -> void:
	rotation.y += speed * delta
