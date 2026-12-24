class_name ShakeDetector
extends RefCounted
## Follows how the phone is shaken: when it starts, how hard it goes and when it stops.
## Shaking means going back and forth. One bump, putting the phone down or tilting it does not count.
## Forces are in g, whatever unit the sensor uses.

const START_FORCE := 0.55
const SWINGS := 3
const WINDOW := 0.75
## Two peaks closer together than this are the ringing of one bump.
const MIN_SWING := 0.05
const CALM_FORCE := 0.4
const CALM_TIME := 0.22

## True from the moment a shake is recognised until the phone is calm again.
var shaking := false
## Only true in the update in which the shake starts.
var started := false
## Only above 0 in an update in which the phone changes direction: how hard that swing was.
var jolt := 0.0
## The movement of the phone itself, without gravity.
var motion := Vector3.ZERO

var _rest := Vector3.ZERO
var _swings: Array[float] = []
var _direction := Vector3.ZERO
var _calm := 0.0
var _clock := 0.0


## Feed one sample. `gravity` is zero on devices that cannot measure it separately.
func update(acceleration: Vector3, gravity: Vector3, delta: float) -> void:
	_clock += delta
	started = false
	jolt = 0.0
	if acceleration.is_zero_approx():
		motion = Vector3.ZERO
		return
	if gravity.is_zero_approx():
		# Estimate it: what stays the same over time is gravity.
		_rest = acceleration if _rest.is_zero_approx() else _rest.lerp(acceleration, 1.0 - exp(-delta * 2.0))
		gravity = _rest
	motion = (acceleration - gravity) / maxf(gravity.length(), 0.3 * acceleration.length())
	var force := motion.length()

	_calm = 0.0 if force > CALM_FORCE else _calm + delta
	if _calm >= CALM_TIME:
		shaking = false
		_swings.clear()
		_direction = Vector3.ZERO
	if force < START_FORCE:
		return
	var heading := motion / force
	if not _swings.is_empty() and (_clock - _swings[-1] < MIN_SWING or heading.dot(_direction) > -0.3):
		return
	_direction = heading
	jolt = force
	_swings.append(_clock)
	_swings = _swings.filter(func(time: float) -> bool: return _clock - time <= WINDOW)
	if not shaking and _swings.size() >= SWINGS:
		shaking = true
		started = true


func reset() -> void:
	shaking = false
	started = false
	jolt = 0.0
	motion = Vector3.ZERO
	_swings.clear()
	_direction = Vector3.ZERO
