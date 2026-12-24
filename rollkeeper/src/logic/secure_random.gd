class_name SecureRandom
extends RefCounted
## Cryptographically secure random numbers. Everything that influences a roll uses this class.

static var _crypto := Crypto.new()
static var _buffer := PackedByteArray()
static var _offset := 0


static func _next_u32() -> int:
	if _offset + 4 > _buffer.size():
		_buffer = _crypto.generate_random_bytes(1024)
		_offset = 0
	var value := _buffer.decode_u32(_offset)
	_offset += 4
	return value


## Uniform integer in 0..count-1. Rejection sampling avoids modulo bias.
static func index(count: int) -> int:
	assert(count > 0)
	var limit := 0x100000000 - (0x100000000 % count)
	var value := _next_u32()
	while value >= limit:
		value = _next_u32()
	return value % count


static func range_f(from: float, to: float) -> float:
	return from + (to - from) * (_next_u32() / 4294967296.0)


## Uniformly distributed direction on the unit sphere.
static func direction() -> Vector3:
	var y := range_f(-1.0, 1.0)
	var angle := range_f(0.0, TAU)
	var r := sqrt(maxf(0.0, 1.0 - y * y))
	return Vector3(r * cos(angle), y, r * sin(angle))


## Uniformly distributed orientation (Shoemake).
static func rotation() -> Quaternion:
	var u := range_f(0.0, 1.0)
	var a := range_f(0.0, TAU)
	var b := range_f(0.0, TAU)
	return Quaternion(sqrt(1.0 - u) * sin(a), sqrt(1.0 - u) * cos(a), sqrt(u) * sin(b), sqrt(u) * cos(b)).normalized()


static func id() -> String:
	return _crypto.generate_random_bytes(8).hex_encode()
