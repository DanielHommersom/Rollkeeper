class_name SafeArea
extends RefCounted
## Notch and home indicator, in interface units. position = left/top, end = right/bottom inset.


static func insets(window: Window) -> Rect2:
	var screen := Vector2(window.size)
	if not OS.has_feature("mobile") or screen.x <= 0.0:
		return Rect2(0, 10, 0, 0)
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var factor := window.get_visible_rect().size / screen
	var top_left := safe.position * factor
	var bottom_right := ((screen - safe.end) * factor).max(Vector2.ZERO)
	var result := Rect2()
	result.position = top_left
	result.end = bottom_right
	return result
