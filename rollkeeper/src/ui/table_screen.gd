class_name TableScreen
extends Control
## The dice table with the result bar above it and the dice picker below it.

## The dice were set in motion (false) or have been lying still for a moment (true).
signal calm_changed

const TAP_DISTANCE := 14.0
## Between the banner and the players button, against tapping the wrong one.
const BANNER_GAP := 16.0

var main: Control
var _table := DiceTable.new()
var _top_panel := PanelContainer.new()
var _top_margin: MarginContainer
var _bottom_panel := PanelContainer.new()
var _touch := Control.new()
var _player_button := Button.new()
var _player_label := UI.label("", "Strong")
var _player_dot := Glyph.make("dot", 12)
var _caption := UI.label("", "Small")
var _result := UI.label("", "Result")
var _title := UI.label("", "Strong", true)
var _detail := UI.label("", "Muted", true)
var _values := UI.label("", "Muted", true)
var _favorites := UI.row(8)
var _controls := UI.column(10)
var _roll_button: Button
var _status: Label
var _side_button: Button
var _edit_button: Button
var _sheet: Sheet
var _moment := ResultMoment.new()
var _shake := ShakeDetector.new()
var _shaken := false
var calm := true
var _still := 0.0
var _inset := 0.0
var _banner_space := 0.0
var _new_banner_space := 0.0
var _press := Vector2.INF
var _press_time := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_table)
	_build_touch_area()
	_build_top()
	_build_bottom()
	add_child(_moment)
	Game.roller = _roll_dice
	Game.dice_changed.connect(_on_dice_changed)
	Game.roll_started.connect(_moment.stop)
	Game.roll_started.connect(_set_calm.bind(false))
	Game.roll_started.connect(_refresh)
	Game.roll_finished.connect(_on_roll_finished)
	Game.hold_changed.connect(_on_hold_changed)
	Game.turn_changed.connect(_refresh)
	Players.changed.connect(_refresh)
	Entitlements.changed.connect(_apply_look)
	Settings.changed.connect(_on_setting)
	resized.connect(_update_area)
	_top_panel.resized.connect(_update_area)
	_bottom_panel.resized.connect(_update_area)
	visibility_changed.connect(_on_visibility)
	_apply_look()
	_rebuild_controls()
	_refresh()
	await get_tree().process_frame
	await get_tree().process_frame
	_update_area()
	_show_preview()


func set_top_inset(value: float) -> void:
	if _top_margin == null:
		await ready
	_inset = value
	_apply_top()


## Keeps room free for the banner above the players button. The table becomes a little smaller, so with dice
## on it this waits for the next roll: otherwise a die could end up behind the bar.
func set_banner_height(value: float) -> void:
	var space := value + BANNER_GAP if value > 0.0 else 0.0
	if space == _new_banner_space:
		return # Every refreshed ad reports its height again.
	_new_banner_space = space
	if not Game.rolling and Game.last_record == null:
		_use_banner_space()
		await get_tree().process_frame
		await get_tree().process_frame
		_show_preview()


## True once there is room, so that the banner never covers anything.
func has_banner_space() -> bool:
	return _banner_space > 0.0 and _banner_space == _new_banner_space


func banner_space() -> float:
	return _banner_space


func _use_banner_space() -> void:
	_banner_space = _new_banner_space
	_apply_top()


func _apply_top() -> void:
	_top_margin.add_theme_constant_override("margin_top", int(_inset + _banner_space) + (0 if _banner_space > 0.0 else 4))


# --- Building ----------------------------------------------------------------

func _build_touch_area() -> void:
	_touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch.gui_input.connect(_on_touch)
	add_child(_touch)


func _build_top() -> void:
	_top_panel.theme_type_variation = "Bar"
	_top_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	add_child(_top_panel)
	var box := UI.column(2)
	_top_margin = UI.margin(box, 16, 8, 10)
	_top_panel.add_child(_top_margin)

	var head := UI.row()
	_player_button.theme_type_variation = "Chip"
	_player_button.custom_minimum_size = Vector2(0, 38)
	_player_button.pressed.connect(func() -> void: PlayersSheet.show_in(main))
	var chip := UI.row(8)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(_player_dot)
	chip.add_child(_player_label)
	UI.fill(_player_button, chip)
	head.add_child(_player_button)
	head.add_child(UI.spacer())
	_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_caption)
	box.add_child(head)

	var line := UI.row(14)
	line.custom_minimum_size.y = 78
	_result.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_result)
	var texts := UI.column(1)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for label: Label in [_title, _detail, _values]:
		label.max_lines_visible = 2
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		texts.add_child(label)
	_values.max_lines_visible = 1
	line.add_child(texts)
	box.add_child(line)


func _build_bottom() -> void:
	_bottom_panel.theme_type_variation = "Bar"
	_bottom_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_bottom_panel)
	var box := UI.column(10)
	_bottom_panel.add_child(UI.margin(box, 0, 10, 4))
	box.add_child(UI.side_scroll(UI.margin(_favorites, 16)))
	box.add_child(UI.margin(_controls, 16))


## Favourites: your own dice and the built-in games.
func _rebuild_favorites() -> void:
	UI.clear(_favorites)
	_favorites.add_child(_favorite(tr("DICE_OWN"), Game.preset.is_empty(), Game.free_play))
	for id in GamePreset.IDS:
		_favorites.add_child(_favorite(tr(GamePreset.name_key(id)), Game.preset == id, func() -> void: Game.select_preset(id)))
	UI.pass_touches(_favorites)


func _favorite(text: String, active: bool, action: Callable) -> Button:
	var button := UI.button(text, func() -> void:
		Feedback.tick()
		action.call(), "Chip")
	button.custom_minimum_size.y = 38
	button.disabled = Game.rolling
	if active:
		button.add_theme_stylebox_override("normal", button.get_theme_stylebox("pressed", "Chip") if not is_inside_tree() else get_theme_stylebox("pressed", "Chip"))
		button.add_theme_stylebox_override("hover", get_theme_stylebox("pressed", "Chip"))
		button.add_theme_color_override("font_color", get_theme_color("paper", "Palette"))
		button.add_theme_color_override("font_hover_color", get_theme_color("paper", "Palette"))
	return button


func _rebuild_controls() -> void:
	UI.clear(_controls)
	_status = null
	_side_button = null
	_edit_button = null
	if Game.preset:
		_controls.add_child(_game_row())
	var row := UI.row()
	if Game.preset.is_empty():
		row.add_child(_dice_button())
	elif Game.preset == GamePreset.FIVE:
		_side_button = UI.button(tr("END_TURN"), Game.end_turn)
		_side_button.custom_minimum_size = Vector2(120, 54)
		row.add_child(_side_button)
	_roll_button = UI.button(tr("ROLL"), func() -> void: _request_roll(Vector2.ZERO), "Primary")
	_roll_button.custom_minimum_size = Vector2(150, 54)
	_roll_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_roll_button)
	_controls.add_child(row)
	_rebuild_favorites()


## Shows the chosen dice and opens the sheet to change them.
func _dice_button() -> Button:
	var empty := Game.dice().is_empty()
	_edit_button = UI.button(tr("DICE_CHOOSE") if empty else "", _choose_dice, "Primary" if empty else "")
	_edit_button.custom_minimum_size = Vector2(0, 58)
	_edit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit_button.accessibility_name = tr("DICE_CHOOSE")
	if empty:
		return _edit_button
	var texts := UI.column(0)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var action := UI.row(5)
	action.alignment = BoxContainer.ALIGNMENT_CENTER
	action.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action.add_child(Glyph.make_die(Game.dice()[0], 15, "brass"))
	var title := UI.label(tr("DICE_CHANGE"), "Small")
	title.add_theme_color_override("font_color", get_theme_color("brass", "Palette"))
	action.add_child(title)
	texts.add_child(action)
	var summary := UI.label(Game.dice_set.label(), "Strong")
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(summary)
	texts.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	_edit_button.add_child(texts)
	return _edit_button


func _choose_dice() -> void:
	Feedback.tick()
	_sheet = DiceSheet.show_in(main)
	if _sheet == null:
		return
	_sheet.closed.connect(func() -> void:
		_sheet = null
		_update_area()
		_show_preview())
	_sheet.resized_panel.connect(func() -> void:
		_update_area()
		_show_preview())
	await get_tree().process_frame
	_update_area()
	_show_preview()


func _game_row() -> Control:
	var row := UI.row()
	row.custom_minimum_size.y = 56
	var texts := UI.column(0)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := FitLabel.make(tr(GamePreset.name_key(Game.preset)), "Strong")
	texts.add_child(title)
	_status = UI.label("", "Small")
	_status.clip_text = true
	texts.add_child(_status)
	row.add_child(texts)
	if Game.preset == GamePreset.SETTLERS:
		var counter := TotalsChart.new()
		counter.custom_minimum_size = Vector2(164, 52)
		row.add_child(counter)
	row.add_child(UI.button(tr("END_SHORT"), func() -> void:
		if not Game.rolling:
			Sheet.confirm(main.overlay(), tr("END_GAME_TITLE"), tr("END_GAME_BODY"), tr("END_GAME"), Game.end_game), "Ghost"))
	return row


# --- Rolling -----------------------------------------------------------------

func _request_roll(flick: Vector2) -> void:
	if Game.can_roll():
		Game.roll(flick)


func _roll_dice(physical: Array[Dictionary], held: Dictionary, flick: Vector2) -> Dictionary:
	_table.set_held(Array(held.keys(), TYPE_STRING, "", null))
	var shaken := _shaken # Read now: it only holds for this moment.
	var new_space := _banner_space != _new_banner_space and held.is_empty()
	if new_space:
		_use_banner_space()
	# The native banner only disappears once the frame is done, and a new layout takes just as long.
	if new_space or Ads.table_banner_visible():
		for i in 2:
			await get_tree().process_frame
	return await _table.roll(physical, held, flick, Settings.value("quick_mode"), shaken)


func _set_calm(value: bool) -> void:
	_still = 0.0
	if calm != value:
		calm = value
		calm_changed.emit()


func _on_touch(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_press = event.position
		_press_time = Time.get_ticks_msec()
		return
	if _press == Vector2.INF:
		return
	var travel: Vector2 = event.position - _press
	_press = Vector2.INF
	if travel.length() < TAP_DISTANCE:
		_tap(event.position)
	elif Settings.value("swipe") and travel.length() > 50.0:
		var seconds := maxf(0.03, (Time.get_ticks_msec() - _press_time) / 1000.0)
		if travel.length() / seconds > 250.0:
			_request_roll(travel / seconds)


func _tap(at: Vector2) -> void:
	var id := _table.die_at(_touch.get_global_transform_with_canvas() * at)
	if id and Game.can_hold():
		Game.toggle_hold(RollPlan.logical_index(id))
		Feedback.hold()


func _physics_process(delta: float) -> void:
	_follow_calm(delta)
	if not Settings.value("shake") or Ads.asking or main.overlay().get_children().any(func(node: Node) -> bool: return node is Sheet):
		_shake.reset()
		_table.stir(false)
		return
	_shake.update(Input.get_accelerometer(), Input.get_gravity(), delta)
	if _shake.started and Game.can_roll():
		_shaken = true
		_request_roll(Vector2.ZERO)
		_shaken = false
	# Also when the dice were already rolling: shaking keeps them moving.
	_table.stir(_shake.shaking, _shake.motion, _shake.jolt)


func _follow_calm(delta: float) -> void:
	if Game.rolling or _shake.shaking:
		_set_calm(false)
	elif not calm:
		_still += delta
		if _still >= MonetizationConfig.TABLE_BANNER_CALM:
			_set_calm(true)


# --- Updating ----------------------------------------------------------------

func _on_visibility() -> void:
	_table.visible = is_visible_in_tree()
	_moment.stop()
	set_physics_process(is_visible_in_tree())
	_shake.reset()
	_table.stir(false)
	if is_visible_in_tree() and not Game.rolling:
		_rebuild_controls()
		_refresh()


func _on_setting(key: String) -> void:
	if key in ["skin", "surface", "pips", "appearance"]:
		_apply_look()
	if key in ["language", "appearance"]:
		_rebuild_controls()
		_refresh()


func _on_dice_changed() -> void:
	_rebuild_controls()
	_refresh()
	_show_preview()


func _on_hold_changed() -> void:
	var ids: Array[String] = []
	for index in Game.held:
		ids.append_array(RollPlan.physical_ids(index, Game.dice()[index]))
	_table.set_held(ids)
	_refresh()


func _on_roll_finished(_record: RollRecord) -> void:
	if not Game.insights.is_empty():
		Feedback.result(Game.insights[0].tone)
	_on_hold_changed()
	_rebuild_favorites()
	var tone := Game.insights[0].tone if not Game.insights.is_empty() else Insight.Tone.NEUTRAL
	if is_visible_in_tree():
		_moment.play(_result, tone, not Settings.value("quick_mode"))


func _show_preview() -> void:
	if Game.rolling:
		return
	if Game.last_record == null:
		_table.preview(RollPlan.physical(Game.dice()))
	elif _sheet or not _table.shows(Game.faces):
		# Back in a game that was left halfway, or less room above a sheet: the same faces, put down neatly.
		_table.lay_out(RollPlan.physical(Game.dice()), Game.faces)
		_on_hold_changed()


func _apply_look() -> void:
	_table.set_look(Entitlements.active_skin(), Surface.resolve(Entitlements.active_surface(), Settings.is_dark()),
		Settings.value("pips"), get_theme_font("number", "Palette"), get_theme_color("brass", "Palette"))


func _update_area() -> void:
	var screen := get_viewport_rect().size
	var top := _top_panel.get_global_rect().end.y
	var bottom := _bottom_panel.get_global_rect().position.y
	_moment.area = Rect2(0, top, screen.x, bottom - top)
	# While choosing dice the table lies above the sheet, so every change is visible.
	if _sheet:
		bottom = minf(bottom, screen.y - _sheet.covered())
	_table.set_visible_area(screen, top, screen.y - bottom)


func _refresh() -> void:
	_refresh_player()
	_refresh_result()
	_refresh_buttons()


func _refresh_player() -> void:
	var player := Players.current()
	_player_dot.visible = player != null
	_player_label.text = player.name if player else tr("PLAYERS_ADD")
	if player:
		_player_dot.tint = player.color()
		_player_dot.queue_redraw()
	_player_button.custom_minimum_size.x = _player_label.get_combined_minimum_size().x + (50 if player else 30)
	_player_button.accessibility_name = _player_label.text


func _refresh_result() -> void:
	var record := Game.last_record
	_result.visible = record != null and not Game.rolling
	_detail.visible = true
	_values.visible = false
	_title.remove_theme_color_override("font_color")
	_caption.text = ""
	if Game.rolling:
		_title.text = tr("TABLE_ROLLING")
		_detail.text = ""
		return
	if record == null:
		_title.text = tr("TABLE_EMPTY_TITLE") if not Game.dice().is_empty() else tr("TABLE_NO_DICE")
		_detail.text = tr("TABLE_EMPTY_HINT") if not Game.dice().is_empty() else ""
		return
	_result.text = record.headline()
	_result.add_theme_font_size_override("font_size", 64 if _result.text.length() <= 3 else (34 if _result.text.length() < 8 else 22))
	if Game.last_player:
		_caption.text = tr("ROLLED_BY").format({"name": Game.last_player.name})
	if Game.insights.is_empty():
		_title.text = record.dice_set().label()
		_detail.text = ""
	else:
		var insight := Game.insights[0]
		_title.text = insight.title_text()
		_detail.text = insight.detail_text()
		var color: String = {Insight.Tone.GOOD: "good", Insight.Tone.GREAT: "brass", Insight.Tone.BAD: "bad"}.get(insight.tone, "ink")
		_title.add_theme_color_override("font_color", get_theme_color(color, "Palette"))
	_detail.visible = not _detail.text.is_empty()
	if not Game.held.is_empty():
		_values.text = tr("HELD_COUNT").format({"count": Game.held.size()})
	elif Game.preset == GamePreset.FIVE and Game.can_hold():
		_values.text = tr("HOLD_HINT")
	elif record.dice.size() > 1 and not (record.dice_set().only_coins()):
		_values.text = " · ".join(PackedStringArray(record.dice.map(func(die: DieResult) -> String: return die.text())))
	else:
		_values.text = ""
	_values.visible = not _values.text.is_empty()


func _refresh_buttons() -> void:
	if _roll_button == null:
		return
	_roll_button.disabled = not Game.can_roll()
	if _edit_button:
		_edit_button.disabled = Game.rolling
	var five := Game.preset == GamePreset.FIVE
	var text := tr("ROLL")
	if five and Game.state.turn_over:
		var upcoming := Players.next() if Settings.value("auto_advance") else Players.current()
		text = tr("NEXT_PLAYER").format({"name": upcoming.name}) if Players.list.size() > 1 else tr("NEXT_TURN")
	elif not Game.held.is_empty():
		text = tr("ROLL_REST")
	elif Game.preset == GamePreset.PROPERTY and Game.state.doubles_streak > 0 and not Game.state.turn_over:
		text = tr("ROLL_AGAIN")
	_roll_button.text = text
	if _side_button:
		_side_button.disabled = Game.rolling or Game.state.roll_in_turn == 0 or Game.state.turn_over
	if _status:
		match Game.preset:
			GamePreset.FIVE:
				_status.text = tr("ROLL_OF").format({"roll": maxi(1, Game.state.roll_in_turn)})
			GamePreset.PROPERTY:
				_status.text = tr("DOUBLES_STATUS").format({"streak": mini(Game.state.doubles_streak, 3)})
			GamePreset.SETTLERS:
				_status.text = tr("GAME_ROLLS").format({"rolls": Game.state.rolls})
