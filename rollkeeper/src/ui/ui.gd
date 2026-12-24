class_name UI
extends RefCounted
## Small building blocks shared by the screens.

const MAX_WIDTH := 600.0


static func label(text: String, variation := "", wrap := false) -> Label:
	var result := Label.new()
	result.text = text
	result.theme_type_variation = variation
	if wrap:
		result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return result


## A row that scrolls sideways. In right-to-left languages it starts at the right, which Godot does not do itself.
static func side_scroll(content: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.add_child(content)
	var bar := scroll.get_h_scroll_bar()
	var last := [-1.0]
	bar.changed.connect(func() -> void:
		var end := bar.max_value - bar.page
		if end != last[0]:
			last[0] = end
			if scroll.is_layout_rtl():
				bar.set_value.call_deferred(end))
	return scroll


static func button(text: String, action: Callable, variation := "") -> Button:
	var result := Button.new()
	result.text = text
	result.theme_type_variation = variation
	result.custom_minimum_size.y = 44
	if action.is_valid():
		result.pressed.connect(action)
	return result


static func icon_button(icon: String, action: Callable, accessible_name: String) -> Button:
	var result := button("", action, "Ghost")
	result.custom_minimum_size = Vector2(44, 44)
	result.accessibility_name = accessible_name
	fill(result, Glyph.make(icon, 22, "muted"))
	return result


## Puts a control in the middle of a button.
static func fill(parent: Control, content: Control) -> void:
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.add_child(content)
	parent.add_child(center)


static func row(separation := 10) -> HBoxContainer:
	var result := HBoxContainer.new()
	result.add_theme_constant_override("separation", separation)
	return result


static func column(separation := 10) -> VBoxContainer:
	var result := VBoxContainer.new()
	result.add_theme_constant_override("separation", separation)
	return result


static func spacer() -> Control:
	var result := Control.new()
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func margin(content: Control, horizontal := 16, top := 0, bottom := 0) -> MarginContainer:
	var result := MarginContainer.new()
	result.add_theme_constant_override("margin_left", horizontal)
	result.add_theme_constant_override("margin_right", horizontal)
	result.add_theme_constant_override("margin_top", top)
	result.add_theme_constant_override("margin_bottom", bottom)
	result.mouse_filter = Control.MOUSE_FILTER_PASS
	result.add_child(content)
	return result


static func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


## Lets a drag that starts on a button scroll the list around it.
static func pass_touches(node: Node) -> void:
	if node is Control and (node as Control).mouse_filter == Control.MOUSE_FILTER_STOP and not node is ScrollContainer:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	for child in node.get_children():
		pass_touches(child)
