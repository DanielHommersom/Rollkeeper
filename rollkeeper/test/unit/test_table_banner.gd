extends GutTest
## The banner above the table on the real main screen. There is no ad SDK here, so `wanted` stands for "on screen".

const HEIGHT := 50

var _main: Control


func before_each() -> void:
	Storage.directory = "user://test"
	DirAccess.make_dir_recursive_absolute("user://test")
	Ads.rolls = 0
	Ads.asking = false
	Settings.put("sound", false)
	Settings.put("quick_mode", false)
	Game.free_play()
	Game.select_dice(DiceSet.of({6: 2}))
	_main = load("res://scenes/main.tscn").instantiate()
	add_child_autofree(_main)
	await wait_physics_frames(10)


func after_all() -> void:
	Ads.rolls = 0
	Ads.page_changed(false)
	Settings.put("sound", true)
	Storage.flush()
	Storage.directory = "user://"


func _seen() -> bool:
	return Ads._table_banner.wanted


## Rolls and returns how many frames the banner was wanted while the dice were moving.
func _roll_and_watch() -> int:
	var seen := 0
	Game.roll()
	while Game.rolling:
		if _seen():
			seen += 1
		await get_tree().process_frame
	return seen


func _calm_down() -> void:
	await wait_seconds(MonetizationConfig.TABLE_BANNER_CALM + 0.3)


func test_new_users_first_get_five_rolls_in_peace() -> void:
	Settings.put("quick_mode", true)
	for i in 5:
		assert_false(_seen())
		assert_false(Ads.may_ask, "no question after %d rolls" % i)
		await Game.roll()
		await _calm_down()
	assert_eq(Ads.rolls, 5)
	assert_true(Ads.may_ask, "now a question suits")
	assert_false(_seen(), "nothing loaded yet")


func test_never_during_a_roll() -> void:
	Ads.rolls = 5
	Ads.table_banner_changed.emit(HEIGHT)
	await wait_physics_frames(10)
	assert_true(_seen(), "before the first roll")
	for i in 3:
		assert_eq(await _roll_and_watch(), 0)
		assert_false(_seen(), "not at once after the result")
		assert_false(Ads.may_ask)
		await _calm_down()
		assert_true(_seen())


func test_the_table_only_moves_with_a_new_roll() -> void:
	Ads.rolls = 5
	Settings.put("quick_mode", true)
	await Game.roll()
	var table: TableScreen = _main._screens["table"]
	var top := table._top_margin.get_theme_constant("margin_top")
	Ads.table_banner_changed.emit(HEIGHT)
	await _calm_down()
	assert_eq(table._top_margin.get_theme_constant("margin_top"), top, "dice are lying there")
	assert_false(_seen(), "no room yet")
	await Game.roll()
	await _calm_down()
	assert_gt(table._top_margin.get_theme_constant("margin_top"), top + int(TableScreen.BANNER_GAP))
	assert_true(_seen())


func test_gone_on_other_pages_and_behind_a_sheet() -> void:
	Ads.rolls = 5
	Ads.table_banner_changed.emit(HEIGHT)
	await wait_physics_frames(10)
	assert_true(_seen())
	PlayersSheet.show_in(_main)
	await wait_physics_frames(5)
	assert_false(_seen(), "behind a sheet")
	for sheet in _main.overlay().get_children():
		sheet.queue_free()
	await wait_physics_frames(5)
	assert_true(_seen())
	await _main.show_tab("settings")
	assert_false(_seen())
	assert_false(Ads.may_ask)
	await _main.show_tab("table")
	assert_true(_seen())


func test_leaving_the_table_is_noticed_once() -> void:
	await _main.show_tab("settings")
	assert_true(_main._left_table, "no ad in settings, so it still counts")
	await _main.show_tab("library")
	assert_false(_main._left_table)
	await _main.show_tab("history")
	assert_false(_main._left_table, "between two pages is not leaving the table")
	await _main.show_tab("settings")
	await _main.show_tab("table")
	assert_false(_main._left_table)


func test_looks_can_be_chosen_while_changing_the_dice() -> void:
	Entitlements.restore({})
	Settings.put("skin", "ivory")
	var sheet := DiceSheet.show_in(_main)
	await wait_physics_frames(5)
	var tiles := sheet.find_children("*", "LookTile", true, false)
	assert_eq(tiles.size(), DiceSkin.all().size() + Surface.IDS.size())
	assert_eq(tiles.filter(func(tile: LookTile) -> bool: return tile.locked).size(), 6)
	tiles[1].pressed.emit()
	await wait_physics_frames(3)
	assert_eq(Entitlements.active_skin().id, "obsidian")
	Game.add_die(20)
	await wait_physics_frames(3)
	tiles = sheet.find_children("*", "LookTile", true, false)
	assert_true(tiles[1].active)
	tiles[4].pressed.emit()
	await wait_physics_frames(3)
	assert_eq(_main.overlay().get_child_count(), 2, "the offer lies on top")
	assert_eq(Entitlements.active_skin().id, "obsidian", "not without an ad")
	Settings.put("skin", "ivory")


func test_many_dice_stay_readable_above_the_sheet() -> void:
	Settings.put("quick_mode", true)
	Game.select_dice(DiceSet.of({6: 8, 20: 8, 2: 4}))
	await Game.roll()
	var table: TableScreen = _main._screens["table"]
	table._choose_dice()
	await wait_seconds(0.8)
	assert_true(table._table.shows(Game.faces), "the same faces")
	table._sheet.close()
	await wait_seconds(0.5)
	assert_true(table._table.shows(Game.faces))
