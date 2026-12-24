extends Control
## Root of the app: four screens, the tab bar, the theme and messages.

const TABS := ["table", "library", "history", "settings"]

var current := ""
## The tab that is really on screen; empty while switching. Decides about the banner.
var _left_table := false ## Not yet on a page with ads since leaving the table.
var _settled_tab := ""
var _screens: Dictionary[String, Control] = {}
var _tabs: Dictionary[String, Button] = {}
var _background := ColorRect.new()
var _pages := Control.new()
var _bar := PanelContainer.new()
var _bar_row := UI.row(0)
var _bar_margin: MarginContainer
var _layout := UI.column(0)
var _overlay := Control.new()
var _toast: Control
var _splash: Splash


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.set_anchors_preset(Control.PRESET_FULL_RECT)
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background)
	_layout.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layout)
	_pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout.add_child(_pages)
	_bar.theme_type_variation = "Bar"
	_bar_margin = UI.margin(_bar_row, 8, 4, 4)
	_bar.add_child(_bar_margin)
	_layout.add_child(_bar)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)

	_screens = {"table": TableScreen.new(), "library": LibraryScreen.new(), "history": HistoryScreen.new(), "settings": SettingsScreen.new()}
	for id in _screens:
		_screens[id].set("main", self)
		_screens[id].set_anchors_preset(Control.PRESET_FULL_RECT)
		_screens[id].visible = false
	Settings.changed.connect(_on_setting)
	get_window().size_changed.connect(_update_insets)
	_apply_theme()
	for id in _screens:
		_pages.add_child(_screens[id])
	_build_bar()
	_update_insets()
	show_tab("table")
	Purchases.message.connect(func(key: String) -> void: toast(tr(key)))
	Game.game_ended.connect(_on_game_ended)
	Ads.banner_changed.connect(_on_banner_changed)
	Ads.table_banner_changed.connect(_on_table_banner_changed)
	_table_screen().calm_changed.connect(_update_banner)
	_bar.resized.connect(_update_banner)
	_overlay.child_entered_tree.connect(func(_node: Node) -> void: _update_banner.call_deferred())
	_overlay.child_exiting_tree.connect(func(_node: Node) -> void: _update_banner.call_deferred())
	if get_tree().current_scene == self: # Not in the tests.
		play_splash()


func play_splash() -> void:
	_splash = Splash.new()
	_splash.finished.connect(func() -> void:
		_splash = null
		_update_banner())
	add_child(_splash)


## Something lies over the page: no throwing by shaking, no banner and no question.
func is_covered() -> bool:
	return _splash != null or _overlay.get_children().any(func(node: Node) -> bool: return node is Sheet and not node.is_queued_for_deletion())


func show_tab(id: String) -> void:
	if current == id:
		return
	_left_table = id != "table" and (_left_table or current == "table")
	current = id
	_settled_tab = ""
	Ads.page_changed(false)
	_color_tabs()
	# The native banner only disappears once this frame is done. Wait for that, so that it never
	# lies on the wrong page, not even while the first 3D frame is being prepared.
	if Ads.table_banner_visible() or (Ads.banner_visible() and not MonetizationConfig.BANNER_TABS.has(id)):
		_update_banner()
		for i in 2:
			await get_tree().process_frame
		if current != id:
			return
	for key in _screens:
		_screens[key].visible = key == id
	# The 3D table only costs power while it is visible.
	_background.visible = id != "table"
	get_viewport().disable_3d = id != "table"
	# The other way round: first draw the new page, then place the banner.
	for i in 3:
		await get_tree().process_frame
	if current == id:
		_settled_tab = id
		_update_banner()
		if _left_table and MonetizationConfig.BANNER_TABS.has(id):
			_left_table = false
			Ads.show_after_table()


## Ending a game leads to the library: a natural break, and an ad never covers the table.
func _on_game_ended() -> void:
	await show_tab("library") # Returns once the library is really on screen.
	if _settled_tab == "library":
		Ads.show_interstitial()


## A native banner lies on top of everything, so it makes way for sheets and the splash.
func _update_banner() -> void:
	var covered := is_covered()
	var bottom := _bar.get_global_rect().position.y * get_window().size.y / get_viewport_rect().size.y
	var library := AdPolicy.banner_allowed(_settled_tab, Entitlements.shows_ads(), covered)
	Ads.place_banner(library, bottom)
	var table := AdPolicy.table_banner_allowed(_settled_tab, Entitlements.shows_ads(), covered, _table_screen().calm, Ads.rolls)
	var top := SafeArea.insets(get_window()).position.y * get_window().size.y / get_viewport_rect().size.y
	Ads.place_table_banner(table and _table_screen().has_banner_space(), top)
	# The same moments suit the questions about consent.
	Ads.page_changed(library or table)


func _on_table_banner_changed(height_pixels: int) -> void:
	await _table_screen().set_banner_height(height_pixels * get_viewport_rect().size.y / maxf(1.0, get_window().size.y))
	_update_banner()


func _table_screen() -> TableScreen:
	return _screens["table"]


func _on_banner_changed(height_pixels: int) -> void:
	var height := height_pixels * get_viewport_rect().size.y / maxf(1.0, get_window().size.y)
	for id in MonetizationConfig.BANNER_TABS:
		(_screens[id] as ScrollPage).set_banner_height(height)


## Parent for sheets: above everything, including the tab bar.
func overlay() -> Control:
	return _overlay


func toast(text: String) -> void:
	if is_instance_valid(_toast):
		_toast.queue_free()
	var panel := PanelContainer.new()
	panel.theme_type_variation = "Toast"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := UI.label(text, "Strong", true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", get_theme_color("paper", "Palette"))
	label.custom_minimum_size.x = minf(size.x - 80.0, 320.0)
	panel.add_child(label)
	_overlay.add_child(panel)
	panel.size = panel.get_combined_minimum_size()
	panel.position = Vector2((size.x - panel.size.x) / 2.0, SafeArea.insets(get_window()).position.y + 12.0 + (_table_screen().banner_space() if current == "table" else 0.0))
	panel.modulate.a = 0.0
	_toast = panel
	var tween := panel.create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.15)
	tween.tween_interval(2.4)
	tween.tween_property(panel, "modulate:a", 0.0, 0.3)
	tween.tween_callback(panel.queue_free)


func tab_bar_height() -> float:
	return _bar.size.y


func _on_setting(key: String) -> void:
	if key == "appearance":
		_apply_theme()
	elif key == "language":
		_build_bar()


func _apply_theme() -> void:
	theme = load("res://assets/theme/%s.tres" % ("dark" if Settings.is_dark() else "light"))
	_background.color = get_theme_color("paper", "Palette")
	RenderingServer.set_default_clear_color(_background.color)
	_color_tabs()


func _update_insets() -> void:
	var insets := SafeArea.insets(get_window())
	_bar_margin.add_theme_constant_override("margin_bottom", int(maxf(4.0, insets.end.y - 10.0)))
	for id in _screens:
		_screens[id].call("set_top_inset", insets.position.y)


func _build_bar() -> void:
	UI.clear(_bar_row)
	_tabs.clear()
	for id: String in TABS:
		var title := tr("TAB_" + id.to_upper())
		var button := UI.button("", func() -> void:
			Feedback.tick()
			show_tab(id), "Ghost")
		button.custom_minimum_size = Vector2(0, 54)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.accessibility_name = title
		var content := UI.column(3)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(Glyph.make(id, 24))
		var text := UI.label(title, "Small")
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(text)
		UI.fill(button, content)
		_bar_row.add_child(button)
		_tabs[id] = button
	_color_tabs()


func _color_tabs() -> void:
	for id in _tabs:
		var color := "brass" if id == current else "muted"
		var content := _tabs[id].get_child(0).get_child(0)
		(content.get_child(0) as Glyph).set_color(color)
		(content.get_child(1) as Label).add_theme_color_override("font_color", get_theme_color(color, "Palette"))
