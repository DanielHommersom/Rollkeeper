extends SceneTree
## Generates every sound of the app by modal synthesis: a short contact excites the resonances of the die and
## of whatever it hits. Run: $GODOT --headless --path . -s tools/build_sounds.gd

const RATE := 44100
const VARIANTS := 4
const FOLDER := "res://assets/sounds/"
## Per material: resonances [Hz, level, decay in ms], contact time in ms (longer = duller) and
## cloth or grain noise [level, low Hz, high Hz, decay in ms]. Phones reproduce little below 400 Hz,
## so the body of every sound lies above that.
const MATERIALS := {
	"felt": [[[330, 0.7, 15], [540, 1.0, 13], [880, 0.6, 9], [1450, 0.3, 6], [4200, 0.12, 2]], 0.5, [0.35, 300, 2200, 8]],
	"linen": [[[390, 0.6, 17], [690, 1.0, 14], [1180, 0.65, 10], [2100, 0.35, 6], [4300, 0.2, 2]], 0.36, [0.3, 500, 3800, 7]],
	"walnut": [[[310, 0.4, 28], [570, 0.85, 24], [980, 1.0, 18], [1720, 0.7, 11], [2850, 0.4, 6], [4600, 0.3, 3], [7100, 0.15, 2]], 0.16, [0.14, 800, 6000, 4]],
	"slate": [[[760, 0.35, 20], [1580, 0.8, 15], [2740, 1.0, 11], [4150, 0.7, 7], [6300, 0.45, 4], [8900, 0.2, 2.5]], 0.09, [0.12, 2000, 9000, 3]],
	"rim": [[[430, 0.7, 26], [760, 1.0, 20], [1340, 0.6, 13], [2300, 0.35, 7], [5000, 0.2, 2.5]], 0.2, [0.12, 700, 5000, 4]],
	"dice": [[[1180, 0.25, 7], [2350, 0.65, 6], [3480, 1.0, 5], [5120, 0.75, 3.6], [7350, 0.45, 2.6], [9800, 0.2, 1.8]], 0.1, [0.1, 2500, 10000, 2]],
	"coin": [[[1420, 0.3, 10], [3120, 0.55, 85], [5240, 0.8, 62], [7630, 0.6, 38], [9950, 0.3, 24]], 0.08, [0.08, 3000, 10000, 2]],
}
var _rng := RandomNumberGenerator.new() # Decoration only, never used for rolls.


func _init() -> void:
	_rng.seed = 7
	for id: String in MATERIALS:
		var material: Array = MATERIALS[id]
		for variant in VARIANTS:
			for hard: bool in [false, true]:
				var samples := _hit(material[0], material[1] * (1.0 if hard else 2.4), material[2], 0.45 if id == "coin" else 0.2)
				# A tumbling die often touches with an edge just before its face.
				if variant % 2 == 1 and id != "coin":
					var first := _hit(material[0], material[1] * 1.3, material[2], 0.2)
					samples = _mix(_scaled(first, 0.45), samples, _rng.randf_range(0.007, 0.016))
				_save("%s_%s_%d" % [id, "hard" if hard else "soft", variant + 1], _in_tray(samples))
	# Buttons: a fingertip on wood, clearly different from the dice.
	_save("tap", _hit([[620, 0.35, 8], [1250, 1.0, 6], [2600, 0.35, 3]], 0.3, [0.05, 800, 4000, 2], 0.06))
	# Holding a die: it is set down and stays put.
	var down := _hit([[760, 0.8, 14], [1340, 1.0, 10], [2850, 0.4, 5]], 0.22, [0.1, 700, 5000, 3], 0.16)
	_save("hold", _in_tray(_mix(_scaled(down, 0.6), down, 0.055)))
	# Results: small brass bells for luck, two muted wooden notes going down for bad luck.
	_save("good", _melody([[880.0, 0.0]], 1.4, true))
	_save("great", _melody([[587.33, 0.0], [880.0, 0.085], [1174.66, 0.17], [1479.98, 0.275]], 1.7, true))
	_save("bad", _melody([[440.0, 0.0], [349.23, 0.15]], 0.7, false))
	quit()


## One contact. Every call differs a little, like no two bounces are the same.
func _hit(modes: Array, contact_ms: float, noise: Array, seconds: float) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(int(seconds * RATE))
	for mode: Array in modes:
		var frequency: float = mode[0] * _rng.randf_range(0.95, 1.05)
		var softness: float = frequency * contact_ms / 1000.0
		var level: float = mode[1] * _rng.randf_range(0.65, 1.2) / (1.0 + softness * softness * 4.0)
		var decay: float = mode[2] / 1000.0 * _rng.randf_range(0.85, 1.15)
		var step := TAU * frequency / RATE
		for i in mini(result.size(), int(decay * 9.0 * RATE)):
			result[i] += sin(step * i) * level * exp(-i / (decay * RATE))
	var low := 0.0
	var high := 0.0
	var a_high := 1.0 - exp(-TAU * noise[2] / RATE)
	var a_low := 1.0 - exp(-TAU * noise[1] / RATE)
	var rise := maxf(1.0, contact_ms / 1000.0 * RATE)
	for i in mini(result.size(), int(noise[3] / 1000.0 * 9.0 * RATE)):
		high += (_rng.randf_range(-1.0, 1.0) - high) * a_high
		low += (high - low) * a_low
		result[i] += (high - low) * noise[0] * 2.0 * minf(1.0, i / rise) * exp(-i / (noise[3] / 1000.0 * RATE))
	return result


## Short reflections from the edges of a dice tray, so the sound is not bone dry.
func _in_tray(dry: PackedFloat32Array) -> PackedFloat32Array:
	var result := dry.duplicate()
	for echo: Array in [[0.0043, 0.2, 5000.0], [0.0091, 0.13, 3500.0], [0.0157, 0.08, 2500.0], [0.0239, 0.045, 1800.0]]:
		var offset := int(echo[0] * RATE)
		var alpha := 1.0 - exp(-TAU * echo[2] / RATE)
		var dull := 0.0
		for i in range(offset, result.size()):
			dull += (dry[i - offset] - dull) * alpha
			result[i] += dull * echo[1]
	return result


func _melody(notes: Array, seconds: float, brass: bool) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(int(seconds * RATE))
	# [ratio, level, decay]: a small bell, or the tuned bar of a marimba.
	var partials := [[1.0, 1.0, 0.34], [1.003, 0.4, 0.4], [2.0, 0.4, 0.2], [3.01, 0.2, 0.1], [4.17, 0.12, 0.06], [6.8, 0.06, 0.025]] if brass \
		else [[1.0, 1.0, 0.12], [2.0, 0.22, 0.07], [3.93, 0.3, 0.035], [9.2, 0.1, 0.01]]
	for note: Array in notes:
		var start := int(note[1] * RATE)
		for partial: Array in partials:
			var step: float = TAU * note[0] * partial[0] / RATE
			for i in range(start, result.size()):
				var t := float(i - start)
				result[i] += sin(step * t) * partial[1] * minf(1.0, t / (0.002 * RATE)) * exp(-t / (partial[2] * RATE))
	return result


func _scaled(samples: PackedFloat32Array, factor: float) -> PackedFloat32Array:
	var result := samples.duplicate()
	for i in result.size():
		result[i] *= factor
	return result


func _mix(first: PackedFloat32Array, second: PackedFloat32Array, delay: float) -> PackedFloat32Array:
	var result := first.duplicate()
	var offset := int(delay * RATE)
	result.resize(maxi(first.size(), offset + second.size()))
	for i in second.size():
		result[i + offset] += second[i]
	return result


func _save(id: String, samples: PackedFloat32Array) -> void:
	var peak := 0.0001
	for sample in samples:
		peak = maxf(peak, absf(sample))
	# Cut the inaudible tail and fade the end.
	var count := samples.size()
	while count > 1 and absf(samples[count - 1]) < peak * 0.001:
		count -= 1
	var fade := mini(count, int(0.008 * RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(samples[i] / peak * 0.89 * 32767.0 * minf(1.0, float(count - i) / fade)))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	var error := stream.save_to_wav(FOLDER + id + ".wav")
	if error:
		push_error("%s: %s" % [id, error_string(error)])
