class_name ResultMoment
extends Control
## The outcome appears large above the table and then flies to its place in the result bar.
## Luck makes the edges of the table glow gold, bad luck darkens them for a moment.

const FONT_SIZE := 132
const HOLD := 0.55

## The visible part of the table.
var area := Rect2()
var _number := UI.label("", "Result")
var _edge := TextureRect.new()
var _target: Label
var _tween: Tween
var _edge_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_edge.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_edge)
	_number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_number)
	stop()


## `animated` is false in quick mode: then the outcome simply appears in its place.
func play(target: Label, tone: Insight.Tone, animated: bool) -> void:
	stop()
	_target = target
	if tone in [Insight.Tone.GREAT, Insight.Tone.BAD]:
		_glow(tone == Insight.Tone.GREAT)
	if not animated or DisplayServer.accessibility_should_reduce_animation() == 1:
		return
	target.modulate.a = 0.0
	_number.text = target.text
	_number.add_theme_font_size_override("font_size", FONT_SIZE if target.text.length() <= 3 else (64 if target.text.length() < 8 else 40))
	var color := get_theme_color({Insight.Tone.GREAT: "brass", Insight.Tone.BAD: "bad"}.get(tone, "ink"), "Palette")
	_number.add_theme_color_override("font_color", color)
	_number.add_theme_color_override("font_outline_color", get_theme_color("paper", "Palette"))
	_number.add_theme_constant_override("outline_size", 22)
	_number.reset_size()
	_number.pivot_offset = _number.size / 2.0
	_number.position = area.get_center() - _number.size / 2.0
	_number.scale = Vector2.ONE * 0.4
	_number.modulate.a = 0.0
	_number.visible = true
	_tween = create_tween()
	_tween.tween_property(_number, "modulate:a", 1.0, 0.1)
	_tween.parallel().tween_property(_number, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(HOLD * (1.7 if tone == Insight.Tone.GREAT else 1.0))
	_tween.tween_callback(_fly)


## Started late, because only then the result bar has its final layout.
func _fly() -> void:
	var goal := _target.get_global_rect()
	var factor := goal.size.y / maxf(1.0, _number.size.y)
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_number, "position", goal.get_center() - global_position - _number.size / 2.0, 0.34)
	_tween.tween_property(_number, "scale", Vector2.ONE * factor, 0.34)
	_tween.chain().tween_callback(_land)


func _glow(good: bool) -> void:
	var color := get_theme_color("brass", "Palette") if good else Color.BLACK
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gradient.colors = PackedColorArray([Color(color, 0.0), Color(color, 0.12), Color(color, 0.85)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 1.0)
	texture.width = 128
	texture.height = 128
	_edge.texture = texture
	_edge.position = area.position
	_edge.size = area.size
	_edge.modulate.a = 0.0
	_edge.visible = true
	_edge_tween = create_tween()
	_edge_tween.tween_property(_edge, "modulate:a", 1.0, 0.18)
	_edge_tween.tween_interval(0.7 if good else 0.35)
	_edge_tween.tween_property(_edge, "modulate:a", 0.0, 0.7)
	_edge_tween.tween_callback(_edge.hide)


## Also when the next roll starts early: the number in the bar is always right at once.
func stop() -> void:
	_land()
	if _edge_tween:
		_edge_tween.kill()
	_edge.visible = false


func _land() -> void:
	if _tween:
		_tween.kill()
	_number.visible = false
	if _target:
		_target.modulate.a = 1.0
