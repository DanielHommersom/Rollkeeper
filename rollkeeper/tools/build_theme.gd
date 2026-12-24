extends SceneTree
## Generates assets/theme/light.tres and dark.tres from one set of design tokens ("ink & brass").
## Run: $GODOT --headless --path . -s tools/build_theme.gd

const LIGHT := {
	"paper": "f5eee1", "surface": "fffaf0", "raised": "eae0cd", "ink": "1b1d24", "muted": "6a6354",
	"line": "d8ccb6", "brass": "a77b22", "on_brass": "fffaf0", "good": "2f7d66", "bad": "a3242e", "scrim": "1b1d2480",
}
const DARK := {
	"paper": "14151a", "surface": "1d1f26", "raised": "292c35", "ink": "f2ebdc", "muted": "a59d8c",
	"line": "343843", "brass": "d8b45a", "on_brass": "1b1d24", "good": "6fbfa5", "bad": "e8808a", "scrim": "000000a6",
}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/theme")
	for entry: Array in [["light", LIGHT], ["dark", DARK]]:
		var error := ResourceSaver.save(_build(entry[1]), "res://assets/theme/%s.tres" % entry[0])
		print(entry[0], ": ", error_string(error))
	quit()


## Uses a font file from assets/fonts when present, otherwise the best system font.
## Godot only finds the first face of Apple's .ttc collections, so weight comes from the choice of
## family plus a little emboldening.
func _font(file: String, names: Array, weight: int, embolden := 0.0) -> Font:
	var path := "res://assets/fonts/" + file
	if ResourceLoader.exists(path):
		var variation := FontVariation.new()
		variation.base_font = load(path)
		variation.variation_opentype = {"wght": weight}
		variation.fallbacks = _world_fonts(weight)
		return variation
	var font := SystemFont.new()
	font.font_names = PackedStringArray(names)
	font.font_weight = weight
	var bolder := FontVariation.new()
	bolder.base_font = font
	bolder.variation_embolden = embolden
	bolder.fallbacks = _world_fonts(weight)
	return bolder


## Writing systems the main fonts lack. They are part of the app because Godot cannot read Apple's current
## Chinese system font. See assets/fonts/LICENSES.txt.
func _world_fonts(weight: int) -> Array[Font]:
	var result: Array[Font] = []
	for id: String in ["DroidSansJapanese", "DroidSansFallback", "Vazirmatn", "NotoSansHebrew", "NotoSansDevanagari", "NotoSansThai"]:
		var variation := FontVariation.new()
		variation.base_font = load("res://assets/fonts/%s.woff2" % id)
		if weight >= 700:
			variation.variation_embolden = 0.45 if id.begins_with("Droid") else 0.0
			variation.variation_opentype = {"wght": 700}
		result.append(variation)
	return result


func _box(color: Color, radius: int, pad_x: float, pad_y: float, border := Color.TRANSPARENT, width := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.corner_detail = 10
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y
	box.border_color = border
	box.set_border_width_all(width)
	return box


func _button(theme: Theme, type: String, normal: StyleBox, pressed: StyleBox, disabled: StyleBox, text: Color, text_pressed: Color, text_disabled: Color) -> void:
	for state in ["normal", "hover"]:
		theme.set_stylebox(state, type, normal)
	for state in ["pressed", "hover_pressed"]:
		theme.set_stylebox(state, type, pressed)
	theme.set_stylebox("disabled", type, disabled)
	theme.set_stylebox("focus", type, StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_focus_color"]:
		theme.set_color(state, type, text)
	theme.set_color("font_pressed_color", type, text_pressed)
	theme.set_color("font_hover_pressed_color", type, text_pressed)
	theme.set_color("font_disabled_color", type, text_disabled)


func _build(tokens: Dictionary) -> Theme:
	var c := {}
	var theme := Theme.new()
	for token: String in tokens:
		c[token] = Color(tokens[token])
		theme.set_color(token, "Palette", c[token])

	var sans := ["Avenir", "Roboto"]
	var sans_bold := ["Avenir Next", "Avenir", "Roboto"]
	var serif := ["Charter", "Palatino", "Times New Roman", "Noto Serif"]
	var regular := _font("Nunito.ttf", sans, 500, 0.25)
	var bold := _font("Nunito.ttf", sans_bold, 700)
	var number := _font("Fraunces.ttf", serif, 700, 0.55)
	theme.default_font = regular
	theme.default_font_size = 16
	theme.set_font("number", "Palette", number)
	theme.set_font("bold", "Palette", bold)

	theme.set_color("font_color", "Label", c.ink)
	for style: Array in [
		["Title", number, 30, "ink"], ["Section", bold, 13, "brass"], ["Strong", bold, 16, "ink"],
		["Muted", regular, 14, "muted"], ["Small", regular, 12, "muted"], ["Result", number, 64, "ink"], ["Number", number, 24, "ink"],
	]:
		theme.set_type_variation(style[0], "Label")
		theme.set_font("font", style[0], style[1])
		theme.set_font_size("font_size", style[0], style[2])
		theme.set_color("font_color", style[0], c[style[3]])

	theme.set_font("font", "Button", bold)
	theme.set_font_size("font_size", "Button", 16)
	theme.set_constant("h_separation", "Button", 8)
	_button(theme, "Button", _box(c.surface, 14, 16, 10, c.line, 1), _box(c.raised, 14, 16, 10, c.line, 1),
		_box(Color(c.surface, 0.5), 14, 16, 10, Color(c.line, 0.5), 1), c.ink, c.ink, Color(c.muted, 0.6))
	theme.set_type_variation("Primary", "Button")
	theme.set_font("font", "Primary", bold)
	theme.set_font_size("font_size", "Primary", 18)
	_button(theme, "Primary", _box(c.brass, 16, 22, 12), _box(c.brass.darkened(0.15), 16, 22, 12),
		_box(Color(c.brass, 0.35), 16, 22, 12), c.on_brass, c.on_brass, Color(c.on_brass, 0.7))
	theme.set_type_variation("Chip", "Button")
	theme.set_font_size("font_size", "Chip", 14)
	theme.set_font("font", "Chip", bold)
	_button(theme, "Chip", _box(c.surface, 18, 14, 7, c.line, 1), _box(c.ink, 18, 14, 7, c.ink, 1),
		_box(Color(c.surface, 0.5), 18, 14, 7, c.line, 1), c.ink, c.paper, Color(c.muted, 0.6))
	theme.set_type_variation("Ghost", "Button")
	theme.set_font_size("font_size", "Ghost", 15)
	theme.set_font("font", "Ghost", bold)
	_button(theme, "Ghost", _box(Color.TRANSPARENT, 12, 10, 8), _box(c.raised, 12, 10, 8), _box(Color.TRANSPARENT, 12, 10, 8),
		c.brass, c.brass, Color(c.muted, 0.6))

	theme.set_stylebox("panel", "PanelContainer", _box(c.surface, 18, 16, 14, c.line, 1))
	theme.set_type_variation("Bar", "PanelContainer")
	theme.set_stylebox("panel", "Bar", _box(c.paper, 0, 0, 0))
	theme.set_type_variation("Sheet", "PanelContainer")
	var sheet := _box(c.paper, 0, 20, 20)
	sheet.corner_radius_top_left = 26
	sheet.corner_radius_top_right = 26
	theme.set_stylebox("panel", "Sheet", sheet)
	theme.set_type_variation("Toast", "PanelContainer")
	theme.set_stylebox("panel", "Toast", _box(c.ink, 16, 16, 10))

	theme.set_font_size("font_size", "LineEdit", 17)
	theme.set_stylebox("normal", "LineEdit", _box(c.surface, 14, 14, 11, c.line, 1))
	theme.set_stylebox("focus", "LineEdit", _box(Color.TRANSPARENT, 14, 14, 11, c.brass, 2))
	theme.set_color("font_color", "LineEdit", c.ink)
	theme.set_color("font_placeholder_color", "LineEdit", c.muted)
	theme.set_color("caret_color", "LineEdit", c.brass)
	theme.set_color("selection_color", "LineEdit", Color(c.brass, 0.35))

	var line := StyleBoxLine.new()
	line.color = c.line
	theme.set_stylebox("separator", "HSeparator", line)
	theme.set_constant("separation", "HSeparator", 1)
	for part in ["scroll", "scroll_focus", "grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(part, "VScrollBar", StyleBoxEmpty.new())
		theme.set_stylebox(part, "HScrollBar", StyleBoxEmpty.new())
	theme.set_constant("separation", "VBoxContainer", 10)
	theme.set_constant("separation", "HBoxContainer", 10)
	return theme
