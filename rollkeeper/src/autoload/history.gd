extends Node
## All rolls, newest first.

signal changed

const LIMIT := 1500

var records: Array[RollRecord] = []


func _ready() -> void:
	restore(Storage.read("history", []))


func restore(data: Array) -> void:
	records.clear()
	for item: Variant in data:
		var record: RollRecord = RollRecord.from_dict(item) if item is Dictionary else null
		if record:
			records.append(record)


func add(record: RollRecord) -> void:
	records.push_front(record)
	if records.size() > LIMIT:
		records.resize(LIMIT)
	_save()


## Empty id: everybody.
func for_player(player_id: String) -> Array[RollRecord]:
	if player_id.is_empty():
		return records
	return records.filter(func(record: RollRecord) -> bool: return record.player_id == player_id)


func clear() -> void:
	records.clear()
	_save()


func to_array() -> Array:
	return records.map(func(record: RollRecord) -> Dictionary: return record.to_dict())


func _save() -> void:
	Storage.queue("history", to_array)
	changed.emit()
