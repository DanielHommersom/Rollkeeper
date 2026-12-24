extends GutTest
## Real physics throws, without a screen.


func _table() -> DiceTable:
	var table: DiceTable = add_child_autofree(DiceTable.new())
	table.set_look(DiceSkin.all()[0], "felt", true, ThemeDB.fallback_font, Color.GOLD)
	table.set_visible_area(Vector2(390, 844), 140, 250)
	return table


func _check(table: DiceTable, kinds: Array[int]) -> void:
	var physical := RollPlan.physical(kinds)
	var faces := await table.roll(physical, {}, Vector2.ZERO, false)
	assert_eq(faces.size(), physical.size())
	for item in physical:
		var die := table.dice[item.id]
		assert_false(die.is_crooked(), "%s lies flat" % item.id)
		assert_eq(die.reading().face, faces[item.id])
		assert_true(table.region.grow(0.2).has_point(Vector2(die.global_position.x, die.global_position.z)), "on the visible table")
	await wait_physics_frames(2)


func test_one_of_each() -> void:
	await _check(_table(), [4, 6, 8, 10, 12, 20, 100, 2])


func test_forty_dice() -> void:
	var kinds: Array[int] = []
	for i in 40:
		kinds.append([4, 6, 8, 10, 12, 20, 2][i % 7])
	await _check(_table(), kinds)


func test_held_die_does_not_move() -> void:
	var table := _table()
	var kinds: Array[int] = [6, 6, 6, 6, 6]
	var physical := RollPlan.physical(kinds)
	var first := await table.roll(physical, {}, Vector2.ZERO, false)
	table.set_held(["2"] as Array[String])
	var before := table.dice["2"].global_transform
	var second := await table.roll(physical, {"2": first["2"]}, Vector2(0, -1500), false)
	assert_eq(second["2"], first["2"])
	assert_true(table.dice["2"].global_transform.is_equal_approx(before))
	await wait_physics_frames(2)


func test_quick_mode_shows_the_result() -> void:
	var table := _table()
	var kinds: Array[int] = [4, 6, 20, 100, 2]
	var physical := RollPlan.physical(kinds)
	var faces := await table.roll(physical, {}, Vector2.ZERO, true)
	for item in physical:
		assert_eq(table.dice[item.id].reading().face, faces[item.id])


func test_shaken_dice_follow_the_phone_until_it_stops() -> void:
	var table := _table()
	var kinds: Array[int] = [4, 6, 8, 10, 12, 20, 2, 6]
	var physical := RollPlan.physical(kinds)
	table.preview(physical)
	var held := table.dice["7"]
	table.set_held(["7"] as Array[String])
	var before := held.global_transform
	var bodies := table.dice.duplicate()
	var result := []
	var run := func() -> void: result.append(await table.roll(physical, {"7": 5}, Vector2.ZERO, false, true))
	run.call()
	assert_eq(table.dice, bodies, "the dice on the table are used, not new ones")
	for i in 300:
		var swing := sin(TAU * 4.0 * i / 120.0)
		table.stir(true, Vector3(2.0 * swing, 0.4 * swing, 0.3), 2.0 if i % 15 == 0 else 0.0)
		await wait_physics_frames(1)
		for die: DieBody in table.dice.values():
			if not table.region.grow(1.0).has_point(Vector2(die.global_position.x, die.global_position.z)) or die.global_position.y < 0.0:
				fail_test("%s left the table" % die.die_id)
				return
	assert_true(result.is_empty(), "no result while shaking")
	table.stir(false)
	for i in 1200:
		if not result.is_empty():
			break
		await wait_physics_frames(1)
	assert_eq(result.size(), 1, "comes to rest afterwards")
	for die: DieBody in table.dice.values():
		assert_false(die.is_crooked(), die.die_id)
		assert_eq(die.reading().face, result[0][die.die_id])
	assert_true(held.global_transform.is_equal_approx(before), "a held die stays put")
	await wait_physics_frames(2)
