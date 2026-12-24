class_name DiceSet
extends RefCounted
## A selection of dice, e.g. 2 × d6 + 1 × d20.

const MAX_DICE := 40

var counts: Dictionary[int, int] = {}


## Accepts numbers as well as the text keys that JSON produces.
static func of(values: Dictionary) -> DiceSet:
	var result := DiceSet.new()
	var amounts := {}
	for sides: Variant in values:
		amounts[int(sides)] = int(values[sides])
	for sides in DieKind.ALL:
		for i in amounts.get(sides, 0):
			if not result.add(sides):
				break
	return result


func add(sides: int) -> bool:
	if not DieKind.is_valid(sides) or physical_count() + DieKind.physical_count(sides) > MAX_DICE:
		return false
	counts[sides] = count(sides) + 1
	return true


func remove(sides: int) -> void:
	if count(sides) > 1:
		counts[sides] -= 1
	else:
		counts.erase(sides)


func count(sides: int) -> int:
	return counts.get(sides, 0)


func is_empty() -> bool:
	return counts.is_empty()


func physical_count() -> int:
	var total := 0
	for sides in counts:
		total += counts[sides] * DieKind.physical_count(sides)
	return total


## Logical dice in a fixed order.
func dice() -> Array[int]:
	var result: Array[int] = []
	for sides in DieKind.ALL:
		for i in count(sides):
			result.append(sides)
	return result


func only_coins() -> bool:
	return counts.size() == 1 and counts.has(DieKind.COIN)


func label() -> String:
	var parts := PackedStringArray()
	for sides in DieKind.ALL:
		var n := count(sides)
		if n == 0:
			continue
		if sides == DieKind.COIN:
			parts.append(DieKind.short_name(sides) if n == 1 else "%d× %s" % [n, DieKind.short_name(sides)])
		else:
			parts.append(("%d" % n if n > 1 else "") + DieKind.short_name(sides))
	return " + ".join(parts)


## Stable identity, independent of language.
func key() -> String:
	var parts := PackedStringArray()
	for sides in DieKind.ALL:
		if count(sides) > 0:
			parts.append("%dx%d" % [count(sides), sides])
	return "+".join(parts)


func to_dict() -> Dictionary:
	var result := {}
	for sides in counts:
		result[str(sides)] = counts[sides]
	return result
