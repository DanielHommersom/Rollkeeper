extends Node
## User preferences. `changed` carries the name of the preference.

signal changed(key: String)

const DEFAULTS := {
	"appearance": "system", # system, light, dark
	"language": "system", # system or a code from Languages.NAMES
	"quick_mode": false,
	"swipe": true,
	"shake": true,
	"sound": true,
	"haptics": true,
	"keep_awake": true,
	"pips": true,
	"auto_advance": true,
	"skin": "ivory",
	"surface": "auto",
}

var _values := DEFAULTS.duplicate()
var _was_dark := false


func _ready() -> void:
	restore(Storage.read("settings", {}))
	_was_dark = is_dark()
	_apply_language()
	DisplayServer.screen_set_keep_on(value("keep_awake"))
	if DisplayServer.is_dark_mode_supported():
		DisplayServer.set_system_theme_change_callback(_system_theme_changed)


## Takes over known keys of the right type; everything else keeps its default.
func restore(data: Dictionary) -> void:
	for key: String in DEFAULTS:
		if typeof(data.get(key)) == typeof(DEFAULTS[key]):
			_values[key] = data[key]


func value(key: String) -> Variant:
	return _values[key]


func put(key: String, new_value: Variant) -> void:
	assert(DEFAULTS.has(key) and typeof(new_value) == typeof(DEFAULTS[key]))
	if _values[key] == new_value:
		return
	_values[key] = new_value
	Storage.queue("settings", func() -> Dictionary: return _values)
	if key == "language":
		_apply_language()
	elif key == "keep_awake":
		DisplayServer.screen_set_keep_on(new_value)
	changed.emit(key)


func is_dark() -> bool:
	match value("appearance"):
		"light":
			return false
		"dark":
			return true
	return DisplayServer.is_dark_mode() if DisplayServer.is_dark_mode_supported() else true


func _system_theme_changed() -> void:
	if is_dark() != _was_dark:
		_was_dark = is_dark()
		changed.emit("appearance")


func _apply_language() -> void:
	var language: String = value("language")
	if language == "system":
		language = OS.get_locale()
	language = Languages.match_locale(language)
	TranslationServer.set_locale(language)
