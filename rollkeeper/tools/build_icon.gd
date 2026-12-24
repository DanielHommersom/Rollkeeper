extends SceneTree
## Renders the app icon from real dice, a gold d20 and an ivory d6 on felt, the same two dice for the
## splash, and the launch images: one plain colour, so that launch, boot and splash follow each other unseen.
## Run (needs a screen): $GODOT --path . -s tools/build_icon.gd

const SIZE := 1024
const LIGHT := Color("43b385")
const DARK := Color("0b3326")


## The faces of the app, but on the d20 only the 20 stands out.
class IconAtlas extends FaceAtlas:
	func _draw_face(face: DieModel.Face) -> void:
		if _kind != 20:
			super(face)
			return
		var grid := _die.grid_size()
		var center := Vector2(face.label % grid, face.label / grid) * TILE + Vector2.ONE * TILE * 0.5
		for step in 12:
			var polygon := PackedVector2Array()
			for point in face.tile:
				polygon.append(center + (point - Vector2(0.5, 0.5)) * TILE * (1.0 - step * 0.012))
			draw_colored_polygon(polygon, _skin.edge.lerp(_skin.body, 0.3 + 0.7 * step / 11.0))
		var a := (face.tile[0] - Vector2(0.5, 0.5)) * TILE
		var b := (face.tile[1] - Vector2(0.5, 0.5)) * TILE
		var inradius := absf(a.cross(b)) / a.distance_to(b)
		var main := face.label == 19
		var ink := _skin.ink
		if not main:
			_skin.ink = _skin.body.lerp(ink, 0.42)
		_draw_number(str(face.label + 1), center, inradius * (1.62 if main else 1.2), inradius * 2.1, 0.0)
		_skin.ink = ink


func _initialize() -> void:
	OS.low_processor_usage_mode = false
	await process_frame
	DirAccess.make_dir_recursive_absolute("res://assets/icon")
	var gold := await _die(20, _skin("f0bd4e", "20160a", "ffe09a", 0.82, 0.3), PolyhedronBuilder.model(20).basis_for(19), 0.05)
	var tilt := Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.BACK, 0.42)
	var ivory := await _die(6, _skin("f6efdf", "1b1d24", "e2d8c2", 0.0, 0.32), tilt * PolyhedronBuilder.model(6).basis_for(4, 0.35), 0.09)

	var icon := _felt()
	_put(icon, ivory, 660, Vector2i(712, 700), true)
	_put(icon, gold, 900, Vector2i(430, 440), true)
	icon.convert(Image.FORMAT_RGB8) # The App Store refuses an icon with transparency.
	print("icon: ", error_string(icon.save_png("res://assets/icon/icon_1024.png")))

	DirAccess.make_dir_recursive_absolute("res://assets/splash")
	for picture: Array in [["d20", gold, 900], ["d6", ivory, 660]]:
		var side: int = picture[2] + 124
		var single := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
		_put(single, picture[1], picture[2], Vector2i.ONE * (side / 2), true)
		print(picture[0], ": ", error_string(single.save_png("res://assets/splash/%s.png" % picture[0])))
	for launch: Array in [["launch@2x", 828, 1792], ["launch@3x", 1290, 2796]]:
		var plain := Image.create_empty(launch[1], launch[2], false, Image.FORMAT_RGB8)
		plain.fill(ProjectSettings.get_setting("application/boot_splash/bg_color"))
		print(launch[0], ": ", error_string(plain.save_png("res://assets/splash/%s.png" % launch[0])))
	quit()


func _skin(body: String, ink: String, edge: String, metallic: float, roughness: float) -> DiceSkin:
	var skin := DiceSkin.new()
	skin.body = Color(body)
	skin.ink = Color(ink)
	skin.edge = Color(edge)
	skin.metallic = metallic
	skin.roughness = roughness
	return skin


## One die seen from above, on a transparent background.
func _die(kind: int, skin: DiceSkin, basis: Basis, bevel: float) -> Image:
	var viewport := _viewport(2048)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_8X
	var stage := Node3D.new()
	viewport.add_child(stage)
	var camera := Camera3D.new()
	camera.fov = 22
	camera.position = Vector3(0, 8, 0)
	camera.rotation_degrees = Vector3(-90, 0, 0)
	stage.add_child(camera)

	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = _studio()
	var environment := Environment.new()
	environment.sky = Sky.new()
	environment.sky.sky_material = panorama
	environment.sky.radiance_size = Sky.RADIANCE_SIZE_512
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.TRANSPARENT
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.ambient_light_energy = 1.1
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_white = 5.0
	var world := WorldEnvironment.new()
	world.environment = environment
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 205, 0)
	sun.light_energy = 1.5
	sun.light_color = Color("ffeccb")
	stage.add_child(sun)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-1.1, 3.0, -1.5)
	lamp.light_energy = 3.0
	lamp.omni_range = 8.0
	lamp.light_color = Color("fff2d8")
	stage.add_child(lamp)

	var material := StandardMaterial3D.new()
	material.albedo_texture = await _faces(kind, skin)
	material.metallic = skin.metallic
	material.roughness = skin.roughness
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var die := MeshInstance3D.new()
	die.mesh = PolyhedronBuilder.mesh(PolyhedronBuilder.model(kind), 1.3, bevel)
	die.material_override = material
	die.basis = basis
	stage.add_child(die)
	return await _shoot(viewport, 30)


## The numbers in three times the resolution of the app.
func _faces(kind: int, skin: DiceSkin) -> ImageTexture:
	var atlas := IconAtlas.new()
	atlas._kind = kind
	atlas._skin = skin
	atlas._font = (load("res://assets/theme/dark.tres") as Theme).get_font("number", "Palette")
	atlas._die = PolyhedronBuilder.model(kind)
	atlas.size = Vector2.ONE * FaceAtlas.TILE * atlas._die.grid_size()
	atlas.scale = Vector2.ONE * 3.0
	var viewport := _viewport(int(atlas.size.x) * 3)
	viewport.disable_3d = true
	viewport.msaa_2d = Viewport.MSAA_4X
	viewport.add_child(atlas)
	var image := await _shoot(viewport, 4)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## A dark room with soft light boxes, which gives the metal something to reflect.
func _studio() -> ImageTexture:
	var image := Image.create_empty(512, 256, false, Image.FORMAT_RGBF)
	var boxes := [[Rect2(0.62, 0.30, 0.10, 0.12), 3.4], [Rect2(0.12, 0.34, 0.07, 0.10), 1.3], [Rect2(0.88, 0.42, 0.05, 0.08), 0.9]]
	for y in 256:
		for x in 512:
			var at := Vector2(x / 511.0, y / 255.0)
			var color := Color(0.50, 0.42, 0.32).lerp(Color(0.05, 0.045, 0.04), smoothstep(0.1, 0.85, at.y))
			for box: Array in boxes:
				var place: Rect2 = box[0]
				color += Color(1.0, 0.93, 0.8) * box[1] * (1.0 - smoothstep(0.5, 1.25, ((at - place.position) / place.size).length()))
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


func _felt() -> Image:
	var felt := Image.load_from_file("res://assets/textures/felt.png")
	felt.convert(Image.FORMAT_RGBA8)
	felt.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	var mean := 0.0
	for i in 400:
		mean += felt.get_pixel(i * 37 % SIZE, i * 91 % SIZE).get_luminance() / 400.0
	for y in SIZE:
		for x in SIZE:
			var color := LIGHT.lerp(DARK, smoothstep(0.0, 1.0, Vector2(x - 512, y - 430).length() / 760.0))
			var grain := lerpf(1.0, felt.get_pixel(x, y).get_luminance() / mean, 0.45)
			felt.set_pixel(x, y, Color(color.r * grain, color.g * grain, color.b * grain))
	return felt


## Puts a die on the picture; its shadow is its own outline, blurred.
func _put(picture: Image, die: Image, pixels: int, center: Vector2i, with_shadow: bool) -> void:
	var area := Rect2i(0, 0, pixels, pixels)
	var corner := center - Vector2i.ONE * (pixels / 2)
	var small := die.duplicate() as Image
	small.resize(pixels, pixels, Image.INTERPOLATE_LANCZOS)
	if with_shadow:
		for layer: Array in [[20, 46, 0.62], [44, 18, 0.5]]:
			var shadow := small.duplicate() as Image
			shadow.resize(layer[0], layer[0], Image.INTERPOLATE_LANCZOS)
			shadow.resize(pixels, pixels, Image.INTERPOLATE_CUBIC)
			for y in pixels:
				for x in pixels:
					shadow.set_pixel(x, y, Color(0, 0, 0, clampf(shadow.get_pixel(x, y).a, 0.0, 1.0) * layer[2]))
			picture.blend_rect(shadow, area, corner + Vector2i(0, layer[1]))
	picture.blend_rect(small, area, corner)


func _viewport(pixels: int) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i.ONE * pixels
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	return viewport


func _shoot(viewport: SubViewport, frames: int) -> Image:
	for i in frames:
		await process_frame
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	viewport.queue_free()
	return image
