class_name AdPolicy
extends RefCounted
## When an interstitial is allowed. Pure logic; times are seconds.

var session_start := 0
var last_interstitial := 0 ## 0 = never.
var rolls := 0 ## Since the last interstitial, in this session.


func _init(now := 0, p_last_interstitial := 0) -> void:
	session_start = now
	# A time in the future means the clock was changed.
	last_interstitial = mini(p_last_interstitial, now)


func allows_interstitial(now: int) -> bool:
	if now - session_start < MonetizationConfig.FIRST_AD_DELAY:
		return false
	return last_interstitial == 0 or now - last_interstitial >= MonetizationConfig.INTERSTITIAL_INTERVAL


func interstitial_shown(now: int) -> void:
	last_interstitial = now
	rolls = 0


## Leaving the table is only a natural break when somebody has really been rolling.
func allows_after_table(now: int) -> bool:
	return rolls >= MonetizationConfig.INTERSTITIAL_AFTER_ROLLS and allows_interstitial(now)


static func banner_allowed(tab: String, shows_ads: bool, covered: bool) -> bool:
	return shows_ads and not covered and MonetizationConfig.BANNER_TABS.has(tab)


## The banner above the dice table: only while the dice lie still, and not for a new user.
static func table_banner_allowed(tab: String, shows_ads: bool, covered: bool, calm: bool, rolls: int) -> bool:
	return tab == "table" and shows_ads and not covered and calm and table_unlocked(rolls)


static func table_unlocked(rolls: int) -> bool:
	return rolls >= MonetizationConfig.TABLE_BANNER_AFTER_ROLLS
