class_name GameState
extends RefCounted
## Memory of a running game: position in the turn, doubles streak and the count per total.

var game_id := ""
var roll_in_turn := 0
var doubles_streak := 0
var turn_over := false
var rolls := 0
var totals: Dictionary[int, int] = {}


static func create() -> GameState:
	var state := GameState.new()
	state.game_id = SecureRandom.id()
	return state


func start_turn() -> void:
	roll_in_turn = 0
	doubles_streak = 0
	turn_over = false


func to_dict() -> Dictionary:
	var by_total := {}
	for total in totals:
		by_total[str(total)] = totals[total]
	return {"id": game_id, "roll": roll_in_turn, "doubles": doubles_streak, "over": turn_over, "rolls": rolls, "totals": by_total}


static func from_dict(data: Dictionary) -> GameState:
	var state := create()
	state.game_id = str(data.get("id", state.game_id))
	state.roll_in_turn = int(data.get("roll", 0))
	state.doubles_streak = int(data.get("doubles", 0))
	state.turn_over = bool(data.get("over", false))
	state.rolls = int(data.get("rolls", 0))
	var by_total: Dictionary = data.get("totals", {})
	for total: String in by_total:
		state.totals[int(total)] = int(by_total[total])
	return state
