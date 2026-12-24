class_name Glyph
extends Control
## Line icons drawn in code in the theme colours, plus dice drawn from their real 3D shape.

@export var icon := "table"
var color_name := "ink"
var die := 0 ## Set to a number of sides to draw that die.
var stroke := 2.0
var tint := Color.TRANSPARENT ## Overrides the theme colour, e.g. for a player.


static func make(p_icon: String, p_size := 24.0, p_color := "ink") -> Glyph:
	var glyph := Glyph.new()
	glyph.icon = p_icon
	glyph.color_name = p_color
	glyph.custom_minimum_size = Vector2.ONE * p_size
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return glyph


static func make_die(sides: int, p_size := 28.0, p_color := "ink") -> Glyph:
	var glyph := make("", p_size, p_color)
	glyph.die = sides
	return glyph


func set_color(p_color: String) -> void:
	color_name = p_color
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _draw() -> void:
	var color := tint if tint.a > 0.0 else get_theme_color(color_name, "Palette")
	var unit := minf(size.x, size.y) / 24.0
	draw_set_transform((size - Vector2.ONE * 24.0 * unit) / 2.0, 0.0, Vector2.ONE * unit)
	if die > 0:
		_draw_die(color)
	else:
		_draw_icon(color)


func _line(points: Array, color: Color, closed := false) -> void:
	var line := PackedVector2Array()
	for i in range(0, points.size(), 2):
		line.append(Vector2(points[i], points[i + 1]))
	if closed:
		line.append(line[0])
	_stroke(line, color, stroke)


## Separate lines with round ends: a polyline grows spikes at sharp corners.
func _stroke(line: PackedVector2Array, color: Color, width: float) -> void:
	for i in line.size() - 1:
		draw_line(line[i], line[i + 1], color, width, true)
	for point in line:
		draw_circle(point, width / 2.0, color, true, -1.0, true)


func _draw_icon(color: Color) -> void:
	match icon:
		"table":
			_line([12, 2.5, 20.5, 7.2, 20.5, 16.8, 12, 21.5, 3.5, 16.8, 3.5, 7.2], color, true)
			_line([3.5, 7.2, 12, 12, 20.5, 7.2], color)
			_line([12, 12, 12, 21.5], color)
		"library":
			for corner: Vector2 in [Vector2(3.5, 3.5), Vector2(13.5, 3.5), Vector2(3.5, 13.5)]:
				_line([corner.x, corner.y, corner.x + 7, corner.y, corner.x + 7, corner.y + 7, corner.x, corner.y + 7], color, true)
			draw_arc(Vector2(17, 17), 3.6, 0, TAU, 32, color, stroke, true)
		"history":
			draw_arc(Vector2(12, 12), 9, 0, TAU, 48, color, stroke, true)
			_line([12, 6.5, 12, 12, 15.8, 14.2], color)
		"settings":
			for row: Array in [[6.0, 15.5], [12.0, 8.5], [18.0, 13.0]]:
				_line([3.5, row[0], row[1] - 2.6, row[0]], color)
				_line([row[1] + 2.6, row[0], 20.5, row[0]], color)
				draw_arc(Vector2(row[1], row[0]), 2.6, 0, TAU, 24, color, stroke, true)
		"players":
			draw_arc(Vector2(9, 8), 3.6, 0, TAU, 32, color, stroke, true)
			draw_arc(Vector2(9, 20), 6.5, PI, TAU, 32, color, stroke, true)
			draw_arc(Vector2(16.5, 9), 2.8, -PI * 0.6, PI * 0.6, 24, color, stroke, true)
			draw_arc(Vector2(15.5, 20), 6.0, -PI * 0.42, 0, 24, color, stroke, true)
		"lock":
			_line([5.5, 10.5, 18.5, 10.5, 18.5, 20.5, 5.5, 20.5], color, true)
			draw_arc(Vector2(12, 9.5), 4.2, PI, TAU, 24, color, stroke, true)
			draw_circle(Vector2(12, 15.4), 1.6, color, true, -1.0, true)
		"check":
			_line([4.5, 12.5, 10, 18, 19.5, 6.5], color)
		"close":
			_line([6, 6, 18, 18], color)
			_line([18, 6, 6, 18], color)
		"plus":
			_line([5, 12, 19, 12], color)
			_line([12, 5, 12, 19], color)
		"minus":
			_line([6, 12, 18, 12], color)
		"dot":
			draw_circle(Vector2(12, 12), 11, color, true, -1.0, true)
		"star":
			var points := []
			for i in 10:
				var at := Vector2(12, 12.6) + Vector2.from_angle(i * TAU / 10 - PI / 2) * (10.0 if i % 2 == 0 else 4.4)
				points.append_array([at.x, at.y])
			_line(points, color, true)


## Projects the hull the dice are made of, so the icon is the die itself.
func _draw_die(color: Color) -> void:
	if die == DieKind.COIN:
		draw_circle(Vector2(12, 12), 9.5, Color(color, 0.14), true, -1.0, true)
		draw_arc(Vector2(12, 12), 9.5, 0, TAU, 48, color, stroke, true)
		draw_arc(Vector2(12, 12), 6.2, 0, TAU, 48, Color(color, 0.6), stroke * 0.6, true)
		return
	var model := PolyhedronBuilder.model(die)
	var front := model.faces[0].normal
	var up := model.faces[0].up
	if die == 6:
		front = Vector3(1, 0.85, 1).normalized()
		up = Vector3.UP
	elif die in [10, 100]:
		front = Vector3(cos(PI / 5), 0.35, sin(PI / 5)).normalized()
		up = Vector3.UP
	elif die == 8:
		front = Vector3(0.42, 0.3, 1).normalized()
		up = Vector3.UP
	elif die == 4:
		front = (front + up * 0.22).normalized()
	up = (up - front * up.dot(front)).normalized()
	var right := up.cross(front)
	for face in model.faces:
		var facing := face.normal.dot(front)
		if facing < 0.02:
			continue
		var polygon := PackedVector2Array()
		for id in face.vertex_ids:
			polygon.append(Vector2(12, 12.4 if die != 4 else 13.6) + Vector2(model.vertices[id].dot(right), -model.vertices[id].dot(up)) * 10.6)
		draw_colored_polygon(polygon, Color(color, 0.05 + 0.2 * facing))
		polygon.append(polygon[0])
		_stroke(polygon, color, stroke * 0.7)
