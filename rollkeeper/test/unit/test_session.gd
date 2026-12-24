extends GutTest
## Turns, holding, history, storage and entitlements, with a roller that returns fixed faces.

var _next := {}


func before_each() -> void:
	Storage.directory = "user://test"
	DirAccess.make_dir_recursive_absolute("user://test")
	for file in DirAccess.get_files_at("user://test"):
		DirAccess.remove_absolute("user://test/" + file)
	Settings.restore(Settings.DEFAULTS)
	Players.restore({})
	History.restore([])
	Entitlements.restore({})
	Entitlements.clock = func() -> int: return 1000
	Game.restore({})
	Game.state = GameState.create()
	Game.select_dice(DiceSet.of({6: 2}))
	Game.recents.clear()
	Game.roller = func(physical: Array[Dictionary], held: Dictionary, _flick: Vector2) -> Dictionary:
		var result := {}
		for die in physical:
			result[die.id] = held.get(die.id, _next.get(die.id, 0))
		return result


func after_all() -> void:
	Storage.flush()
	Storage.directory = "user://"


func _roll(values: Array) -> void:
	_next = {}
	for i in values.size():
		_next[str(i)] = values[i] - 1
	Game.roll()


func test_free_dice_pass_the_turn() -> void:
	Players.add("Anna")
	Players.add("Bram")
	_roll([1, 2])
	assert_eq(Game.last_player.name, "Anna")
	assert_eq(Players.current().name, "Bram")


func test_rethrow_after_holding_belongs_to_the_same_player() -> void:
	Players.add("Anna")
	Players.add("Bram")
	_roll([1, 2])
	Game.toggle_hold(1)
	_roll([5, 5])
	assert_eq(Game.last_player.name, "Anna")
	assert_eq(Game.last_record.dice[1].value, 2, "held")
	assert_false(Game.last_record.dice[1].thrown)
	assert_eq(Players.current().name, "Bram")


func test_property_doubles_keep_the_turn() -> void:
	Players.add("Anna")
	Players.add("Bram")
	Game.select_preset(GamePreset.PROPERTY)
	_roll([2, 2])
	assert_eq(Players.current().name, "Anna")
	_roll([2, 3])
	assert_eq(Players.current().name, "Bram")
	_roll([1, 1])
	assert_eq(Game.state.doubles_streak, 1, "streak starts again for the next player")


func test_choosing_a_player_resets_the_streak() -> void:
	Players.add("Anna")
	Players.add("Bram")
	Game.select_preset(GamePreset.PROPERTY)
	_roll([2, 2])
	Game.select_player(1)
	assert_eq(Game.state.doubles_streak, 0)


func test_five_dice_full_turn() -> void:
	Players.add("Anna")
	Players.add("Bram")
	Game.select_preset(GamePreset.FIVE)
	_roll([1, 2, 3, 4, 6])
	assert_eq(Game.rolls_left(), 2)
	Game.toggle_hold(0)
	_roll([5, 5, 5, 5, 5])
	assert_eq(Game.last_record.dice[0].value, 1)
	_roll([5, 5, 5, 5, 5])
	assert_false(Game.can_hold(), "nothing to hold after the third roll")
	assert_eq(Players.current().name, "Anna", "stays visible until the next roll")
	_roll([2, 2, 2, 2, 2])
	assert_eq(Game.last_player.name, "Bram")
	assert_eq(Game.state.roll_in_turn, 1)
	assert_eq(Game.last_record.dice[0].value, 2)


func test_no_holding_in_two_dice_games() -> void:
	Game.select_preset(GamePreset.SETTLERS)
	_roll([1, 2])
	Game.toggle_hold(0)
	assert_true(Game.held.is_empty())


func test_cannot_roll_when_everything_is_held() -> void:
	_roll([1, 2])
	Game.toggle_hold(0)
	Game.toggle_hold(1)
	assert_false(Game.can_roll())


func test_auto_advance_can_be_switched_off() -> void:
	Settings.put("auto_advance", false)
	Players.add("Anna")
	Players.add("Bram")
	_roll([1, 2])
	assert_eq(Players.current().name, "Anna")


func test_recents_are_unique_and_newest_first() -> void:
	_roll([1, 2])
	Game.select_dice(DiceSet.of({20: 1}))
	_roll([1])
	Game.select_dice(DiceSet.of({6: 2}))
	_roll([1, 2])
	assert_eq(Game.recents.map(func(entry: DiceSet) -> String: return entry.key()), ["2x6", "1x20"])


func test_end_game_resets_the_counter() -> void:
	Game.select_preset(GamePreset.SETTLERS)
	_roll([3, 3])
	watch_signals(Game)
	Game.end_game()
	assert_signal_emitted(Game, "game_ended")
	Game.select_preset(GamePreset.SETTLERS)
	assert_true(Game.state.totals.is_empty())


func test_session_survives_a_restart() -> void:
	Game.select_preset(GamePreset.SETTLERS)
	_roll([3, 3])
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict()))
	Game.select_dice(DiceSet.of({4: 1}))
	Game.restore(saved)
	assert_eq(Game.preset, GamePreset.SETTLERS)
	assert_eq(Game.state.totals.get(6, 0), 1)


func test_history_per_player_and_round_trip() -> void:
	var anna := Players.add("Anna")
	Players.add("Bram")
	_roll([1, 2])
	_roll([3, 4])
	assert_eq(History.for_player(anna.id).size(), 1)
	var saved: Array = JSON.parse_string(JSON.stringify(History.to_array()))
	History.restore(saved)
	assert_eq(History.records.size(), 2)
	assert_eq(History.records[0].total(), 7)


func test_removing_a_player_keeps_the_turn() -> void:
	var anna := Players.add("Anna")
	Players.add("Bram")
	Players.select(1)
	Players.remove(anna.id)
	assert_eq(Players.current().name, "Bram")


func test_storage_uses_the_backup() -> void:
	assert_true(Storage.write("thing", {"a": 1}))
	assert_true(Storage.write("thing", {"a": 2}))
	assert_eq(int(Storage.read("thing", {}).a), 2)
	var file := FileAccess.open("user://test/thing.json", FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	assert_eq(int(Storage.read("thing", {}).a), 1)
	assert_eq(Storage.read("missing", []), [])


func test_settings_ignore_wrong_types() -> void:
	Settings.restore({"sound": "yes", "quick_mode": true, "unknown": 1})
	assert_true(Settings.value("sound"))
	assert_true(Settings.value("quick_mode"))


func test_unlock_lasts_a_day() -> void:
	var brass := DiceSkin.find("brass")
	var item := Entitlements.skin_item("brass")
	assert_false(Entitlements.can_use_skin(brass))
	Entitlements.unlock_for_a_day(item)
	Settings.put("skin", "brass")
	assert_eq(Entitlements.active_skin().id, "brass")
	Entitlements.clock = func() -> int: return 1000 + 86400
	assert_false(Entitlements.can_use_skin(brass))
	assert_eq(Entitlements.active_skin().id, "ivory", "falls back to a free skin")


func test_unlock_cannot_be_stretched() -> void:
	Entitlements.restore({"unlocks": {"skin:brass": 999999999}})
	assert_false(Entitlements.has("skin:brass"))


func test_pro_unlocks_everything() -> void:
	Entitlements.pro_enabled = true
	Entitlements.set_pro(true)
	assert_false(Entitlements.shows_ads())
	assert_true(DiceSkin.all().all(func(skin: DiceSkin) -> bool: return Entitlements.can_use_skin(skin)))


func test_four_free_and_four_premium_skins() -> void:
	assert_eq(DiceSkin.all().size(), 8)
	assert_eq(DiceSkin.all().filter(func(skin: DiceSkin) -> bool: return skin.premium).size(), 4)


func test_all_texts_exist_in_both_languages() -> void:
	var file := FileAccess.open("res://assets/i18n/strings.csv", FileAccess.READ)
	if file == null:
		pending("csv not readable")
		return
	file.get_csv_line()
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() >= 3:
			assert_false(line[1].is_empty() or line[2].is_empty(), line[0])
			var expression := RegEx.create_from_string("\\{\\w+\\}")
			var sorted := func(text: String) -> Array:
				var names := expression.search_all(text).map(func(found: RegExMatch) -> String: return found.get_string())
				names.sort()
				return names
			assert_eq(sorted.call(line[1]), sorted.call(line[2]), line[0])


func test_free_play_returns_to_your_own_dice() -> void:
	Game.select_dice(DiceSet.of({20: 1, 4: 2}))
	Game.select_preset("settlers_dice")
	Game.free_play()
	assert_eq(Game.preset, "")
	assert_eq(Game.dice_set.count(20), 1)
	assert_eq(Game.dice_set.count(4), 2)


func test_clearing_the_dice() -> void:
	Game.clear_dice()
	assert_true(Game.dice().is_empty())
	assert_false(Game.can_roll())
	assert_true(Game.add_die(8), "can be filled again")
	assert_true(Game.can_roll())


func test_clearing_does_not_touch_a_game() -> void:
	Game.select_preset("settlers_dice")
	Game.clear_dice()
	assert_eq(Game.dice().size(), 2)


func test_a_tile_keeps_its_table_texture() -> void:
	var tile := LookTile.make("x", false, false, "", func(t: LookTile) -> void: t.surface = "walnut", func() -> void: pass)
	assert_not_null(tile._texture)
	tile.free()


func test_every_sound_exists() -> void:
	for material: String in Feedback.LEVELS:
		for strength: float in [0.1, 0.9]:
			var last := ""
			for i in 20:
				var sound := Feedback._pick(material, strength)
				assert_true(ResourceLoader.exists("res://assets/sounds/%s.wav" % sound), sound)
				assert_ne(sound, last, "never the same sound twice in a row")
				last = sound
	for sound: String in ["tap", "hold", "good", "great", "bad"]:
		assert_true(ResourceLoader.exists("res://assets/sounds/%s.wav" % sound), sound)
	for surface in Surface.BASE:
		assert_true(Feedback.LEVELS.has(surface), surface)


func test_switching_games_keeps_everything() -> void:
	Players.add("Ann")
	Players.add("Bob")
	Game.select_preset(GamePreset.FIVE)
	_roll([5, 5, 5, 1, 2])
	Game.toggle_hold(0)
	Game.toggle_hold(1)
	_roll([5, 5, 5, 1, 2])
	var record := Game.last_record
	Game.select_preset(GamePreset.SETTLERS)
	assert_null(Game.last_record)
	assert_true(Game.is_parked(GamePreset.FIVE))
	_roll([3, 3])
	assert_eq(Players.current().name, "Bob")
	Game.select_preset(GamePreset.FIVE)
	assert_eq(Game.state.roll_in_turn, 2, "no extra roll and no lost turn")
	assert_eq(Game.held, [0, 1] as Array[int])
	assert_eq(Game.last_record, record)
	assert_eq(Players.current().name, "Ann", "still the turn of the same player")
	Game.select_preset(GamePreset.SETTLERS)
	assert_eq(Game.state.totals.values(), [1])
	assert_eq(Players.current().name, "Bob")


func test_parked_games_survive_a_restart() -> void:
	Game.select_preset(GamePreset.SETTLERS)
	_roll([3, 3])
	Game.free_play()
	Game.restore(JSON.parse_string(JSON.stringify(Game.to_dict())))
	assert_eq(Game.preset, "")
	Game.select_preset(GamePreset.SETTLERS)
	assert_eq(Game.state.rolls, 1)


func test_no_questions_before_an_ad_page_is_open() -> void:
	assert_false(Ads.answered)
	Ads.page_changed(false)
	assert_false(Ads.may_ask)
	assert_eq(Ads.step, Ads.Step.IDLE)


func test_a_table_opens_for_a_day() -> void:
	assert_true(Entitlements.can_use_surface("auto"))
	assert_true(Entitlements.can_use_surface("felt") and Entitlements.can_use_surface("linen"), "used by auto")
	assert_false(Entitlements.can_use_surface("walnut"))
	Entitlements.unlock_for_a_day(Entitlements.surface_item("walnut"))
	Settings.put("surface", "walnut")
	assert_eq(Entitlements.active_surface(), "walnut")
	Entitlements.clock = func() -> int: return 1000 + 86400
	assert_eq(Entitlements.active_surface(), "auto", "falls back")
	Settings.put("surface", "auto")
