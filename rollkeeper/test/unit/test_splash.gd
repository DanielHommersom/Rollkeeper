extends GutTest
## The splashes at launch: first the studio, then the game, and nothing gets through them.

var _main: Control


func before_each() -> void:
	Storage.directory = "user://test"
	DirAccess.make_dir_recursive_absolute("user://test")
	Settings.put("sound", false)
	Ads.rolls = 50 # Somebody who normally sees the banner straight away.
	_main = load("res://scenes/main.tscn").instantiate()
	add_child_autofree(_main)


func after_each() -> void:
	Ads.rolls = 0
	Ads.page_changed(false)


func after_all() -> void:
	Settings.put("sound", true)
	Storage.flush()
	Storage.directory = "user://"


## Follows the splash until it is gone; returns its stages in order.
func _watch(tap: bool) -> Array:
	var stages := []
	while _main._splash:
		var splash: Splash = _main._splash
		if stages.is_empty() or stages.back() != splash.stage:
			stages.append(splash.stage)
			if tap:
				splash.skip()
		assert_true(_main.is_covered())
		if Ads.may_ask or Ads._table_banner.wanted:
			fail_test("an ad or a question during the splash")
			break
		await get_tree().process_frame
	return stages


func test_studio_first_then_the_game() -> void:
	_main.play_splash()
	var started := Engine.get_process_frames()
	assert_eq(await _watch(false), [Splash.Stage.STUDIO, Splash.Stage.GAME, Splash.Stage.LEAVING])
	assert_gt(Engine.get_process_frames() - started, 60)
	assert_false(_main.is_covered())
	await wait_seconds(MonetizationConfig.TABLE_BANNER_CALM + 0.3)
	assert_true(Ads.may_ask, "afterwards everything works as before")


func test_a_tap_skips_one_splash_at_a_time() -> void:
	_main.play_splash()
	assert_eq(await _watch(true), [Splash.Stage.STUDIO, Splash.Stage.GAME, Splash.Stage.LEAVING])


func test_no_splash_when_the_app_is_part_of_something_else() -> void:
	assert_null(_main._splash)
