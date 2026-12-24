class_name RollRecord
extends RefCounted
## One roll in the history.

var id := ""
var time := 0
var preset := ""
var game_id := ""
var player_id := ""
var dice: Array[DieResult] = []
var insight: Insight


func total() -> int:
	var sum := 0
	for die in dice:
		if die.sides != DieKind.COIN:
			sum += die.value
	return sum


func dice_set() -> DiceSet:
	var result := DiceSet.new()
	for die in dice:
		result.add(die.sides)
	return result


## Total, or heads/tails when only coins were thrown.
func headline() -> String:
	var heads := 0
	var coins := 0
	for die in dice:
		if die.sides == DieKind.COIN:
			coins += 1
			heads += 1 if die.value == 1 else 0
	if coins == dice.size():
		if coins == 1:
			return dice[0].text()
		return String(TranslationServer.translate("COINS_RESULT")).format({"heads": heads, "tails": coins - heads})
	return str(total())


func to_dict() -> Dictionary:
	var values := []
	for die in dice:
		values.append(die.to_array())
	var data := {"id": id, "time": time, "preset": preset, "game": game_id, "player": player_id, "dice": values}
	if insight:
		data["insight"] = insight.to_dict()
	return data


static func from_dict(data: Dictionary) -> RollRecord:
	var record := RollRecord.new()
	record.id = str(data.get("id", ""))
	record.time = int(data.get("time", 0))
	record.preset = str(data.get("preset", ""))
	record.game_id = str(data.get("game", ""))
	record.player_id = str(data.get("player", ""))
	for item: Variant in data.get("dice", []):
		var die: DieResult = DieResult.from_array(item) if item is Array else null
		if die:
			record.dice.append(die)
	if data.get("insight") is Dictionary:
		record.insight = Insight.from_dict(data["insight"])
	return null if record.dice.is_empty() else record
