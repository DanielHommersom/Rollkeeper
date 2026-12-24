extends GutTest


func _dice(values: Array, sides := 6) -> Array[DieResult]:
	var result: Array[DieResult] = []
	for value: int in values:
		result.append(DieResult.create(sides, value))
	return result


func _score(values: Array[int], key: String) -> int:
	for entry in GameRules.five_dice_scores(values):
		if entry[0] == key:
			return entry[1]
	return -1


# --- Randomness and dice -----------------------------------------------------

func test_secure_index_stays_in_range_and_reaches_every_face() -> void:
	var seen := {}
	for i in 4000:
		var value := SecureRandom.index(20)
		assert_between(value, 0, 19) if value < 0 or value > 19 else null
		seen[value] = true
	assert_eq(seen.size(), 20)


func test_secure_index_is_uniform() -> void:
	var counts := PackedInt32Array([0, 0, 0, 0, 0, 0])
	for i in 12000:
		counts[SecureRandom.index(6)] += 1
	var chi := 0.0
	for count in counts:
		chi += pow(count - 2000.0, 2) / 2000.0
	assert_lt(chi, 30.0, "p < 0.00002 with five degrees of freedom")


func test_rotation_is_normalized() -> void:
	for i in 50:
		assert_almost_eq(SecureRandom.rotation().length(), 1.0, 0.0001)


func test_percentile() -> void:
	assert_eq(DieKind.percentile(0, 9), 100, "00 + 0")
	assert_eq(DieKind.percentile(7, 2), 73)
	assert_eq(DieKind.percentile(0, 0), 1)
	assert_eq(DieKind.percentile(9, 9), 90)


func test_dice_set_limit_counts_physical_dice() -> void:
	var dice := DiceSet.of({100: 20})
	assert_eq(dice.physical_count(), 40)
	assert_false(dice.add(6))
	assert_eq(DiceSet.of({6: 99}).count(6), 40)


func test_dice_set_survives_json() -> void:
	var dice := DiceSet.of({6: 3, 20: 1, 2: 2})
	var copy := DiceSet.of(JSON.parse_string(JSON.stringify(dice.to_dict())))
	assert_eq(copy.key(), dice.key())


func test_dice_set_remove() -> void:
	var dice := DiceSet.of({6: 2})
	dice.remove(6)
	assert_eq(dice.count(6), 1)
	dice.remove(6)
	assert_true(dice.is_empty())


func test_roll_plan_for_d100() -> void:
	var dice: Array[int] = [6, 100]
	var physical := RollPlan.physical(dice)
	assert_eq(physical.map(func(die: Dictionary) -> String: return die.id), ["0", "1", "1u"])
	var held: Array[int] = [0]
	var result := RollPlan.evaluate(dice, {"0": 3, "1": 4, "1u": 1}, held)
	assert_eq(result[0].value, 4)
	assert_false(result[0].thrown, "held dice are marked, for the fairness test")
	assert_eq(result[1].value, 42)
	assert_true(result[1].thrown)


func test_instant_faces_keeps_held() -> void:
	var dice: Array[int] = [6, 6, 20]
	for i in 50:
		var faces := RollPlan.instant_faces(RollPlan.physical(dice), {"1": 0})
		assert_eq(faces["1"], 0)
		assert_between(faces["2"], 0, 19)


# --- Geometry ----------------------------------------------------------------

func test_opposite_faces_add_up() -> void:
	for sides: int in [6, 8, 10, 12, 20]:
		var model := PolyhedronBuilder.model(sides)
		assert_eq(model.faces.size(), sides)
		var labels := {}
		for face in model.faces:
			labels[face.label] = true
			for other in model.faces:
				if other.normal.dot(face.normal) < -0.999:
					assert_eq(face.label + 1 + other.label + 1, sides + 1, "d%d" % sides)
		assert_eq(labels.size(), sides, "d%d has unique labels" % sides)


func test_every_face_can_be_shown_and_read_back() -> void:
	for kind: int in [2, 4, 6, 8, 10, 12, 20, DieKind.TENS]:
		var model := PolyhedronBuilder.model(kind)
		for face in DieKind.face_count(kind):
			for yaw: float in [0.0, 1.1, 4.0]:
				var basis := model.basis_for(face, yaw)
				assert_almost_eq(basis.determinant(), 1.0, 0.001)
				var reading := model.read(basis)
				assert_eq(reading.face, face, "kind %d" % kind)
				assert_almost_eq(float(reading.flatness), 1.0, 0.001)


func test_crooked_die_is_recognised() -> void:
	var model := PolyhedronBuilder.model(6)
	var tilted := Basis(Vector3.RIGHT, deg_to_rad(20)) * model.basis_for(3)
	assert_lt(float(model.read(tilted).flatness), 0.99)


func test_mesh_faces_outward() -> void:
	for kind: int in [2, 4, 6, 8, 10, 12, 20]:
		var arrays := PolyhedronBuilder.mesh(PolyhedronBuilder.model(kind), 1.0).surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var wrong := 0
		for i in range(0, indices.size(), 3):
			var a := points[indices[i]]
			var normal := (points[indices[i + 1]] - a).cross(points[indices[i + 2]] - a)
			# Clockwise front faces: the cross product points inward.
			if normal.length() > 1e-6 and normal.normalized().dot((a + points[indices[i + 1]] + points[indices[i + 2]]).normalized()) > 0.01:
				wrong += 1
		assert_eq(wrong, 0, "d%d" % kind)


# --- Five Dice ---------------------------------------------------------------

func test_five_dice_scores() -> void:
	assert_eq(_score([2, 2, 3, 3, 3], "SCORE_FULL_HOUSE"), 25)
	assert_eq(_score([1, 2, 3, 4, 5], "SCORE_LARGE_STRAIGHT"), 40)
	assert_eq(_score([1, 2, 3, 4, 5], "SCORE_SMALL_STRAIGHT"), 30)
	assert_eq(_score([1, 3, 4, 5, 6], "SCORE_SMALL_STRAIGHT"), 30)
	assert_eq(_score([1, 2, 3, 5, 6], "SCORE_SMALL_STRAIGHT"), 0)
	assert_eq(_score([6, 6, 6, 6, 6], "SCORE_FIVE_KIND"), 50)
	assert_eq(_score([6, 6, 6, 6, 6], "SCORE_FULL_HOUSE"), 0)
	assert_eq(_score([4, 4, 4, 4, 1], "SCORE_FOUR_KIND"), 17)
	assert_eq(_score([4, 4, 1, 2, 1], "SCORE_THREE_KIND"), 0)
	assert_eq(_score([4, 4, 1, 2, 1], "SCORE_4"), 8)


func test_five_dice_tips() -> void:
	assert_eq(GameRules.five_dice_tips([1, 2, 3, 4, 5])[0], ["SCORE_LARGE_STRAIGHT", 40])
	assert_eq(GameRules.five_dice_tips([1, 1, 2, 4, 6]), [["SCORE_CHANCE", 14]], "a pair is no tip")
	assert_eq(GameRules.five_dice_tips([6, 6, 6, 6, 1])[0], ["SCORE_FOUR_KIND", 25])


func test_five_dice_turn_ends_after_three_rolls() -> void:
	var state := GameState.create()
	for roll in 3:
		assert_false(state.turn_over)
		GameRules.apply(GamePreset.FIVE, _dice([1, 2, 2, 4, 6]), state)
	assert_true(state.turn_over)


# --- Property Dice -----------------------------------------------------------

func test_property_doubles_and_jail() -> void:
	var state := GameState.create()
	assert_eq(GameRules.apply(GamePreset.PROPERTY, _dice([3, 3]), state)[0].title, "INSIGHT_DOUBLES_AGAIN")
	assert_false(state.turn_over)
	GameRules.apply(GamePreset.PROPERTY, _dice([1, 1]), state)
	assert_eq(GameRules.apply(GamePreset.PROPERTY, _dice([6, 6]), state)[0].title, "INSIGHT_JAIL")
	assert_true(state.turn_over)


func test_property_streak_breaks() -> void:
	var state := GameState.create()
	GameRules.apply(GamePreset.PROPERTY, _dice([3, 3]), state)
	GameRules.apply(GamePreset.PROPERTY, _dice([3, 4]), state)
	assert_eq(state.doubles_streak, 0)
	assert_true(state.turn_over)


# --- Settlers Dice -----------------------------------------------------------

func test_settlers_counts_and_robber() -> void:
	var state := GameState.create()
	GameRules.apply(GamePreset.SETTLERS, _dice([2, 4]), state)
	var insight := GameRules.apply(GamePreset.SETTLERS, _dice([3, 3]), state)[0]
	assert_eq(insight.detail_args, {"count": 2, "rolls": 2})
	assert_eq(GameRules.apply(GamePreset.SETTLERS, _dice([3, 4]), state)[0].title, "INSIGHT_ROBBER")
	assert_eq(state.totals, {6: 2, 7: 1} as Dictionary[int, int])


func test_game_state_survives_json() -> void:
	var state := GameState.create()
	GameRules.apply(GamePreset.SETTLERS, _dice([2, 4]), state)
	var copy := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	assert_eq(copy.totals, state.totals)
	assert_eq(copy.game_id, state.game_id)


# --- Free rolls --------------------------------------------------------------

func test_free_roll_insights() -> void:
	var state := GameState.create()
	assert_eq(GameRules.apply("", _dice([20], 20), state)[0].title, "INSIGHT_NAT20")
	assert_eq(GameRules.apply("", _dice([1], 20), state)[0].title, "INSIGHT_NAT1")
	assert_eq(GameRules.apply("", _dice([4, 4]), state)[0].title, "INSIGHT_DOUBLES")
	assert_eq(GameRules.apply("", _dice([4, 4, 4]), state)[0].title, "INSIGHT_ALL_SAME")
	assert_eq(GameRules.apply("", _dice([4, 5]), state), [] as Array[Insight])


# --- Shaking -----------------------------------------------------------------

## Feeds a movement (in g, as a function of time) and returns [starts, time of the first start, still shaking].
func _shake(movement: Callable, seconds: float, unit := 9.81, sensor := true, down := Vector3(0, -0.8, -0.6)) -> Array:
	var detector := ShakeDetector.new()
	var starts := 0
	var first := -1.0
	for i in int((seconds + 1.0) * 120.0):
		var time := i / 120.0 - 1.0 # One second of rest first.
		var moved: Vector3 = movement.call(time) if time > 0.0 else Vector3.ZERO
		detector.update((down + moved) * unit, down * unit if sensor else Vector3.ZERO, 1 / 120.0)
		if detector.started:
			starts += 1
			first = time if first < 0.0 else first
	return [starts, first, detector.shaking]


func test_shaking_starts_once_and_quickly() -> void:
	for sensor: bool in [true, false]:
		for unit: float in [1.0, 9.81]:
			for force: float in [0.9, 1.5, 3.0]:
				for speed: float in [3.0, 5.0, 7.0]:
					var result := _shake(func(t: float) -> Vector3: return Vector3(sin(TAU * speed * t), 0.2, 0) * force, 2.0, unit, sensor)
					var name := "%.1f g, %.0f per second, sensor %s" % [force, speed, sensor]
					assert_eq(result[0], 1, name)
					assert_lt(result[1], 0.5, name)
					assert_true(result[2], name)


func test_shaking_stops_and_can_start_again() -> void:
	var twice := func(t: float) -> Vector3: return Vector3(0, 0, 1.5 * sin(TAU * 4.0 * t)) if t < 1.0 or t > 1.6 and t < 2.6 else Vector3.ZERO
	var result := _shake(twice, 3.2)
	assert_eq(result[0], 2)
	assert_false(result[2])


func test_everyday_movement_is_not_shaking() -> void:
	var movements := {
		"walking": func(t: float) -> Vector3: return Vector3(0.2 * sin(TAU * t), 0.4 * sin(TAU * 2.0 * t), 0.1),
		"put down on the table": func(t: float) -> Vector3: return Vector3(0, 0, 2.5 * exp(-t * 40.0) * cos(TAU * 30.0 * t)),
		"picked up": func(t: float) -> Vector3: return Vector3(0, 0.8 * sin(TAU * t), 0.3) if t < 1.0 else Vector3.ZERO,
		"tapping the screen": func(t: float) -> Vector3: return Vector3(0, 0, 0.5 * exp(-fmod(t, 0.2) * 50.0)),
	}
	for name: String in movements:
		assert_eq(_shake(movements[name], 4.0)[0], 0, name)

