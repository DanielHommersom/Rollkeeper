class_name PlayersSheet
extends RefCounted
## Add, rename, recolour and remove players, or give somebody the turn.


static func show_in(main: Control) -> void:
	if Game.rolling:
		return
	var sheet := Sheet.open(main.overlay(), main.tr("PLAYERS"))
	var hint := UI.label("", "Muted", true)
	sheet.body.add_child(hint)
	var list := UI.column(8)
	sheet.body.add_child(list)
	var row := UI.row()
	var field := LineEdit.new()
	field.placeholder_text = main.tr("PLAYER_NAME")
	field.max_length = 20
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size.y = 48
	var add := func(_text := "") -> void:
		if Players.add(field.text):
			Feedback.tick()
		field.clear()
		if Players.list.size() < Players.MAX_PLAYERS:
			field.grab_focus()
	field.text_submitted.connect(add)
	row.add_child(field)
	row.add_child(UI.button(main.tr("ADD"), add, "Primary"))
	sheet.body.add_child(row)

	var fill := func() -> void:
		UI.clear(list)
		hint.text = main.tr("PLAYERS_EMPTY" if Players.list.is_empty() else "PLAYERS_HINT")
		row.visible = Players.list.size() < Players.MAX_PLAYERS
		for i in Players.list.size():
			list.add_child(_row(main, Players.list[i], i))
	fill.call()
	# Deferred, because a row button may be the sender.
	var refresh := func() -> void: fill.call_deferred()
	Players.changed.connect(refresh)
	sheet.closed.connect(func() -> void: Players.changed.disconnect(refresh))


static func _row(main: Control, player: Player, index: int) -> Control:
	var row := UI.row(6)
	var swatch := Button.new()
	swatch.custom_minimum_size = Vector2(44, 44)
	swatch.text = player.initials()
	swatch.accessibility_name = player.name
	var box := StyleBoxFlat.new()
	box.bg_color = player.color()
	box.set_corner_radius_all(22)
	box.corner_detail = 12
	for state in ["normal", "hover", "pressed"]:
		swatch.add_theme_stylebox_override(state, box)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		swatch.add_theme_color_override(state, Color.WHITE)
	swatch.pressed.connect(func() -> void: Players.cycle_color(player.id))
	row.add_child(swatch)
	var active := index == Players.current_index
	var name_button := UI.button(player.name, func() -> void: Game.select_player(index), "Ghost")
	name_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_button.clip_text = true
	if not active:
		name_button.add_theme_color_override("font_color", main.get_theme_color("ink", "Palette"))
	row.add_child(name_button)
	if active:
		var turn := UI.label(main.tr("TURN"), "Section")
		turn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(turn)
	row.add_child(UI.icon_button("close", func() -> void: Players.remove(player.id), "%s: %s" % [main.tr("HISTORY_CLEAR"), player.name]))
	return row
