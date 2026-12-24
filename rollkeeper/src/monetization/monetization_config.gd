class_name MonetizationConfig
extends RefCounted
## The one place for ad units, caps and product ids.
##
## LIVE holds the ids from the AdMob console; its app id is also in Project Settings > admob/general/ios/app_id.
## A unit test checks that they belong together. Debug builds always use Google's test ads, so that nobody can
## click a real ad while developing.

const TEST: Dictionary[String, String] = {
	"app": "ca-app-pub-3940256099942544~1458002511",
	"table_banner": "ca-app-pub-3940256099942544/2934735716",
	"banner": "ca-app-pub-3940256099942544/2934735716",
	"interstitial": "ca-app-pub-3940256099942544/4411468910",
	"rewarded": "ca-app-pub-3940256099942544/1712485313",
}
## Four ad units, so that AdMob reports the earnings of each place separately.
const LIVE: Dictionary[String, String] = {
	"app": "ca-app-pub-3366446717708247~9978225381",
	"table_banner": "ca-app-pub-3366446717708247/6090951266", # Banner above the dice table
	"banner": "ca-app-pub-3366446717708247/5004411944", # Banner in Library and History
	"interstitial": "ca-app-pub-3366446717708247/2151706258", # After a game, or after leaving the table
	"rewarded": "ca-app-pub-3366446717708247/1525020294", # Opens a skin or a table for 24 hours
}

## Seconds.
const INTERSTITIAL_INTERVAL := 5 * 60
const FIRST_AD_DELAY := 3 * 60
## Rolls since the last interstitial before leaving the table counts as a natural break.
const INTERSTITIAL_AFTER_ROLLS := 10
## How long the "watch ad" button waits for an ad, questions about consent not included.
const REWARDED_WAIT := 10.0
const AD_RETRY_DELAY := 60.0
## Loaded full-screen ads expire after an hour.
const AD_LIFETIME := 55 * 60

const MAX_AD_CONTENT_RATING := "PG"
const BANNER_TABS: Array[String] = ["library", "history"]
## The first rolls ever are without a banner above the table and without questions.
const TABLE_BANNER_AFTER_ROLLS := 5
## Seconds without rolling before the banner above the table (re)appears.
const TABLE_BANNER_CALM := 1.2

## Version 1 earns with ads only. While this is false nothing of Pro is visible, the App Store is never
## contacted and a saved purchase is ignored. Set it to true to bring the one-time purchase back.
const PRO_ENABLED := false
const PRO_PRODUCT := "nl.digitaldiamonds.rollkeeper.pro"


static func unit(kind: String) -> String:
	return TEST[kind] if OS.is_debug_build() or LIVE[kind].is_empty() else LIVE[kind]
