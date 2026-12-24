class_name DieKind
extends RefCounted
## Everything about a kind of die, identified by its number of sides (2 is the coin).
## A d100 is logical: on the table it is a tens die (TENS) plus a d10.

const COIN := 2
const D100 := 100
const TENS := 1000
const ALL: Array[int] = [4, 6, 8, 10, 12, 20, 100, 2]


static func is_valid(sides: int) -> bool:
	return ALL.has(sides)


## Faces of the physical die.
static func face_count(kind: int) -> int:
	return 10 if kind == TENS or kind == D100 else kind


## How many physical dice one logical die takes on the table.
static func physical_count(sides: int) -> int:
	return 2 if sides == D100 else 1


static func value(kind: int, face: int) -> int:
	return face * 10 if kind == TENS else face + 1


## Text printed on a face.
static func face_label(kind: int, face: int) -> String:
	if kind == TENS:
		return "%02d" % (face * 10)
	if kind == 10 and face == 9:
		return "0"
	return str(face + 1)


static func percentile(tens_face: int, unit_face: int) -> int:
	var total := tens_face * 10 + (unit_face + 1) % 10
	return 100 if total == 0 else total


static func short_name(sides: int) -> String:
	return TranslationServer.translate("DIE_COIN") if sides == COIN else letter() + str(sides)


## A d6 is a W6 in German and a k6 in Polish.
static func letter() -> String:
	return TranslationServer.translate("DIE_LETTER")


static func value_text(sides: int, number: int) -> String:
	if sides == COIN:
		return TranslationServer.translate("COIN_HEADS" if number == 1 else "COIN_TAILS")
	return str(number)
