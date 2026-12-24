class_name Sheet
extends Control
## Panel that slides in from the bottom. Tapping outside it closes it.

signal closed
signal resized_panel

var body := UI.column(14)
## False keeps what is behind it clearly visible.
var dim := true
var _panel := PanelContainer.new()
var _scrim := ColorRect.new()
var _closing := false
var _keyboard := 0.0


static func open(host: Control, title: String, p_dim := true) -> Sheet:
	var sheet := Sheet.new()
	sheet.dim = p_dim
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(sheet)
	var head := UI.row()
	var heading := UI.label(title, "Title", true)
	heading.add_theme_font_size_override("font_size", 24)
	head.add_child(heading)
	head.add_child(UI.icon_button("close", sheet.close, host.tr("CLOSE")))
	sheet.body.add_child(head)
	return sheet


static func confirm(host: Control, title: String, text: String, action_text: String, action: Callable) -> Sheet:
	var sheet := open(host, title)
	sheet.body.add_child(UI.label(text, "Muted", true))
	var buttons := UI.row()
	for entry: Array in [[host.tr("CANCEL"), "", Callable()], [action_text, "Primary", action]]:
		var button := UI.button(entry[0], func() -> void:
			sheet.close()
			if entry[2].is_valid():
				entry[2].call(), entry[1])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 50
		buttons.add_child(button)
	sheet.body.add_child(buttons)
	return sheet


func _ready() -> void:
	_scrim.color = get_theme_color("scrim", "Palette") if dim else Color.TRANSPARENT
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			close())
	add_child(_scrim)
	_panel.theme_type_variation = "Sheet"
	_panel.add_child(body)
	add_child(_panel)
	_panel.minimum_size_changed.connect(_layout)
	_panel.resized.connect(resized_panel.emit)
	resized.connect(_layout)
	_layout()
	_scrim.modulate.a = 0.0
	_panel.position.y = size.y
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_scrim, "modulate:a", 1.0, 0.2)
	tween.tween_method(func(slide: float) -> void: _layout(slide), 1.0, 0.0, 0.28)


func _process(_delta: float) -> void:
	# Keep text fields above the on-screen keyboard.
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return
	var height := DisplayServer.virtual_keyboard_get_height() * size.y / maxf(1.0, get_window().size.y)
	if not is_equal_approx(height, _keyboard):
		_keyboard = height
		_layout()


func _layout(slide := 0.0) -> void:
	if _closing and slide == 0.0:
		return
	var safe: float = 0.0 if _keyboard > 0.0 else SafeArea.insets(get_window()).end.y
	body.custom_minimum_size.x = minf(size.x, UI.MAX_WIDTH) - 40.0
	var height := _panel.get_combined_minimum_size().y + safe
	_panel.size = Vector2(minf(size.x, UI.MAX_WIDTH), height)
	_panel.position = Vector2((size.x - _panel.size.x) / 2.0, size.y - _keyboard - height + slide * height)


## How much of the screen it covers, seen from the bottom.
func covered() -> float:
	return _panel.size.y


func close() -> void:
	if _closing:
		return
	_closing = true
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(_scrim, "modulate:a", 0.0, 0.18)
	tween.tween_property(_panel, "position:y", size.y, 0.2)
	tween.chain().tween_callback(func() -> void:
		closed.emit()
		queue_free())
