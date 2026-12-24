class_name Player
extends RefCounted

const COLORS: Array[Color] = [
	Color("c79a3a"), Color("3f8c78"), Color("b3333d"), Color("3861ad"),
	Color("8c5cad"), Color("d97b35"), Color("4f7d3a"), Color("6d7480"),
]

var id := ""
var name := ""
var color_index := 0


static func create(p_name: String, p_color_index: int) -> Player:
	var player := Player.new()
	player.id = SecureRandom.id()
	player.name = p_name
	player.color_index = p_color_index
	return player


func color() -> Color:
	return COLORS[posmod(color_index, COLORS.size())]


func initials() -> String:
	var result := ""
	for part in name.split(" ", false).slice(0, 2):
		result += part.left(1)
	return result.to_upper()


func to_dict() -> Dictionary:
	return {"id": id, "name": name, "color": color_index}


static func from_dict(data: Dictionary) -> Player:
	var player := Player.new()
	player.id = str(data.get("id", SecureRandom.id()))
	player.name = str(data.get("name", "?"))
	player.color_index = int(data.get("color", 0))
	return player
