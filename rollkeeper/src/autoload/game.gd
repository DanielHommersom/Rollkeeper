extends Node
## The running session: which dice, which game, what is held and whose turn it is.
## It does not know how dice are thrown: a roller (the 3D table) supplies the faces.

signal dice_changed
signal hold_changed
signal roll_started
signal roll_finished(record: RollRecord)
signal turn_changed
signal game_ended

const MAX_RECENTS := 8

var preset := ""
var dice_set := DiceSet.of({20: 1})
var state := GameState.create()
var held: Array[int] = []
var faces := {}
var last_record: RollRecord
var last_player: Player
var insights: Array[Insight] = []
var recents: Array[DiceSet] = []
var rolling := false
## Callable(physical: Array[Dictionary], held_faces: Dictionary, flick: Vector2) -> Dictionary, may await.
var roller: Callable

var _dice: Array[int] = []
var _custom_set := DiceSet.of({20: 1})
## Games that were left for another one, by preset ("" = your own dice): see _park().
var _parked: Dictionary[String, Dictionary] = {}


func _ready() -> void:
	restore(Storage.read("session", {}))


func restore(data: Dictionary) -> void:
	preset = str(data.get("preset", ""))
	if not GamePreset.is_valid(preset):
		preset = ""
	var saved: Variant = data.get("custom")
	if saved is Dictionary and not saved.is_empty():
		_custom_set = DiceSet.of(saved)
	dice_set = GamePreset.dice_set(preset) if preset else _custom_set
	_dice = dice_set.dice()
	if data.get("state") is Dictionary:
		state = _saved_state(preset, data["state"])
	_parked.clear()
	var games: Variant = data.get("games")
	if games is Dictionary:
		for id: String in games:
			if GamePreset.is_valid(id) and id != preset and games[id] is Dictionary:
				_parked[id] = {"state": _saved_state(id, games[id])}
	recents.clear()
	for item: Variant in data.get("recents", []):
		if item is Dictionary:
			var entry := DiceSet.of(item)
			if not entry.is_empty():
				recents.append(entry)


## The dice themselves are not saved, so an interrupted turn starts at a fresh roll.
func _saved_state(id: String, data: Dictionary) -> GameState:
	var result := GameState.from_dict(data)
	if id == GamePreset.FIVE:
		result.start_turn()
	return result


func dice() -> Array[int]:
	return _dice


# --- Choosing dice -----------------------------------------------------------

## Continues the game where it was left, or starts it.
func select_preset(id: String) -> void:
	if rolling or not GamePreset.is_valid(id) or id == preset:
		return
	_park()
	_open(id)


func select_dice(value: DiceSet) -> void:
	if rolling:
		return
	if preset:
		_park()
	preset = ""
	_custom_set = DiceSet.of(value.counts)
	_reset(_custom_set)


## Back to the dice you picked yourself.
func free_play() -> void:
	if rolling or preset.is_empty():
		return
	_park()
	_open("")


## True when this game was left halfway.
func is_parked(id: String) -> bool:
	return id != preset and _parked.has(id) and (_parked[id].state as GameState).rolls > 0


## Puts the whole table aside: counters, dice, held dice and whose turn it is.
func _park() -> void:
	var player := Players.current()
	_parked[preset] = {
		"state": state, "faces": faces, "held": held.duplicate(), "record": last_record,
		"player": last_player, "insights": insights, "turn": player.id if player else "",
	}


func _open(id: String) -> void:
	preset = id
	var value := GamePreset.dice_set(id) if id else _custom_set
	if not _parked.has(id):
		_reset(value)
		return
	var saved := _parked[id]
	_parked.erase(id)
	dice_set = value
	_dice = value.dice()
	_clear_table()
	state = saved.state
	if saved.get("record"):
		faces = saved.faces
		held.assign(saved.held)
		last_record = saved.record
		last_player = saved.player
		insights.assign(saved.insights)
	for i in Players.list.size():
		if Players.list[i].id == saved.get("turn", ""):
			Players.select(i)
	_save()
	dice_changed.emit()


func clear_dice() -> void:
	if not rolling and preset.is_empty():
		select_dice(DiceSet.new())


func add_die(sides: int) -> bool:
	if rolling or preset:
		return false
	if not _custom_set.add(sides):
		return false
	_reset(_custom_set)
	return true


func remove_die(sides: int) -> void:
	if not rolling and not preset:
		_custom_set.remove(sides)
		_reset(_custom_set)


func end_game() -> void:
	if rolling or preset.is_empty():
		return
	_open("")
	game_ended.emit()


func _reset(value: DiceSet) -> void:
	dice_set = value
	_dice = value.dice()
	state = GameState.create()
	_clear_table()
	_save()
	dice_changed.emit()


func _clear_table() -> void:
	held.clear()
	faces = {}
	last_record = null
	last_player = null
	insights = []


# --- Holding and turns -------------------------------------------------------

func can_hold() -> bool:
	return not rolling and last_record != null and GameRules.allows_hold(preset) and not (preset and state.turn_over)


func toggle_hold(index: int) -> void:
	if not can_hold() or index < 0 or index >= _dice.size():
		return
	if held.has(index):
		held.erase(index)
	else:
		held.append(index)
	hold_changed.emit()


func rolls_left() -> int:
	return maxi(0, GameRules.ROLLS_PER_TURN - state.roll_in_turn) if preset == GamePreset.FIVE else -1


## Five Dice: stop before the third roll (the score has been written down).
func end_turn() -> void:
	if rolling or state.roll_in_turn == 0:
		return
	_next_turn()


func select_player(index: int) -> void:
	if rolling or index == Players.current_index:
		return
	Players.select(index)
	_start_turn()


func _next_turn() -> void:
	if Settings.value("auto_advance"):
		Players.advance()
	_start_turn()


func _start_turn() -> void:
	state.start_turn()
	held.clear()
	hold_changed.emit()
	_save()
	turn_changed.emit()


# --- Rolling -----------------------------------------------------------------

func can_roll() -> bool:
	return not rolling and not _dice.is_empty() and roller.is_valid() and held.size() < _dice.size()


func roll(flick := Vector2.ZERO) -> void:
	if not can_roll():
		return
	# Five Dice keeps the turn visible after the third roll; the next roll is for the next player.
	if state.turn_over and preset == GamePreset.FIVE:
		_next_turn()
	elif state.turn_over:
		state.start_turn()
	rolling = true
	# Throwing the rest again while holding dice still belongs to the player who threw first.
	if preset or held.is_empty() or last_record == null:
		last_player = Players.current()
	roll_started.emit()

	var held_faces := {}
	for index in held:
		for id in RollPlan.physical_ids(index, _dice[index]):
			held_faces[id] = faces[id]
	faces = await roller.call(RollPlan.physical(_dice), held_faces, flick)
	_finish()


func _finish() -> void:
	var record := RollRecord.new()
	record.id = SecureRandom.id()
	record.time = int(Time.get_unix_time_from_system())
	record.preset = preset
	record.game_id = state.game_id
	record.player_id = last_player.id if last_player else ""
	record.dice = RollPlan.evaluate(_dice, faces, held)
	insights = GameRules.apply(preset, record.dice, state)
	record.insight = insights[0] if not insights.is_empty() else null
	last_record = record
	rolling = false
	History.add(record)
	if preset.is_empty():
		_remember(dice_set)
	elif state.turn_over:
		held.clear()
	if state.turn_over and preset != GamePreset.FIVE and Settings.value("auto_advance") and held.is_empty():
		Players.advance()
	_save()
	roll_finished.emit(record)


func _remember(value: DiceSet) -> void:
	var key := value.key()
	if not recents.is_empty() and recents[0].key() == key:
		return
	recents = recents.filter(func(entry: DiceSet) -> bool: return entry.key() != key)
	recents.push_front(DiceSet.of(value.counts))
	if recents.size() > MAX_RECENTS:
		recents.resize(MAX_RECENTS)


func to_dict() -> Dictionary:
	return {
		"preset": preset, "custom": _custom_set.to_dict(), "state": state.to_dict(), "games": _parked_states(),
		"recents": recents.map(func(entry: DiceSet) -> Dictionary: return entry.to_dict()),
	}


func _parked_states() -> Dictionary:
	var result := {}
	for id in _parked:
		if id:
			result[id] = (_parked[id].state as GameState).to_dict()
	return result


func _save() -> void:
	Storage.queue("session", to_dict)
