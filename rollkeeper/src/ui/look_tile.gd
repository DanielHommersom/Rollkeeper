class_name LookTile
extends Button
## Preview of a skin (a small die face) or a table surface.

var skin: DiceSkin
var surface := ""
## Drawing only passes on an id: without this reference the texture is freed before it reaches the screen.
var _texture: Texture2D
var active := false
var locked := false
var compact := false ## In a narrow row.


## A tile for a skin or a table, with its lock and its remaining time. `done` runs after a choice.
static func choice(main: Control, kind: String, id: String, done := Callable()) -> LookTile:
	var item := kind + ":" + id
	var usable := Entitlements.can_use_skin(DiceSkin.find(id)) if kind == "skin" else Entitlements.can_use_surface(id)
	var active: String = Entitlements.active_skin().id if kind == "skin" else Entitlements.active_surface()
	var left := Entitlements.seconds_left(item)
	var note := main.tr("PREMIUM_LEFT").format({"hours": ceili(left / 3600.0)}) if left > 0 and not Entitlements.pro else ""
	return make(main.tr("%s_%s" % [kind.to_upper(), id.to_upper()]), active == id, not usable, note,
		func(tile: LookTile) -> void:
			if kind == "skin":
				tile.skin = DiceSkin.find(id)
			else:
				tile.surface = Surface.resolve(id, Settings.is_dark()),
		func() -> void:
			if usable:
				Settings.put(kind, id)
				if done.is_valid():
					done.call()
			else:
				PremiumSheet.show_in(main, kind, id))


static func make(title: String, p_active: bool, p_locked: bool, note: String, setup: Callable, action: Callable) -> LookTile:
	var tile := LookTile.new()
	tile.active = p_active
	tile.locked = p_locked
	tile.custom_minimum_size = Vector2(0, 112)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.accessibility_name = title
	for state in ["normal", "hover", "pressed", "focus"]:
		tile.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	setup.call(tile)
	if tile.surface:
		tile._texture = Surface.texture(tile.surface)
	var text := FitLabel.make(note if note else title, "Small")
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	text.offset_top = -24
	tile.add_child(text)
	if p_locked:
		var lock := Glyph.make("lock", 15, "brass")
		lock.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		lock.offset_left = -21
		lock.offset_right = -6
		lock.offset_top = 5
		lock.offset_bottom = 20
		tile.add_child(lock)
	tile.pressed.connect(func() -> void:
		Feedback.tick()
		action.call())
	return tile


func _draw() -> void:
	var frame := StyleBoxFlat.new()
	frame.bg_color = get_theme_color("surface", "Palette")
	frame.set_corner_radius_all(16)
	frame.corner_detail = 10
	frame.set_border_width_all(2 if active else 1)
	frame.border_color = get_theme_color("brass" if active else "line", "Palette")
	var area := Rect2(0, 0, size.x, size.y - 26)
	draw_style_box(frame, area)
	var side := minf(area.size.x, area.size.y) - (40.0 if locked else 28.0) * (0.6 if compact else 1.0)
	var face := Rect2(area.get_center() - Vector2.ONE * side / 2.0, Vector2.ONE * side)
	if _texture:
		draw_texture_rect_region(_texture, area.grow(-7), Rect2(Vector2.ZERO, area.grow(-7).size * 2.0))
		return
	var body := StyleBoxFlat.new()
	body.bg_color = skin.body
	body.set_corner_radius_all(11)
	body.corner_detail = 10
	body.set_border_width_all(3)
	body.border_color = skin.edge
	body.border_blend = true
	draw_style_box(body, face)
	for spot: Vector2 in FaceAtlas.PIPS[5]:
		draw_circle(face.get_center() + spot * side * 0.25, side * 0.085, skin.ink, true, -1.0, true)
