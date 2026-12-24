class_name DieResult
extends RefCounted
## Outcome of one logical die. `thrown` is false for a die that was held during this roll.

var sides := 6
var value := 1
var thrown := true


static func create(p_sides: int, p_value: int, p_thrown := true) -> DieResult:
	var result := DieResult.new()
	result.sides = p_sides
	result.value = p_value
	result.thrown = p_thrown
	return result


func text() -> String:
	return DieKind.value_text(sides, value)


func to_array() -> Array:
	return [sides, value, 1 if thrown else 0]


static func from_array(data: Array) -> DieResult:
	if data.size() < 3 or not DieKind.is_valid(int(data[0])):
		return null
	return create(int(data[0]), int(data[1]), int(data[2]) == 1)
