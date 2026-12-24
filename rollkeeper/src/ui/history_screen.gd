class_name HistoryScreen
extends ScrollPage

const PAGE := 60

var _filter := ""
var _shown := PAGE


func title_key() -> String:
	return "TAB_HISTORY"


func _ready() -> void:
	super()
	_scroll.get_v_scroll_bar().value_changed.connect(_load_more)


func build() -> void:
	if not _filter.is_empty() and Players.find(_filter) == null:
		_filter = ""
	if History.records.is_empty():
		_empty()
		return
	header.add_child(UI.button(tr("HISTORY_CLEAR"), _ask_clear, "Ghost"))
	if not Players.list.is_empty():
		content.add_child(_filters())
	var records := History.for_player(_filter)
	if records.is_empty():
		_empty()
		return
	content.add_child(_summary(records))
	var day := ""
	var card: VBoxContainer
	for record in records.slice(0, _shown):
		var label := _day(record.time)
		if label != day:
			day = label
			content.add_child(UI.margin(UI.label(day, "Section"), 4, 8, 0))
			var panel := PanelContainer.new()
			card = UI.column(10)
			panel.add_child(card)
			content.add_child(panel)
		elif card.get_child_count() > 0:
			card.add_child(HSeparator.new())
		card.add_child(_row(record))


func _load_more(value: float) -> void:
	var bar := _scroll.get_v_scroll_bar()
	if visible and value > 0.0 and value + bar.page >= bar.max_value - 80.0 and _shown < History.for_player(_filter).size():
		_shown += PAGE
		refresh.call_deferred()


func _empty() -> void:
	var box := UI.column(8)
	box.add_child(Glyph.make_die(20, 72, "brass"))
	for entry: Array in [["HISTORY_EMPTY_TITLE", "Number"], ["HISTORY_EMPTY", "Muted"]]:
		var label := UI.label(tr(entry[0]), entry[1], true)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	content.add_child(UI.margin(box, 24, 110, 0))


func _filters() -> Control:
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var options := [["", tr("HISTORY_EVERYONE")]]
	for player in Players.list:
		options.append([player.id, player.name])
	var row := UI.row(8)
	for option: Array in options:
		var button := UI.button(option[1], func() -> void:
			_filter = option[0]
			_shown = PAGE
			Feedback.tick()
			refresh.call_deferred(), "Chip")
		button.toggle_mode = true
		button.button_pressed = option[0] == _filter
		row.add_child(button)
	scroll.add_child(row)
	return scroll


func _summary(records: Array[RollRecord]) -> Control:
	var sum := 0
	var highest := 0
	var numeric := 0
	for record in records:
		if not record.dice_set().only_coins():
			numeric += 1
			sum += record.total()
			highest = maxi(highest, record.total())
	var panel := PanelContainer.new()
	var row := UI.row()
	var average := "–" if numeric == 0 else Languages.decimal(float(sum) / numeric)
	for entry: Array in [["HISTORY_ROLLS", str(records.size())], ["HISTORY_AVERAGE", average], ["HISTORY_HIGHEST", str(highest) if numeric else "–"]]:
		var box := UI.column(0)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for pair: Array in [[entry[1], "Number"], [tr(entry[0]), "Small"]]:
			var label := UI.label(pair[0], pair[1])
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(label)
		row.add_child(box)
	panel.add_child(row)
	return panel


func _row(record: RollRecord) -> Control:
	var row := UI.row(12)
	var coins := record.dice_set().only_coins()
	var result := UI.label(record.headline() if not coins or record.dice.size() == 1 else "%d×" % record.dice.size(), "Number")
	result.custom_minimum_size.x = 50
	if coins:
		result.add_theme_font_size_override("font_size", 16)
	row.add_child(result)
	var texts := UI.column(1)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(UI.label(tr(GamePreset.name_key(record.preset)) if GamePreset.is_valid(record.preset) else record.dice_set().label(), "Strong", true))
	var detail := record.headline() if coins and record.dice.size() > 1 else " · ".join(PackedStringArray(record.dice.map(func(die: DieResult) -> String: return die.text())))
	if record.dice.size() > 1:
		var values := UI.label(detail, "Muted", true)
		values.max_lines_visible = 2
		values.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		texts.add_child(values)
	if record.insight:
		texts.add_child(UI.label(record.insight.title_text(), "Small", true))
	row.add_child(texts)
	var side := UI.column(1)
	var offset: int = Time.get_time_zone_from_system().bias * 60
	var clock := UI.label(Time.get_time_string_from_unix_time(record.time + offset).left(5), "Small")
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	side.add_child(clock)
	var player := Players.find(record.player_id)
	if player:
		var name_label := UI.label(player.name, "Small")
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		name_label.add_theme_color_override("font_color", player.color().lerp(get_theme_color("ink", "Palette"), 0.25))
		side.add_child(name_label)
	row.add_child(side)
	return row


func _day(time: int) -> String:
	var offset: int = Time.get_time_zone_from_system().bias * 60
	var day := floori((time + offset) / 86400.0)
	var today := floori((Time.get_unix_time_from_system() + offset) / 86400.0)
	if day == today:
		return tr("TODAY")
	if day == today - 1:
		return tr("YESTERDAY")
	var date := Time.get_date_dict_from_unix_time(time + offset)
	return Languages.date(date.year, date.month, date.day)


func _ask_clear() -> void:
	Sheet.confirm(main.overlay(), tr("HISTORY_CLEAR_TITLE"), tr("HISTORY_CLEAR_BODY"), tr("HISTORY_CLEAR"), func() -> void:
		History.clear()
		refresh())
