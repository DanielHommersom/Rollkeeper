class_name FaceAtlas
extends Control
## Paints the numbers and pips of a die into one texture, on demand, for each kind and skin.
## The texture is returned at once in the body colour and filled in one frame later.

const TILE := 256
const PIPS: Dictionary[int, Array] = {
	1: [Vector2.ZERO], 2: [Vector2(-1, -1), Vector2(1, 1)], 3: [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)],
	4: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)],
	5: [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO, Vector2(-1, 1), Vector2(1, 1)],
	6: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)],
}

static var _cache: Dictionary[String, ImageTexture] = {}

var _kind := 6
var _skin: DiceSkin
var _pips := true
var _font: Font
var _die: DieModel


static func texture(kind: int, skin: DiceSkin, pips: bool, font: Font) -> ImageTexture:
	var key := "%d|%s|%s" % [kind, skin.id, pips and kind == 6]
	if not _cache.has(key):
		var image := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
		image.fill(skin.body)
		_cache[key] = ImageTexture.create_from_image(image)
		if DisplayServer.get_name() != "headless":
			_render(kind, skin, pips, font, _cache[key])
	return _cache[key]


static func _render(kind: int, skin: DiceSkin, pips: bool, font: Font, target: ImageTexture) -> void:
	var painter := FaceAtlas.new()
	painter._kind = kind
	painter._skin = skin
	painter._pips = pips
	painter._font = font
	painter._die = PolyhedronBuilder.model(kind)
	var viewport := SubViewport.new()
	viewport.size = Vector2i.ONE * TILE * painter._die.grid_size()
	viewport.disable_3d = true
	viewport.msaa_2d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	painter.size = viewport.size
	viewport.add_child(painter)
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child.call_deferred(viewport)
	await viewport.ready
	# Once only: in low processor mode a second frame may never come when nothing changes.
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	viewport.queue_free()
	if image == null or image.is_empty():
		return
	image.convert(Image.FORMAT_RGBA8)
	image.generate_mipmaps()
	target.set_image(image)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), _skin.body.lerp(_skin.edge, 0.55))
	for face in _die.faces:
		if face.label >= 0:
			_draw_face(face)


func _draw_face(face: DieModel.Face) -> void:
	var grid := _die.grid_size()
	var origin := Vector2(face.label % grid, face.label / grid) * TILE
	var center := origin + Vector2.ONE * TILE * 0.5
	# Soft edge: the edge colour fades into the body.
	for step in 9:
		var polygon := PackedVector2Array()
		for point in face.tile:
			polygon.append(center + (point - Vector2(0.5, 0.5)) * TILE * (1.0 - step * 0.018))
		draw_colored_polygon(polygon, _skin.edge.lerp(_skin.body, 0.45 + 0.55 * step / 8.0))
	var inradius := 1e9
	for i in face.tile.size():
		var a := (face.tile[i] - Vector2(0.5, 0.5)) * TILE
		var b := (face.tile[(i + 1) % face.tile.size()] - Vector2(0.5, 0.5)) * TILE
		inradius = minf(inradius, absf(a.cross(b)) / a.distance_to(b))

	if _die.is_tetra():
		for i in face.vertex_ids.size():
			var offset := (face.tile[i] - Vector2(0.5, 0.5)) * TILE
			_draw_number(str(face.vertex_ids[i] + 1), center + offset * 0.5, inradius * 1.0, inradius, offset.angle() + PI / 2.0)
	elif _kind == 6 and _pips:
		var half := inradius * 0.5
		var radius := inradius * (0.26 if face.label == 0 else 0.17)
		for spot: Vector2 in PIPS[face.label + 1]:
			draw_circle(center + spot * half, radius * 1.1, Color(_skin.ink, 0.3), true, -1.0, true)
			draw_circle(center + spot * half, radius, _skin.ink, true, -1.0, true)
	elif _kind == DieKind.COIN:
		_draw_coin(face.label, center, inradius)
	else:
		var text := DieKind.face_label(_kind, face.label)
		var height := inradius * (1.5 if text.length() < 2 or _kind == 12 else 1.3)
		_draw_number(text, center, height, inradius * 1.75, 0.0, text in ["6", "9"] and _kind >= 8)


func _draw_number(text: String, at: Vector2, height: float, max_width: float, angle: float, underline := false) -> void:
	var font_size := int(height)
	while font_size > 8 and _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
		font_size -= 2
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_set_transform(at, angle)
	draw_string(_font, Vector2(-width * 0.5, font_size * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, _skin.ink)
	if underline:
		draw_rect(Rect2(-width * 0.4, font_size * 0.43, width * 0.8, maxf(font_size * 0.075, 3.0)), _skin.ink)
	draw_set_transform(Vector2.ZERO)


## Heads is a star, tails the denomination.
func _draw_coin(side: int, center: Vector2, radius: float) -> void:
	draw_arc(center, radius * 0.86, 0, TAU, 96, _skin.ink, 3.0, true)
	draw_arc(center, radius * 0.79, 0, TAU, 96, Color(_skin.ink, 0.5), 1.5, true)
	if side == 1:
		_draw_number("1", center, radius * 1.2, radius, 0.0)
		return
	var star := PackedVector2Array()
	for i in 10:
		star.append(center + Vector2.from_angle(i * TAU / 10.0 - PI / 2.0) * radius * (0.58 if i % 2 == 0 else 0.24))
	draw_colored_polygon(star, _skin.ink)
