class_name NeonRays
extends Control
## Raios girando a partir do centro (o brilho por trás da garrafa rara e do aviso de
## ABSINTO). `strength` (0..1) é a opacidade geral.

var color := Color(0.3, 1.0, 0.2)
var strength := 1.0
var rays := 14
var speed := 0.6
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if not is_visible_in_tree() or strength <= 0.0:
		return
	_t += delta
	queue_redraw()


func _draw() -> void:
	if strength <= 0.0:
		return
	var c := size / 2.0
	var r := size.length()
	var step := TAU / rays
	for i in rays:
		var a := _t * speed + i * step
		var w := step * (0.22 + 0.06 * sin(_t * 3.0 + i))
		var pts := PackedVector2Array([c, c + Vector2(cos(a - w), sin(a - w)) * r, c + Vector2(cos(a + w), sin(a + w)) * r])
		var far := Color(color, 0.0)
		draw_polygon(pts, PackedColorArray([Color(color, 0.55 * strength), far, far]))
