extends SceneTree
## Generates the seamless table textures (PNG). The sounds come from build_sounds.gd.
## Run: $GODOT --headless --path . -s tools/build_assets.gd   (takes about a minute)

const SIZE := 512
var _rng := RandomNumberGenerator.new() # Decoration only, never used for rolls.


func _init() -> void:
	_rng.seed = 42
	for id: String in ["felt", "walnut", "slate", "linen"]:
		_texture(id)
	quit()


func _noise(frequency: float, seed_value: int, octaves := 4) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.seed = seed_value
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	return noise


## Seamless noise: the two texture axes run around two circles in 3D/4D-like space.
func _tiled(noise: FastNoiseLite, x: int, y: int, stretch := Vector2.ONE) -> float:
	var u := float(x) / SIZE
	var v := float(y) / SIZE
	var at := func(px: float, py: float) -> float: return noise.get_noise_2d(px * SIZE * stretch.x, py * SIZE * stretch.y)
	var wx := smoothstep(0.0, 1.0, u)
	var wy := smoothstep(0.0, 1.0, v)
	return lerpf(lerpf(at.call(u, v), at.call(u - 1.0, v), wx), lerpf(at.call(u, v - 1.0), at.call(u - 1.0, v - 1.0), wx), wy) * 1.4


func _texture(id: String) -> void:
	var base: Color = Surface.BASE[id]
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var soft := _noise(0.012, 3)
	var fine := _noise(0.09, 11, 3)
	for y in SIZE:
		for x in SIZE:
			var light := 0.0
			match id:
				"felt":
					light = _tiled(soft, x, y) * 0.06 + _tiled(fine, x, y) * 0.07 + _rng.randf_range(-0.05, 0.05)
				"linen":
					var warp := sin(x * TAU / 4.0) * (0.6 + 0.4 * _tiled(fine, x, y, Vector2(1, 0.1)))
					var weft := sin(y * TAU / 4.0) * (0.6 + 0.4 * _tiled(fine, x, y, Vector2(0.1, 1)))
					light = (warp + weft) * 0.016 + _tiled(soft, x, y) * 0.02 + _rng.randf_range(-0.012, 0.012)
				"slate":
					var cleft := _tiled(soft, x, y, Vector2(1.0, 1.6))
					light = cleft * 0.05 + absf(_tiled(fine, x, y)) * 0.05 + _rng.randf_range(-0.012, 0.012)
				"walnut":
					var bend := _tiled(soft, x, y, Vector2(0.35, 0.8))
					var rings := sin((y / float(SIZE) * 14.0 + bend * 2.6) * TAU)
					var pores := _tiled(fine, x, y, Vector2(0.06, 1.6))
					light = rings * 0.045 + bend * 0.07 + minf(pores, 0.0) * 0.13 + _rng.randf_range(-0.012, 0.012)
			image.set_pixel(x, y, base.lightened(light) if light > 0.0 else base.darkened(-light))
	print(id, ": ", error_string(image.save_png("res://assets/textures/%s.png" % id)))
