class_name LibraryScreen
extends ScrollPage
## Games, recently used dice, skins and table surfaces.


func title_key() -> String:
	return "TAB_LIBRARY"


func build() -> void:
	section("LIBRARY_GAMES")
	for id in GamePreset.IDS:
		content.add_child(_game_card(id))
	if not Game.recents.is_empty():
		section("LIBRARY_RECENT")
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		for entry in Game.recents:
			flow.add_child(UI.button(entry.label(), func() -> void:
				Game.select_dice(entry)
				main.show_tab("table"), "Chip"))
		content.add_child(flow)
	section("LIBRARY_SKINS")
	content.add_child(_grid(DiceSkin.all().map(func(skin: DiceSkin) -> Control: return LookTile.choice(main, "skin", skin.id, _refresh_soon))))
	section("LIBRARY_SURFACES")
	content.add_child(_grid(Surface.IDS.map(func(id: String) -> Control: return LookTile.choice(main, "surface", id, _refresh_soon))))


func _game_card(id: String) -> Control:
	var panel := PanelContainer.new()
	var row := UI.row(12)
	row.add_child(Glyph.make_die(6, 38, "brass"))
	var texts := UI.column(2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(UI.label(tr(GamePreset.name_key(id)), "Strong"))
	texts.add_child(UI.label(tr(GamePreset.description_key(id)), "Muted", true))
	row.add_child(texts)
	var active := Game.preset == id
	var button := UI.button(tr("ACTIVE" if active else ("CONTINUE" if Game.is_parked(id) else "PLAY")), func() -> void:
		Game.select_preset(id)
		main.show_tab("table"), "Ghost" if active else "")
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(button)
	panel.add_child(row)
	return panel


func _grid(tiles: Array) -> Control:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for tile: Control in tiles:
		grid.add_child(tile)
	return grid


func _refresh_soon() -> void:
	refresh.call_deferred()
