class_name Segmented
extends PanelContainer
## A row of choices of which exactly one is active.

signal chosen(value: String)

var _buttons: Dictionary[String, Button] = {}


static func make(options: Array, current: String, action: Callable) -> Segmented:
	var result := Segmented.new()
	var row := UI.row(0)
	result.add_child(row)
	for option: Array in options:
		var id: String = option[0]
		var button := Button.new()
		button.text = option[1]
		button.custom_minimum_size = Vector2(62, 38)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void:
			Feedback.tick()
			result.select(id)
			action.call(id))
		row.add_child(button)
		result._buttons[id] = button
	result.select(current)
	return result


func select(id: String) -> void:
	for key in _buttons:
		_buttons[key].theme_type_variation = "Primary" if key == id else "Ghost"
		_buttons[key].add_theme_font_size_override("font_size", 14)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_ENTER_TREE:
		var box := StyleBoxFlat.new()
		box.bg_color = get_theme_color("raised", "Palette")
		box.set_corner_radius_all(16)
		if not has_theme_stylebox_override("panel") or (get_theme_stylebox("panel") as StyleBoxFlat).bg_color != box.bg_color:
			add_theme_stylebox_override("panel", box)
