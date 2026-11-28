class_name AbsintoFx
extends Control
## A animação de tela do ABSINTO: um clarão verde neon com raios e o letreirão quando a
## garrafa rara é aberta, e depois, enquanto a hora do absinto dura, as bordas da tela
## pulsando em verde com a contagem regressiva.

const NEON := Color(0.3, 1.0, 0.2)
const VIGNETTE := """
shader_type canvas_item;
uniform float forca = 0.0;
void fragment() {
	vec2 p = UV - 0.5;
	float d = length(p) * 1.5;
	float pulse = 0.75 + 0.25 * sin(TIME * 5.0);
	// fumaça verde subindo pelas bordas
	float smoke = 0.5 + 0.5 * sin(UV.x * 18.0 + TIME * 1.3) * sin(UV.y * 11.0 - TIME * 2.1);
	COLOR = vec4(0.25, 1.0, 0.2, smoothstep(0.45, 1.05, d + smoke * 0.08) * forca * pulse);
}
"""

var _vignette: ColorRect
var _vmat: ShaderMaterial
var _flash: ColorRect
var _rays: NeonRays
var _big: Label
var _timer: Label
var _on := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette = ColorRect.new()
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = VIGNETTE
	_vmat = ShaderMaterial.new()
	_vmat.shader = sh
	_vignette.material = _vmat
	_vignette.visible = false
	add_child(_vignette)
	_rays = NeonRays.new()
	_rays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rays.strength = 0.0
	_rays.speed = 1.4
	add_child(_rays)
	_flash = ColorRect.new()
	_flash.color = Color(NEON, 0.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_big = UiTheme.outlined(UiTheme.label("ABSINTO!!!", 150, NEON), Color(0.02, 0.12, 0.02), 26)
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_big.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big.visible = false
	add_child(_big)
	_timer = UiTheme.outlined(UiTheme.label("", 34, NEON), Color(0.02, 0.12, 0.02), 10)
	_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_timer.offset_top = 112.0
	_timer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer.visible = false
	add_child(_timer)


## A garrafa rara foi aberta: clarão, raios, letreirão e as bordas verdes ligadas.
func start() -> void:
	_on = true
	_vignette.visible = true
	_timer.visible = true
	_flash.color.a = 0.85
	_rays.strength = 1.0
	_big.visible = true
	_big.modulate.a = 1.0
	_big.pivot_offset = size / 2.0
	_big.scale = Vector2(0.1, 0.1)
	_big.rotation = -0.25
	AudioManager.play("glass_break", 0.6)
	AudioManager.play("correct", 0.5)
	AudioManager.play("coin", 0.5)
	var tw := create_tween().set_parallel(true)
	tw.tween_method(_set_force, 0.0, 1.0, 0.6)
	tw.tween_property(_flash, "color:a", 0.0, 0.9).set_ease(Tween.EASE_OUT)
	tw.tween_property(_big, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_big, "rotation", 0.06, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_rays, "strength", 0.0, 0.8).set_delay(1.6)
	tw.tween_property(_big, "modulate:a", 0.0, 0.5).set_delay(1.9)
	tw.chain().tween_callback(func() -> void: _big.visible = false)


func stop() -> void:
	if not _on:
		return
	_on = false
	_timer.visible = false
	var tw := create_tween()
	tw.tween_method(_set_force, 1.0, 0.0, 0.8)
	tw.tween_callback(func() -> void: _vignette.visible = false)


func _set_force(v: float) -> void:
	_vmat.set_shader_parameter("forca", v)


func _process(_delta: float) -> void:
	if not _on:
		return
	if _big.visible:
		_big.rotation += sin(Time.get_ticks_msec() * 0.02) * 0.002
	var left := ShiftPerks.absinto_left
	_timer.text = tr("HORA DO ABSINTO!  %ds") % ceili(left) if left > 0.0 else "ÚLTIMAS DOSES DE ABSINTO!"
	_timer.pivot_offset = _timer.size / 2.0
	_timer.scale = Vector2.ONE * (1.0 + 0.05 * sin(Time.get_ticks_msec() * 0.008))
