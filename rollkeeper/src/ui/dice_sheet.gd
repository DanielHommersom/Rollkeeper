class_name DiceSheet
extends RefCounted
## Choose the dice to roll with. The table stays visible behind it and shows every change at once.


static func show_in(main: Control) -> Sheet:
	if Game.rolling:
		return null
	var sheet := Sheet.open(main.overlay(), main.tr("DICE_TITLE"), false)
	var box := UI.column(12)
	sheet.body.add_child(box)
	var looks_row := UI.side_scroll(LooksRow.new(main))
	var fill := func() -> void:
		# The row with skins and tables stays, so that it keeps its place.
		if looks_row.get_parent():
			box.remove_child(looks_row)
		UI.clear(box)
		box.add_child(_picker(main))
		box.add_child(looks_row)
		if not Game.recents.is_empty():
			box.add_child(_recents(main))
		box.add_child(_buttons(main, sheet))
	fill.call()
	# Deferred, because a button in the sheet may be the sender.
	var refresh := func() -> void: fill.call_deferred()
	Game.dice_changed.connect(refresh)
	sheet.tree_exiting.connect(func() -> void: Game.dice_changed.disconnect(refresh))
	return sheet


static func _recents(main: Control) -> Control:
	var row := UI.row(8)
	var title := UI.label(main.tr("LIBRARY_RECENT"), "Small")
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	for entry in Game.recents:
		var button := UI.button(entry.label(), func() -> void:
			Feedback.tick()
			Game.select_dice(entry), "Chip")
		button.custom_minimum_size.y = 40
		row.add_child(button)
	UI.pass_touches(row)
	return UI.side_scroll(row)


static func _buttons(main: Control, sheet: Sheet) -> Control:
	var row := UI.row()
	var clear := UI.button(main.tr("DICE_CLEAR"), func() -> void:
		Feedback.tick()
		Game.clear_dice())
	clear.custom_minimum_size = Vector2(120, 54)
	clear.disabled = Game.dice().is_empty()
	row.add_child(clear)
	var done := UI.button(main.tr("DONE"), sheet.close, "Primary")
	done.custom_minimum_size.y = 54
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(done)
	return row


## One column per kind of die: tap the tile to add one, tap the minus below it to take one away.
static func _picker(main: Control) -> Control:
	var box := UI.column(6)
	var hint := UI.label(main.tr("DICE_HINT"), "Small")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	var row := UI.row(5)
	for sides in DieKind.ALL:
		var column := UI.column(4)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_child(_add_button(main, sides))
		column.add_child(_remove_button(main, sides))
		row.add_child(column)
	box.add_child(row)
	return box


static func _add_button(main: Control, sides: int) -> Button:
	var count := Game.dice_set.count(sides)
	var button := UI.button("", func() -> void:
		if Game.add_die(sides):
			Feedback.tick()
		elif not Game.rolling:
			main.call("toast", main.tr("TABLE_MAX_DICE")), "Ghost")
	button.custom_minimum_size = Vector2(0, 74)
	button.accessibility_name = main.tr("DICE_ADD").format({"die": DieKind.short_name(sides)})
	for state in ["normal", "hover", "pressed", "disabled"]:
		var frame := StyleBoxFlat.new()
		frame.bg_color = main.get_theme_color("line" if state == "pressed" else "surface", "Palette")
		frame.border_color = main.get_theme_color("brass" if count > 0 else "line", "Palette")
		frame.set_border_width_all(2 if count > 0 else 1)
		frame.set_corner_radius_all(12)
		button.add_theme_stylebox_override(state, frame)
	var content := UI.column(1)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The number of chosen dice, or a plus while there are none.
	if count > 0:
		var number := UI.label("%d×" % count, "Strong")
		number.add_theme_color_override("font_color", main.get_theme_color("brass", "Palette"))
		number.add_theme_font_size_override("font_size", 15)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.custom_minimum_size.y = 18
		content.add_child(number)
	else:
		var plus := Glyph.make("plus", 12, "muted")
		plus.custom_minimum_size.y = 18
		content.add_child(plus)
	content.add_child(Glyph.make_die(sides, 27, "brass" if count > 0 else "ink"))
	var text := FitLabel.make(DieKind.short_name(sides), "Small")
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.custom_minimum_size = Vector2(36, 18) # As wide as the tile on the smallest screen.
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	content.add_child(text)
	UI.fill(button, content)
	return button


## Keeps its place while there is nothing to remove, so that the tiles do not jump.
static func _remove_button(main: Control, sides: int) -> Control:
	if Game.dice_set.count(sides) == 0:
		var gap := Control.new()
		gap.custom_minimum_size.y = 36
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return gap
	var button := UI.button("", func() -> void:
		Game.remove_die(sides)
		Feedback.tick(), "Chip")
	button.custom_minimum_size = Vector2(0, 36)
	button.accessibility_name = main.tr("DICE_REMOVE").format({"die": DieKind.short_name(sides)})
	UI.fill(button, Glyph.make("minus", 22, "ink"))
	return button
