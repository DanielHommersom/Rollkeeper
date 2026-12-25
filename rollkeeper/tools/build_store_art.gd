extends "res://tools/build_icon.gd"
## Renders the picture for the product page header and the search results of the App Store: the dice of the
## icon inside Apple's safe area, the other dice around them. No text, so one picture serves every language.
## Run (needs a screen): $GODOT --path . -s tools/build_store_art.gd
## Afterwards every colour value was rounded to an even number, which makes the file a third smaller.

const CANVAS := Vector2i(5244, 2950) # "Universal asset"
const SAFE := Rect2i(1921, 660, 1402, 962)
const TARGET := "res://../docs/screenshots/header.png"

## Kind, label on top, body, ink, edge, metallic, roughness, pixels, centre, turn in degrees, blur.
const DICE := [
	[8, 7, "f6efdf", "1b1d24", "e2d8c2", 0.0, 0.32, 700, Vector2i(620, 60), 35, 7],
	[10, 6, "17346f", "f4efe2", "3f62ab", 0.0, 0.25, 760, Vector2i(4880, 90), -20, 7],
	[6, 1, "7d1119", "fff3e2", "b8383a", 0.0, 0.25, 700, Vector2i(130, 1420), 20, 7],
	[12, 11, "f0bd4e", "20160a", "ffe09a", 0.82, 0.3, 820, Vector2i(5120, 1480), 15, 7],
	[20, 4, "17346f", "f4efe2", "3f62ab", 0.0, 0.25, 860, Vector2i(520, 2760), 40, 9],
	[6, 5, "f6efdf", "1b1d24", "e2d8c2", 0.0, 0.32, 720, Vector2i(4780, 2780), 28, 9],
	[12, 11, "7d1119", "fff3e2", "b8383a", 0.0, 0.22, 860, Vector2i(1270, 780), 12, 0],
	[8, 7, "17346f", "f4efe2", "3f62ab", 0.0, 0.22, 800, Vector2i(3960, 720), -14, 0],
	[10, 8, "22242b", "f0c667", "5a5648", 0.1, 0.25, 800, Vector2i(1180, 1920), -28, 0],
	[DieKind.TENS, 9, "f6efdf", "1b1d24", "e2d8c2", 0.0, 0.32, 820, Vector2i(4130, 1850), 24, 0],
	[4, 2, "7d1119", "fff3e2", "b8383a", 0.0, 0.22, 700, Vector2i(2120, 2360), 18, 0],
	[2, 0, "e8b84a", "3a2708", "ffe6a6", 0.8, 0.32, 560, Vector2i(3180, 2330), -16, 0],
]


func _initialize() -> void:
	OS.low_processor_usage_mode = false
	await process_frame
	var art := await _cloth()
	for d: Array in DICE:
		var tilt := Basis(Vector3.RIGHT, 0.10) * Basis(Vector3.BACK, 0.12)
		var basis := tilt * PolyhedronBuilder.model(d[0]).basis_for(d[1], deg_to_rad(d[9]))
		var die := await _die(d[0], _skin(d[2], d[3], d[4], d[5], d[6]), basis, 0.05)
		if d[10] > 0: # The outermost dice are out of focus.
			die = _soften(die, d[7], d[10])
		_put(art, die, d[7], d[8], true)
	var gold := await _die(20, _skin("f0bd4e", "20160a", "ffe09a", 0.82, 0.3), PolyhedronBuilder.model(20).basis_for(19), 0.05)
	var lean := Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.BACK, 0.42)
	var ivory := await _die(6, _skin("f6efdf", "1b1d24", "e2d8c2", 0.0, 0.32), lean * PolyhedronBuilder.model(6).basis_for(4, 0.35), 0.09)
	_put(art, ivory, 700, Vector2i(3010, 1330), true)
	_put(art, gold, 1040, Vector2i(2430, 1130), true)
	art.convert(Image.FORMAT_RGB8) # Apple refuses transparency.
	print("header: ", error_string(art.save_png(TARGET)))
	quit()


## The felt of the splash, lit where the most important dice lie.
func _cloth() -> Image:
	var viewport := _viewport(16)
	viewport.size = CANVAS
	viewport.disable_3d = true
	var felt := ColorRect.new()
	felt.size = CANVAS
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/splash/felt.gdshader")
	material.set_shader_parameter("grain", load("res://assets/textures/felt.png"))
	material.set_shader_parameter("area", Vector2(CANVAS) / 3.0)
	felt.material = material
	viewport.add_child(felt)
	return await _shoot(viewport, 4)


## Halving and doubling again and again gives a smooth blur without blocks.
func _soften(die: Image, pixels: int, steps: int) -> Image:
	var soft := die.duplicate() as Image
	soft.resize(pixels / 2, pixels / 2, Image.INTERPOLATE_LANCZOS)
	for i in steps:
		soft.resize(pixels / 4, pixels / 4, Image.INTERPOLATE_BILINEAR)
		soft.resize(pixels / 2 + i % 2, pixels / 2 + i % 2, Image.INTERPOLATE_BILINEAR)
	soft.resize(pixels, pixels, Image.INTERPOLATE_CUBIC)
	return soft
