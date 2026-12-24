extends Node
## The players at the table and whose turn it is.

signal changed

const MAX_PLAYERS := 8

var list: Array[Player] = []
var current_index := 0


func _ready() -> void:
	restore(Storage.read("players", {}))


func restore(data: Dictionary) -> void:
	list.clear()
	for item: Variant in data.get("players", []):
		if item is Dictionary and list.size() < MAX_PLAYERS:
			list.append(Player.from_dict(item))
	current_index = clampi(int(data.get("current", 0)), 0, maxi(0, list.size() - 1))


func current() -> Player:
	return null if list.is_empty() else list[current_index]


func find(id: String) -> Player:
	for player in list:
		if player.id == id:
			return player
	return null


func next() -> Player:
	return null if list.is_empty() else list[(current_index + 1) % list.size()]


func add(player_name: String) -> Player:
	var trimmed := player_name.strip_edges().left(20)
	if trimmed.is_empty() or list.size() >= MAX_PLAYERS:
		return null
	var used := list.map(func(player: Player) -> int: return player.color_index)
	var color := 0
	while used.has(color):
		color += 1
	var player := Player.create(trimmed, color)
	list.append(player)
	_save()
	return player


func rename(id: String, player_name: String) -> void:
	var player := find(id)
	if player and not player_name.strip_edges().is_empty():
		player.name = player_name.strip_edges().left(20)
		_save()


func cycle_color(id: String) -> void:
	var player := find(id)
	if player:
		player.color_index = (player.color_index + 1) % Player.COLORS.size()
		_save()


## Removing somebody keeps the turn with the same person where possible.
func remove(id: String) -> void:
	for i in list.size():
		if list[i].id == id:
			list.remove_at(i)
			if i < current_index:
				current_index -= 1
			if current_index >= list.size():
				current_index = 0
			_save()
			return


func select(index: int) -> void:
	if index >= 0 and index < list.size() and index != current_index:
		current_index = index
		_save()


func advance() -> void:
	if list.size() > 1:
		current_index = (current_index + 1) % list.size()
		_save()


func to_dict() -> Dictionary:
	return {"current": current_index, "players": list.map(func(player: Player) -> Dictionary: return player.to_dict())}


func _save() -> void:
	Storage.queue("players", to_dict)
	changed.emit()
