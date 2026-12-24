class_name GamePreset
extends RefCounted
## Built-in games. Deliberately generic names.

const FIVE := "five_dice"
const PROPERTY := "property_dice"
const SETTLERS := "settlers_dice"
const IDS: Array[String] = [FIVE, PROPERTY, SETTLERS]
const DICE: Dictionary[String, int] = {FIVE: 5, PROPERTY: 2, SETTLERS: 2}


static func is_valid(id: String) -> bool:
	return IDS.has(id)


static func dice_set(id: String) -> DiceSet:
	return DiceSet.of({6: DICE[id]})


static func name_key(id: String) -> String:
	return "PRESET_" + id.to_upper()


static func description_key(id: String) -> String:
	return name_key(id) + "_DESC"
