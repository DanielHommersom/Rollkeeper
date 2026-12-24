extends Node
## Sound and vibration. What you hear depends on what a die hits (table, edge, another die), how hard it
## lands and whether it is a coin. The files are made by tools/build_sounds.gd.

const VOICES := 20
const VARIANTS := 4
const HARD_FROM := 0.42
const HAPTIC_INTERVAL := 45
## Many dice at once: every sound within this time makes the next one softer.
const CROWD_MS := 90.0
## Evens out how loud the materials sound to the ear, in dB.
const LEVELS: Dictionary[String, float] = {
	"felt": 0.0, "linen": -1.0, "walnut": -2.0, "slate": -5.0, "rim": -3.0, "dice": -5.0, "coin": -11.0,
}

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _streams: Dictionary[String, AudioStream] = {}
var _last_variant: Dictionary[String, int] = {}
var _last_haptic := 0
var _crowd := 0.0
var _last_impact := 0


func _ready() -> void:
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	# Forty dice landing together may not distort.
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limiter)


func impact(strength: float, target: DieBody.Target, coin: bool) -> void:
	var now := Time.get_ticks_msec()
	_crowd = _crowd * exp(-(now - _last_impact) / CROWD_MS) + 1.0
	_last_impact = now
	var volume := linear_to_db(strength) * 0.9 - 1.0 - minf(9.0, 3.0 * log(_crowd) / log(2.0))
	var surface := Surface.resolve(Entitlements.active_surface(), Settings.is_dark())
	var material: String = {DieBody.Target.DIE: "dice", DieBody.Target.EDGE: "rim"}.get(target, surface)
	_play(_pick(material, strength), volume + LEVELS[material], SecureRandom.range_f(0.95, 1.06))
	if coin:
		# Cloth damps the ring of a coin.
		var damped := 6.0 if material in ["felt", "linen"] else 0.0
		_play(_pick("coin", strength), volume + LEVELS.coin - damped, SecureRandom.range_f(0.97, 1.03))
	vibrate(int(8 + 14 * strength), 0.25 + 0.75 * strength)


func tick() -> void:
	_play("tap", -15.0, 1.0)
	vibrate(10, 0.4)


func hold() -> void:
	_play("hold", -8.0, 1.0)
	vibrate(14, 0.6)


func result(tone: Insight.Tone) -> void:
	match tone:
		Insight.Tone.GOOD:
			_play("good", -15.0, 1.0)
		Insight.Tone.GREAT:
			_play("great", -9.0, 1.0)
			vibrate(60, 1.0)
		Insight.Tone.BAD:
			_play("bad", -9.0, 1.0)
			vibrate(90, 0.8)


## A recording for this material and strength, never the same one twice in a row.
func _pick(material: String, strength: float) -> String:
	var key := "%s_%s" % [material, "hard" if strength >= HARD_FROM else "soft"]
	var variant := SecureRandom.index(VARIANTS)
	if variant == _last_variant.get(key, -1):
		variant = (variant + 1) % VARIANTS
	_last_variant[key] = variant
	return "%s_%d" % [key, variant + 1]


## On iPhone Godot plays this through Core Haptics; iPads have no vibration motor.
func vibrate(milliseconds: int, amplitude: float) -> void:
	var now := Time.get_ticks_msec()
	if Settings.value("haptics") and OS.has_feature("mobile") and now - _last_haptic >= HAPTIC_INTERVAL:
		_last_haptic = now
		Input.vibrate_handheld(milliseconds, amplitude)


func _play(sound: String, volume: float, pitch: float) -> void:
	if not Settings.value("sound"):
		return
	if not _streams.has(sound):
		_streams[sound] = load("res://assets/sounds/%s.wav" % sound)
	var player := _free_voice()
	player.stream = _streams[sound]
	player.volume_db = volume
	player.pitch_scale = pitch
	player.play()


## A silent player when there is one, otherwise the one that has been playing longest.
func _free_voice() -> AudioStreamPlayer:
	for i in VOICES:
		var player := _players[(_next + i) % VOICES]
		if not player.playing:
			_next = (_next + i + 1) % VOICES
			return player
	var oldest := _players[_next]
	_next = (_next + 1) % VOICES
	return oldest
