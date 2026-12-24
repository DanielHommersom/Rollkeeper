class_name SwitchControl
extends Button
## On/off switch in the app's own style.

var _position := 0.0


static func make(on: bool, action: Callable, accessible_name: String) -> SwitchControl:
	var result := SwitchControl.new()
	result.toggle_mode = true
	result.button_pressed = on
	result._position = 1.0 if on else 0.0
	result.custom_minimum_size = Vector2(52, 44)
	result.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	result.accessibility_name = accessible_name
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		result.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	result.toggled.connect(func(pressed: bool) -> void:
		var tween := result.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_method(result._slide, result._position, 1.0 if pressed else 0.0, 0.18)
		Feedback.tick()
		action.call(pressed))
	return result


func _slide(value: float) -> void:
	_position = value
	queue_redraw()


func _draw() -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = get_theme_color("line", "Palette").lerp(get_theme_color("brass", "Palette"), _position)
	track.set_corner_radius_all(15)
	track.corner_detail = 12
	draw_style_box(track, Rect2(0, (size.y - 30) / 2, 52, 30))
	draw_circle(Vector2(lerpf(15, 37, _position), size.y / 2), 11.5, Color("fffaf0"), true, -1.0, true)
