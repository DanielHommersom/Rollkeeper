class_name RollPlan
extends RefCounted
## Translates logical dice to physical dice and face indices back to results.
## Physical dice are dictionaries {id, kind}; the id is "<index>" or "<index>u" for the units of a d100.


static func physical(dice: Array[int]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in dice.size():
		if dice[i] == DieKind.D100:
			result.append({"id": str(i), "kind": DieKind.TENS})
			result.append({"id": "%du" % i, "kind": 10})
		else:
			result.append({"id": str(i), "kind": dice[i]})
	return result


static func logical_index(physical_id: String) -> int:
	return int(physical_id.trim_suffix("u"))


static func physical_ids(index: int, sides: int) -> Array[String]:
	var result: Array[String] = [str(index)]
	if sides == DieKind.D100:
		result.append("%du" % index)
	return result


static func evaluate(dice: Array[int], faces: Dictionary, held: Array[int]) -> Array[DieResult]:
	var result: Array[DieResult] = []
	for i in dice.size():
		var face: int = faces[str(i)]
		var value := DieKind.percentile(face, faces["%du" % i]) if dice[i] == DieKind.D100 else DieKind.value(dice[i], face)
		result.append(DieResult.create(dice[i], value, not held.has(i)))
	return result


## Faces without animation: uniform and cryptographically secure.
static func instant_faces(physical_dice: Array[Dictionary], held_faces: Dictionary) -> Dictionary:
	var result := {}
	for die in physical_dice:
		result[die.id] = held_faces.get(die.id, -1)
		if result[die.id] < 0:
			result[die.id] = SecureRandom.index(DieKind.face_count(die.kind))
	return result
