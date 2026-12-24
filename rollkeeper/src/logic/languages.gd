class_name Languages
extends RefCounted
## The languages of the app, and how dates and numbers are written in them.
## A new language needs: a line here, assets/i18n/<code>.csv, and the translation in the project settings.

const NAMES: Dictionary[String, String] = {
	"id": "Bahasa Indonesia", "ms": "Bahasa Melayu", "ca": "Català", "cs": "Čeština", "da": "Dansk", "de": "Deutsch",
	"en": "English", "es": "Español", "fr": "Français", "hr": "Hrvatski", "it": "Italiano", "hu": "Magyar",
	"nl": "Nederlands", "nb": "Norsk bokmål", "pl": "Polski", "pt_BR": "Português (Brasil)", "pt_PT": "Português (Portugal)",
	"ro": "Română", "sk": "Slovenčina", "fi": "Suomi", "sv": "Svenska", "vi": "Tiếng Việt", "tr": "Türkçe",
	"el": "Ελληνικά", "ru": "Русский", "uk": "Українська", "he": "עברית", "ar": "العربية", "hi": "हिन्दी", "th": "ไทย",
	"ko": "한국어", "ja": "日本語", "zh_Hans": "简体中文", "zh_Hant": "繁體中文",
}
const FALLBACK := "en"
## Older or broader codes for the same language.
const ALIASES: Dictionary[String, String] = {"no": "nb", "nn": "nb", "iw": "he", "in": "id", "bs": "hr"}
const TRADITIONAL: Array[String] = ["Hant", "TW", "HK", "MO"]
const DECIMAL_POINT: Array[String] = ["en", "zh_Hans", "zh_Hant", "ja", "ko", "th", "hi", "he", "ms", "ar"]
const DATES: Dictionary[String, String] = {
	"en": "{y}-{0m}-{0d}", "sv": "{y}-{0m}-{0d}", "nl": "{d}-{0m}-{y}", "ja": "{y}/{0m}/{0d}", "zh_Hans": "{y}/{m}/{d}",
	"zh_Hant": "{y}/{m}/{d}", "ko": "{y}. {m}. {d}.", "hu": "{y}. {0m}. {0d}.",
}
const DATE_WITH_DOTS: Array[String] = ["de", "cs", "da", "fi", "nb", "pl", "ro", "ru", "sk", "tr", "uk", "hr", "he"]


## The best language of the app for what the device asks, e.g. "pt_PT", "zh-Hant_HK" or "de_AT".
static func match_locale(locale: String) -> String:
	var parts := locale.replace("-", "_").split("_")
	var language := parts[0].to_lower()
	language = ALIASES.get(language, language)
	if language == "zh":
		return "zh_Hant" if TRADITIONAL.any(func(part: String) -> bool: return parts.has(part)) and not parts.has("Hans") else "zh_Hans"
	if language == "pt":
		return "pt_BR" if parts.size() == 1 or parts.has("BR") else "pt_PT"
	return language if NAMES.has(language) else FALLBACK


static func current() -> String:
	return match_locale(TranslationServer.get_locale())


static func decimal(value: float) -> String:
	var text := "%.1f" % value
	return text if DECIMAL_POINT.has(current()) else text.replace(".", ",")


static func date(year: int, month: int, day: int) -> String:
	var pattern: String = DATES.get(current(), "{d}.{m}.{y}" if DATE_WITH_DOTS.has(current()) else "{0d}/{0m}/{y}")
	return pattern.format({"y": year, "m": month, "d": day, "0m": "%02d" % month, "0d": "%02d" % day})
