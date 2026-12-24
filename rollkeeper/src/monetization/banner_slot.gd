class_name BannerSlot
extends RefCounted
## One native banner as wide as the screen: loads it, puts it in its place and hides it. It lies on top of everything Godot draws.

## The height in pixels, once an ad has arrived. 0 when the banner is removed.
signal loaded_changed(height: int)
## The height in pixels while the banner is on screen, otherwise 0.
signal shown_changed(height: int)

var wanted := false
var shown := false
var loaded := false
## Where the banner touches, in screen pixels from the top: its top or its bottom side.
var edge := 0.0

var _unit := ""
var _at_top := false
var _view: AdView
# The plugin only keeps a weak link to it.
var _listener := AdListener.new()


func _init(unit: String, at_top: bool, failed: Callable) -> void:
	_unit = unit
	_at_top = at_top
	_listener.on_ad_loaded = _on_loaded
	_listener.on_ad_failed_to_load = func(error: LoadAdError) -> void:
		# A failed refresh keeps the ad that is already there.
		if not loaded:
			remove()
		failed.call(error)


func load_ad() -> void:
	if _view:
		return
	var size := AdSize.get_current_orientation_anchored_adaptive_banner_ad_size(AdSize.FULL_WIDTH)
	_view = AdView.new(_unit, size, AdPosition.TOP if _at_top else AdPosition.BOTTOM)
	_view.ad_listener = _listener
	_view.hide()
	_view.load_ad(AdRequest.new())


func height() -> int:
	return _view.get_height_in_pixels() if _view and loaded else 0


func place(p_wanted: bool, p_edge: float, window: Window) -> void:
	wanted = p_wanted
	edge = p_edge
	update(window, false)


func update(window: Window, full_screen: bool) -> void:
	shown = false
	if _view and loaded:
		if wanted and not full_screen:
			var scale := DisplayServer.screen_get_scale()
			var left := (window.size.x - _view.get_width_in_pixels()) / 2.0
			var top := edge if _at_top else edge - height()
			_view.set_position(AdPosition.custom(int(left / scale), int(top / scale)))
			_view.show()
			shown = true
		else:
			_view.hide()
	shown_changed.emit(height() if shown else 0)


func remove() -> void:
	if _view:
		_view.destroy()
		_view = null
	loaded = false
	shown = false
	shown_changed.emit(0)
	loaded_changed.emit(0)


func _on_loaded() -> void:
	if _view == null:
		return
	loaded = true
	loaded_changed.emit(height())
