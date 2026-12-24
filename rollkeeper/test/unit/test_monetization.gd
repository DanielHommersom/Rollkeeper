extends GutTest


func before_each() -> void:
	Storage.directory = "user://test"
	DirAccess.make_dir_recursive_absolute("user://test")
	Entitlements.pro_enabled = true
	Entitlements.restore({})
	Purchases.busy = false


func after_all() -> void:
	Entitlements.pro_enabled = MonetizationConfig.PRO_ENABLED
	Entitlements.restore({})
	Storage.flush()
	Storage.directory = "user://"


func test_no_interstitial_in_the_first_three_minutes() -> void:
	var policy := AdPolicy.new(10000)
	assert_false(policy.allows_interstitial(10000))
	assert_false(policy.allows_interstitial(10179))
	assert_true(policy.allows_interstitial(10180))


func test_at_most_one_per_five_minutes() -> void:
	var policy := AdPolicy.new(10000)
	policy.interstitial_shown(10200)
	assert_false(policy.allows_interstitial(10499))
	assert_true(policy.allows_interstitial(10500))


func test_the_interval_survives_a_restart() -> void:
	var policy := AdPolicy.new(10000, 9950)
	assert_false(policy.allows_interstitial(10200))
	assert_true(policy.allows_interstitial(10250))


func test_a_changed_clock_does_not_block_forever() -> void:
	var policy := AdPolicy.new(10000, 99999999)
	assert_true(policy.allows_interstitial(10300))


func test_table_banner_only_while_the_dice_lie_still() -> void:
	assert_true(AdPolicy.table_banner_allowed("table", true, false, true, 5))
	assert_false(AdPolicy.table_banner_allowed("table", true, false, false, 5), "during a roll")
	assert_false(AdPolicy.table_banner_allowed("table", true, false, true, 4), "a new user")
	assert_false(AdPolicy.table_banner_allowed("table", true, true, true, 5), "behind a sheet")
	assert_false(AdPolicy.table_banner_allowed("table", false, false, true, 5), "Pro")
	assert_false(AdPolicy.table_banner_allowed("library", true, false, true, 5))
	assert_false(AdPolicy.table_banner_allowed("", true, false, true, 5), "between two pages")


func test_bottom_banner_only_in_library_and_history() -> void:
	assert_false(AdPolicy.banner_allowed("table", true, false))
	assert_false(AdPolicy.banner_allowed("settings", true, false))
	assert_true(AdPolicy.banner_allowed("library", true, false))
	assert_true(AdPolicy.banner_allowed("history", true, false))
	assert_false(AdPolicy.banner_allowed("library", false, false), "Pro")
	assert_false(AdPolicy.banner_allowed("library", true, true), "behind a sheet")


func test_unknown_consent_blocks_ads() -> void:
	assert_false(Ads.consent_allows(ConsentInformation.ConsentStatus.UNKNOWN))
	assert_false(Ads.consent_allows(ConsentInformation.ConsentStatus.REQUIRED))
	assert_true(Ads.consent_allows(ConsentInformation.ConsentStatus.OBTAINED))


func test_caps_match_the_brief() -> void:
	assert_gte(MonetizationConfig.INTERSTITIAL_INTERVAL, 300)
	assert_gte(MonetizationConfig.FIRST_AD_DELAY, 180)


func test_ad_ids_belong_together() -> void:
	# Godot leaves the setting out while it equals the plugin's default, Google's test app.
	var app: String = ProjectSettings.get_setting("admob/general/ios/app_id", MonetizationConfig.TEST.app)
	var live := MonetizationConfig.LIVE
	assert_eq(live.keys(), MonetizationConfig.TEST.keys())
	if live.values().all(func(id: String) -> bool: return id.is_empty()):
		assert_eq(app, MonetizationConfig.TEST.app, "no ids of our own yet")
		return
	assert_eq(app, live.app)
	var publisher := live.app.get_slice("~", 0)
	assert_ne(publisher, MonetizationConfig.TEST.app.get_slice("~", 0), "a test id")
	var seen := {}
	for kind: String in live:
		seen[live[kind]] = true
		assert_true(live[kind].begins_with(publisher + ("~" if kind == "app" else "/")), kind)
	assert_eq(seen.size(), live.size(), "every place has an ad unit of its own")


func test_debug_builds_only_show_test_ads() -> void:
	for kind in MonetizationConfig.TEST:
		assert_eq(MonetizationConfig.unit(kind), MonetizationConfig.TEST[kind])


func test_leaving_the_table_counts_after_ten_rolls() -> void:
	var policy := AdPolicy.new(10000)
	policy.rolls = 9
	assert_false(policy.allows_after_table(10300))
	policy.rolls = 10
	assert_false(policy.allows_after_table(10100), "the first three minutes")
	assert_true(policy.allows_after_table(10300))
	policy.interstitial_shown(10300)
	assert_false(policy.allows_after_table(10900), "ten new rolls are needed")
	policy.rolls = 10
	assert_false(policy.allows_after_table(10599), "five minutes")
	assert_true(policy.allows_after_table(10600))


func test_purchase_events() -> void:
	watch_signals(Purchases)
	Purchases.handle({"event": "product", "price": "€ 3,99"})
	assert_eq(Purchases.price, "€ 3,99")
	Purchases.handle({"event": "ownership", "owned": true})
	assert_true(Entitlements.pro)
	Purchases.handle({"event": "purchase", "result": "success"})
	assert_signal_emitted_with_parameters(Purchases, "message", ["PRO_ACTIVE"])
	Purchases.handle({"event": "ownership", "owned": false})
	assert_false(Entitlements.pro, "refunded")


func test_cancelling_is_silent() -> void:
	watch_signals(Purchases)
	Purchases.handle({"event": "purchase", "result": "cancelled"})
	assert_signal_not_emitted(Purchases, "message")


func test_restore_without_purchase() -> void:
	watch_signals(Purchases)
	Purchases.handle({"event": "restore", "result": "nothing"})
	assert_signal_emitted_with_parameters(Purchases, "message", ["PRO_NOTHING"])


func test_native_bridge_loads_and_answers() -> void:
	if not ClassDB.class_exists(&"RollkeeperNative"):
		pending("no native library on this platform")
		return
	var bridge: Object = ClassDB.instantiate(&"RollkeeperNative")
	assert_eq(bridge.call(&"poll"), "")
	bridge.call(&"send", "unknown", "é")
	assert_eq(bridge.call(&"poll"), "")
	bridge.free()


func test_switched_off_pro_is_ignored() -> void:
	Entitlements.pro_enabled = false
	Entitlements.restore({"pro": true})
	assert_false(Entitlements.pro, "a saved purchase does not count")
	Entitlements.set_pro(true)
	assert_true(Entitlements.shows_ads())


func test_first_release_has_ads_only() -> void:
	assert_false(MonetizationConfig.PRO_ENABLED)
