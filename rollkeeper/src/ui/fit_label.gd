class_name FitLabel
extends Label
## One line of text that becomes smaller when a long translation does not fit its width.

const SMALLEST := 8

var _normal := 0


static func make(p_text: String, variation: String) -> FitLabel:
	var result := FitLabel.new()
	result.text = p_text
	result.theme_type_variation = variation
	result.clip_text = true
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit.call_deferred() # Only then the theme, and with it the normal size, is known.


func _fit() -> void:
	if not is_inside_tree():
		return
	if _normal == 0:
		_normal = get_theme_font_size("font_size")
	var width := get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _normal).x
	var fitting := clampi(floori(_normal * size.x / maxf(width, 1.0)), SMALLEST, _normal)
	if fitting != get_theme_font_size("font_size"):
		add_theme_font_size_override("font_size", fitting)
