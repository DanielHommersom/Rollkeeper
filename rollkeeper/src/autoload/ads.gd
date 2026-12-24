extends Node
## Advertising. Nothing is asked until somebody opens the library or the history for the first time, or has
## rolled five times and the dice lie still; after that the order is: UMP consent, then the iOS tracking question, then the ads SDK.
## Without permission from UMP the SDK is never initialised. With Pro nothing starts at all.
## The banner above the table disappears during a roll; an interstitial only follows ending a game
## or leaving the table after ten rolls, once the library or the history is on screen.

signal banner_changed(height_pixels: int)
## The height to keep free above the table, whether or not the banner is shown at this moment.
signal table_banner_changed(height_pixels: int)
signal privacy_changed

enum Step { IDLE, CONSENT, TRACKING, INITIALISING, READY }

var step := Step.IDLE
## True at a moment that suits a question: on a page with ads, or at the table with the dice lying still.
var may_ask := false
## Consent and tracking were answered in an earlier session, so starting shows no questions.
var answered := false
var policy: AdPolicy
## A question lies on top of the app. The phone may not start a roll underneath it.
var asking := false
## Rolls ever made, counted up to TABLE_BANNER_AFTER_ROLLS.
var rolls := 0
## Reports ad state in the console in debug builds.
var verbose := OS.is_debug_build()

var _banner := BannerSlot.new(MonetizationConfig.unit("banner"), false, _on_banner_failed)
var _table_banner := BannerSlot.new(MonetizationConfig.unit("table_banner"), true, _on_banner_failed)
## Time of the last failed start; without a connection it is not tried again after every roll.
var _failed_at := 0
var _interstitial: InterstitialAd
var _interstitial_time := 0
var _rewarded: RewardedAd
var _rewarded_time := 0
var _full_screen := false
var _rewarded_busy := false
## Somebody tapped "watch ad" and is waiting, so the questions may be asked now.
var _wants_reward := false
var _reward_action: Callable
var _reward_earned := false
# The plugin only keeps weak links to its callbacks, so they live here.
var _interstitial_loading: InterstitialAdLoadCallback
var _rewarded_loading: RewardedAdLoadCallback
var _interstitial_callbacks := FullScreenContentCallback.new()
var _rewarded_callbacks := FullScreenContentCallback.new()
var _reward_listener := OnUserEarnedRewardListener.new()
var _interstitial_loader: InterstitialAdLoader
var _rewarded_loader: RewardedAdLoader


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved: Dictionary = Storage.read("ads", {})
	policy = AdPolicy.new(_now(), int(saved.get("last_interstitial", 0)))
	answered = bool(saved.get("answered", false))
	rolls = int(saved.get("rolls", 0))
	Entitlements.changed.connect(_on_entitlements)
	Game.roll_finished.connect(_on_roll_finished)
	_banner.shown_changed.connect(banner_changed.emit)
	_banner.loaded_changed.connect(func(_height: int) -> void: _banner.update(get_window(), _full_screen))
	_table_banner.loaded_changed.connect(table_banner_changed.emit)
	_interstitial_callbacks.on_ad_dismissed_full_screen_content = _on_interstitial_closed
	_interstitial_callbacks.on_ad_failed_to_show_full_screen_content = func(_error: AdError) -> void: _on_interstitial_closed()
	_rewarded_callbacks.on_ad_dismissed_full_screen_content = _on_rewarded_closed
	_rewarded_callbacks.on_ad_failed_to_show_full_screen_content = func(_error: AdError) -> void: _on_rewarded_closed()
	_reward_listener.on_user_earned_reward = func(_item: RewardedItem) -> void: _reward_earned = true


func supported() -> bool:
	return OS.get_name() == "iOS" and Engine.has_singleton("PoingGodotAdMob")


# --- Start-up: consent, tracking, SDK ----------------------------------------

## Called by the main screen: `suits` is true at a moment when a question may appear.
func page_changed(suits: bool) -> void:
	may_ask = suits
	start.call_deferred()


func start() -> void:
	if step != Step.IDLE or not (_suits() or answered) or not supported() or not Entitlements.shows_ads():
		return
	if _failed_at and absi(_now() - _failed_at) < MonetizationConfig.AD_RETRY_DELAY:
		return
	step = Step.CONSENT
	# No tag for children or under-age users: the app is not directed at children.
	UserMessagingPlatform.consent_information.update(ConsentRequestParameters.new(), _on_consent_info, func(error: FormError) -> void:
		_log("consent info failed: " + error.message)
		# Offline: an answer from an earlier session still counts.
		_after_consent())


func _suits() -> bool:
	return may_ask or (_wants_reward and not Game.rolling)


func _on_consent_info() -> void:
	privacy_changed.emit()
	if UserMessagingPlatform.consent_information.get_consent_status() != ConsentInformation.ConsentStatus.REQUIRED:
		_after_consent()
		return
	UserMessagingPlatform.load_consent_form(func(form: ConsentForm) -> void:
		if not _suits():
			# Back at the table in the meantime: ask again on the next visit.
			step = Step.IDLE
			return
		asking = true
		form.show(func(_error: FormError) -> void:
			asking = false
			_after_consent()),
		func(error: FormError) -> void:
			_log("consent form failed: " + error.message)
			_after_consent())


## NOT_REQUIRED or OBTAINED. "Obtained" means answered; the SDK itself reads what was chosen.
static func consent_allows(status: int) -> bool:
	return status in [ConsentInformation.ConsentStatus.NOT_REQUIRED, ConsentInformation.ConsentStatus.OBTAINED]


func _after_consent() -> void:
	if step != Step.CONSENT:
		return
	if not consent_allows(UserMessagingPlatform.consent_information.get_consent_status()):
		_log("no consent yet, ads stay off")
		_failed_at = _now()
		step = Step.IDLE
		return
	if not (_suits() or answered):
		step = Step.IDLE
		return
	step = Step.TRACKING
	if Native.available():
		asking = not answered
		Native.event.connect(_on_native_event)
		Native.send("tracking")
	else:
		_initialise()


func _on_native_event(data: Dictionary) -> void:
	if data.get("event") == "tracking" and step == Step.TRACKING:
		Native.event.disconnect(_on_native_event)
		asking = false
		_initialise()


func _initialise() -> void:
	step = Step.INITIALISING
	if not answered:
		answered = true
		Storage.queue("ads", _to_dict)
	var configuration := RequestConfiguration.new()
	configuration.max_ad_content_rating = MonetizationConfig.MAX_AD_CONTENT_RATING
	MobileAds.set_request_configuration(configuration)
	MobileAds.set_ios_app_pause_on_background(true)
	var listener := OnInitializationCompleteListener.new()
	listener.on_initialization_complete = func(_status: InitializationStatus) -> void:
		step = Step.READY
		_log("ready")
		if Entitlements.shows_ads():
			_load_interstitial()
			_load_banners()
		_load_rewarded()
	MobileAds.initialize(listener)


func needs_privacy_button() -> bool:
	return supported() and UserMessagingPlatform.consent_information.get_privacy_options_requirement_status() == ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED


func show_privacy_options() -> void:
	UserMessagingPlatform.show_privacy_options_form(func(_error: FormError) -> void: privacy_changed.emit())


# --- Banners -----------------------------------------------------------------

## `bottom` is where the banner must end, in screen pixels from the top.
func place_banner(wanted: bool, bottom: float) -> void:
	_banner.place(wanted and not _full_screen and Entitlements.shows_ads(), bottom, get_window())


## The banner above the dice table; `top` is where it begins, in screen pixels.
func place_table_banner(wanted: bool, top: float) -> void:
	_table_banner.place(wanted and not _full_screen and Entitlements.shows_ads(), top, get_window())


func banner_visible() -> bool:
	return _banner.shown or _table_banner.shown


func table_banner_visible() -> bool:
	return _table_banner.shown


func _load_banners() -> void:
	if step != Step.READY or not Entitlements.shows_ads():
		return
	_banner.load_ad()
	if AdPolicy.table_unlocked(rolls):
		_table_banner.load_ad()


func _on_roll_finished(_record: RollRecord) -> void:
	policy.rolls += 1
	if AdPolicy.table_unlocked(rolls):
		return
	rolls += 1
	Storage.queue("ads", _to_dict)
	_load_banners()


func _update_banners() -> void:
	_banner.update(get_window(), _full_screen)
	_table_banner.update(get_window(), _full_screen)


# --- Interstitial ------------------------------------------------------------

## Call only at a natural break, away from the table.
func show_interstitial() -> bool:
	if not Entitlements.shows_ads() or _interstitial == null or _full_screen or Game.rolling or not policy.allows_interstitial(_now()):
		return false
	if _now() - _interstitial_time > MonetizationConfig.AD_LIFETIME:
		_drop_interstitial()
		_load_interstitial()
		return false
	policy.interstitial_shown(_now())
	Storage.queue("ads", _to_dict)
	_full_screen = true
	_update_banners()
	_interstitial.show()
	return true


## The library or the history was opened from the table.
func show_after_table() -> bool:
	return policy.allows_after_table(_now()) and show_interstitial()


func _load_interstitial() -> void:
	if _interstitial or step != Step.READY or not Entitlements.shows_ads():
		return
	_interstitial_loading = InterstitialAdLoadCallback.new()
	_interstitial_loading.on_ad_loaded = func(ad: InterstitialAd) -> void:
		_interstitial = ad
		_interstitial_time = _now()
		ad.full_screen_content_callback = _interstitial_callbacks
		_log("interstitial loaded")
	_interstitial_loading.on_ad_failed_to_load = func(error: LoadAdError) -> void:
		_log("interstitial failed: " + error.message)
		_retry(_load_interstitial)
	_interstitial_loader = InterstitialAdLoader.new()
	_interstitial_loader.load(MonetizationConfig.unit("interstitial"), AdRequest.new(), _interstitial_loading)


func _drop_interstitial() -> void:
	if _interstitial:
		_interstitial.destroy()
		_interstitial = null


func _on_interstitial_closed() -> void:
	_full_screen = false
	_drop_interstitial()
	_update_banners()
	_load_interstitial()


# --- Rewarded ----------------------------------------------------------------

func rewarded_ready() -> bool:
	return _rewarded != null and not _full_screen and _now() - _rewarded_time <= MonetizationConfig.AD_LIFETIME


## Gets an ad ready for somebody who wants to watch one; asks for consent first when that has not happened yet.
func prepare_rewarded() -> bool:
	if rewarded_ready():
		return true
	if not supported():
		return false
	if _rewarded and not _full_screen:
		_drop_rewarded() # Expired.
	_wants_reward = true
	start()
	_load_rewarded()
	var waited := 0.0
	while _wants_reward and not rewarded_ready() and step != Step.IDLE and waited < MonetizationConfig.REWARDED_WAIT:
		await get_tree().process_frame
		if not asking:
			waited += get_process_delta_time()
	_wants_reward = false
	return rewarded_ready()


## The offer was closed: no question may appear any more on its account.
func forget_reward() -> void:
	_wants_reward = false


## Runs `on_reward` only when the ad was watched long enough.
func show_rewarded(on_reward: Callable) -> bool:
	if not rewarded_ready() or Game.rolling:
		if _rewarded and not _full_screen and not rewarded_ready():
			_drop_rewarded()
		_load_rewarded()
		return false
	_reward_action = on_reward
	_reward_earned = false
	_full_screen = true
	_update_banners()
	_rewarded.show(_reward_listener)
	return true


func _load_rewarded() -> void:
	if _rewarded or _rewarded_busy or step != Step.READY or Entitlements.pro:
		return
	_rewarded_busy = true
	_rewarded_loading = RewardedAdLoadCallback.new()
	_rewarded_loading.on_ad_loaded = func(ad: RewardedAd) -> void:
		_rewarded_busy = false
		_rewarded = ad
		_rewarded_time = _now()
		ad.full_screen_content_callback = _rewarded_callbacks
		_log("rewarded loaded")
	_rewarded_loading.on_ad_failed_to_load = func(error: LoadAdError) -> void:
		_rewarded_busy = false
		_log("rewarded failed: " + error.message)
		_retry(_load_rewarded)
	_rewarded_loader = RewardedAdLoader.new()
	_rewarded_loader.load(MonetizationConfig.unit("rewarded"), AdRequest.new(), _rewarded_loading)


func _drop_rewarded() -> void:
	if _rewarded:
		_rewarded.destroy()
		_rewarded = null


func _on_rewarded_closed() -> void:
	_full_screen = false
	_drop_rewarded()
	_update_banners()
	# The reward can arrive just after the ad closes.
	await get_tree().create_timer(0.3).timeout
	if _reward_earned and _reward_action.is_valid():
		_reward_action.call()
	_reward_action = Callable()
	_load_rewarded()


# --- Helpers -----------------------------------------------------------------

func _on_entitlements() -> void:
	if not Entitlements.shows_ads():
		_banner.remove()
		_table_banner.remove()
		_drop_interstitial()
		_drop_rewarded()
	elif step == Step.IDLE:
		start()


func _to_dict() -> Dictionary:
	return {"last_interstitial": policy.last_interstitial, "answered": answered, "rolls": rolls}


func _retry(action: Callable) -> void:
	get_tree().create_timer(MonetizationConfig.AD_RETRY_DELAY).timeout.connect(action)


func _on_banner_failed(error: LoadAdError) -> void:
	_log("banner failed: " + error.message)
	_retry(_load_banners)


func _now() -> int:
	return int(Time.get_unix_time_from_system())


func _log(text: String) -> void:
	if verbose:
		print("[Ads] ", text)
