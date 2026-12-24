class_name ScrollPage
extends Control
## Base for the library, history and settings: title, scrolling content and room for a banner.

var main: Control
var content := UI.column(12)
var header := UI.row()
var _outer := UI.column(0)
var _scroll := ScrollContainer.new()
var _wrap: MarginContainer
var _header_wrap: MarginContainer
var _banner := Control.new()
var _top := 0.0


func title_key() -> String:
	return ""


## Override: fill `content`.
func build() -> void:
	pass


func _ready() -> void:
	_outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_outer)
	_header_wrap = UI.margin(header, 20, 8, 8)
	_outer.add_child(_header_wrap)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_outer.add_child(_scroll)
	_wrap = UI.margin(content, 16, 4, 24)
	_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_wrap)
	_banner.visible = false
	_outer.add_child(_banner)
	resized.connect(_fit)
	visibility_changed.connect(func() -> void:
		if visible:
			refresh())
	Settings.changed.connect(func(key: String) -> void:
		if key in ["language", "appearance", "skin", "surface"]:
			refresh())
	Entitlements.changed.connect(refresh)
	_fit()


func set_top_inset(value: float) -> void:
	_top = value
	_fit()


## Space at the bottom for an ad banner; 0 hides it.
func set_banner_height(height: float) -> void:
	_banner.custom_minimum_size.y = height
	_banner.visible = height > 0.0


func refresh() -> void:
	if not is_visible_in_tree():
		return
	var position_before := _scroll.scroll_vertical
	UI.clear(header)
	UI.clear(content)
	header.add_child(UI.label(tr(title_key()), "Title", true))
	build()
	UI.pass_touches(content)
	_scroll.set_deferred("scroll_vertical", position_before)


func section(key: String) -> void:
	content.add_child(UI.margin(UI.label(tr(key), "Section"), 4, 10, 0))


## On iPad the content stays a readable column.
func _fit() -> void:
	if _wrap == null:
		return
	var side := int(maxf(16.0, (size.x - UI.MAX_WIDTH) / 2.0))
	_wrap.add_theme_constant_override("margin_left", side)
	_wrap.add_theme_constant_override("margin_right", side)
	_header_wrap.add_theme_constant_override("margin_left", side + 4)
	_header_wrap.add_theme_constant_override("margin_right", side)
	_header_wrap.add_theme_constant_override("margin_top", int(_top) + 8)
