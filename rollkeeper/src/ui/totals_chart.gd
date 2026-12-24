class_name TotalsChart
extends Control
## How often each total from 2 to 12 came up in this game.


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.roll_finished.connect(func(_record: RollRecord) -> void: queue_redraw())


func _draw() -> void:
	var font := get_theme_font("bold", "Palette")
	var width := size.x / 11.0
	var highest := 1
	for total in Game.state.totals:
		highest = maxi(highest, Game.state.totals[total])
	var last := Game.last_record.total() if Game.last_record else 0
	for total in range(2, 13):
		var count: int = Game.state.totals.get(total, 0)
		var x := (total - 2) * width
		var floor_y := size.y - 13.0
		var height := maxf(2.0, (floor_y - 12.0) * count / highest)
		var color := get_theme_color("brass" if total == last else "muted", "Palette")
		draw_rect(Rect2(x + 2, floor_y - height, width - 4, height), Color(color, 1.0 if count > 0 else 0.35))
		_text(font, str(total), x + width / 2, size.y - 2, 9, color)
		if count > 0:
			_text(font, str(count), x + width / 2, floor_y - height - 2, 9, get_theme_color("ink", "Palette"))


func _text(font: Font, text: String, x: float, y: float, font_size: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2(x - width / 2, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
