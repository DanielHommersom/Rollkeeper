class_name DiceSkin
extends RefCounted
## Dice skins. Names are translation keys.

var id := ""
var body := Color.WHITE
var ink := Color.BLACK
var edge := Color.GRAY
var metallic := 0.0
var roughness := 0.4
var premium := false

static var _all: Array[DiceSkin] = []


static func all() -> Array[DiceSkin]:
	if _all.is_empty():
		_all = [
			_make("ivory", "f3ede0", "1b1d24", "d9cfbb", 0.0, 0.38, false),
			_make("obsidian", "17181d", "d8b45a", "2a2c33", 0.1, 0.22, false),
			_make("jade", "2f7d66", "f4f0e6", "245f4e", 0.0, 0.25, false),
			_make("ruby", "a3242e", "f6e7c1", "7e1a22", 0.05, 0.24, false),
			_make("brass", "c9a04a", "231a0b", "a6802f", 0.85, 0.32, true),
			_make("bone", "e6e1d3", "7a1f2b", "c7c0ae", 0.0, 0.55, true),
			_make("sapphire", "234c8f", "f2f4f8", "1a3a6e", 0.05, 0.24, true),
			_make("amber", "e3a33b", "2a1a06", "c08728", 0.0, 0.3, true),
		]
	return _all


static func find(skin_id: String) -> DiceSkin:
	for skin in all():
		if skin.id == skin_id:
			return skin
	return all()[0]


func name_key() -> String:
	return "SKIN_" + id.to_upper()


static func _make(p_id: String, p_body: String, p_ink: String, p_edge: String, p_metallic: float, p_roughness: float, p_premium: bool) -> DiceSkin:
	var skin := DiceSkin.new()
	skin.id = p_id
	skin.body = Color(p_body)
	skin.ink = Color(p_ink)
	skin.edge = Color(p_edge)
	skin.metallic = p_metallic
	skin.roughness = p_roughness
	skin.premium = p_premium
	return skin
