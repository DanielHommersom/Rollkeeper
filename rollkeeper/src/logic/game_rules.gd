class_name GameRules
extends RefCounted
## The rules that make the app understand a roll. Pure logic: no nodes, no texts (only translation keys).

const ROLLS_PER_TURN := 3
const JAIL_STREAK := 3
const ROBBER := 7


static func allows_hold(preset: String) -> bool:
	return preset.is_empty() or preset == GamePreset.FIVE


## Processes a roll: updates the state (including `turn_over`) and returns what it means.
static func apply(preset: String, dice: Array[DieResult], state: GameState) -> Array[Insight]:
	state.rolls += 1
	state.roll_in_turn += 1
	var values: Array[int] = []
	for die in dice:
		values.append(die.value)
	match preset:
		GamePreset.FIVE:
			return _five_dice(values, state)
		GamePreset.PROPERTY:
			return _property_dice(values, state)
		GamePreset.SETTLERS:
			return _settlers_dice(values, state)
	state.turn_over = true
	return _free_roll(dice)


static func _free_roll(dice: Array[DieResult]) -> Array[Insight]:
	var result: Array[Insight] = []
	var twenties := dice.filter(func(die: DieResult) -> bool: return die.sides == 20)
	if twenties.any(func(die: DieResult) -> bool: return die.value == 20):
		result.append(Insight.create("INSIGHT_NAT20", {}, "INSIGHT_NAT20_DETAIL", {}, Insight.Tone.GREAT))
	elif twenties.any(func(die: DieResult) -> bool: return die.value == 1):
		result.append(Insight.create("INSIGHT_NAT1", {}, "INSIGHT_NAT1_DETAIL", {}, Insight.Tone.BAD))
	if dice.size() >= 2 and dice[0].sides != DieKind.COIN:
		var first := dice[0]
		if dice.all(func(die: DieResult) -> bool: return die.sides == first.sides and die.value == first.value):
			if dice.size() == 2:
				result.append(Insight.create("INSIGHT_DOUBLES", {}, "INSIGHT_DOUBLES_DETAIL", {"value": first.value}, Insight.Tone.GOOD))
			else:
				result.append(Insight.create("INSIGHT_ALL_SAME", {"value": first.value}, "", {}, Insight.Tone.GREAT))
	return result


# --- Five Dice ---------------------------------------------------------------

## All thirteen categories as [translation key, points], upper section first.
static func five_dice_scores(values: Array[int]) -> Array[Array]:
	var scores: Array[Array] = []
	if values.size() != 5:
		return scores
	var counts := PackedInt32Array([0, 0, 0, 0, 0, 0, 0])
	var sum := 0
	for value in values:
		counts[value] += 1
		sum += value
	var highest := 0
	var run := 0
	var longest_run := 0
	for face in range(1, 7):
		highest = maxi(highest, counts[face])
		run = run + 1 if counts[face] > 0 else 0
		longest_run = maxi(longest_run, run)
		scores.append(["SCORE_%d" % face, counts[face] * face])
	scores.append(["SCORE_THREE_KIND", sum if highest >= 3 else 0])
	scores.append(["SCORE_FOUR_KIND", sum if highest >= 4 else 0])
	scores.append(["SCORE_FULL_HOUSE", 25 if counts.has(3) and counts.has(2) else 0])
	scores.append(["SCORE_SMALL_STRAIGHT", 30 if longest_run >= 4 else 0])
	scores.append(["SCORE_LARGE_STRAIGHT", 40 if longest_run >= 5 else 0])
	scores.append(["SCORE_FIVE_KIND", 50 if highest == 5 else 0])
	scores.append(["SCORE_CHANCE", sum])
	return scores


## The best categories, highest first. An upper category only counts from three of that number.
static func five_dice_tips(values: Array[int], limit := 3) -> Array[Array]:
	var scores := five_dice_scores(values)
	var tips: Array[Array] = []
	for i in scores.size() - 1:
		if scores[i][1] > 0 and (i >= 6 or values.count(i + 1) >= 3):
			tips.append([scores[i][0], scores[i][1], i])
	# The order of the score list breaks ties, so special categories win from plain ones.
	tips.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2] if a[1] == b[1] else a[1] > b[1])
	var result: Array[Array] = []
	for tip in tips.slice(0, limit):
		result.append([tip[0], tip[1]])
	if result.is_empty() and not scores.is_empty():
		result.append(scores[-1])
	return result


static func _five_dice(values: Array[int], state: GameState) -> Array[Insight]:
	state.turn_over = state.roll_in_turn >= ROLLS_PER_TURN
	var result: Array[Insight] = []
	var tips := five_dice_tips(values)
	if values.count(values[0]) == values.size():
		result.append(Insight.create("INSIGHT_FIVE_KIND", {}, "INSIGHT_FIVE_KIND_DETAIL", {}, Insight.Tone.GREAT))
	else:
		var tone := Insight.Tone.GOOD if int(tips[0][1]) >= 25 else Insight.Tone.NEUTRAL
		result.append(Insight.create("INSIGHT_BEST", {"best": tips.slice(0, 1)},
			"INSIGHT_ALSO" if tips.size() > 1 else "", {"tips": tips.slice(1)} if tips.size() > 1 else {}, tone))
	return result


# --- Property Dice -----------------------------------------------------------

static func _property_dice(values: Array[int], state: GameState) -> Array[Insight]:
	var total := values[0] + values[1]
	if values[0] != values[1]:
		state.doubles_streak = 0
		state.turn_over = true
		return [Insight.create("INSIGHT_MOVE", {"total": total})]
	state.doubles_streak += 1
	if state.doubles_streak >= JAIL_STREAK:
		state.turn_over = true
		return [Insight.create("INSIGHT_JAIL", {}, "INSIGHT_JAIL_DETAIL", {}, Insight.Tone.BAD)]
	state.turn_over = false
	return [Insight.create("INSIGHT_DOUBLES_AGAIN", {"total": total}, "INSIGHT_DOUBLES_STREAK",
		{"streak": state.doubles_streak}, Insight.Tone.GOOD)]


# --- Settlers Dice -----------------------------------------------------------

static func _settlers_dice(values: Array[int], state: GameState) -> Array[Insight]:
	var total := values[0] + values[1]
	state.totals[total] = state.totals.get(total, 0) + 1
	state.turn_over = true
	if total == ROBBER:
		return [Insight.create("INSIGHT_ROBBER", {}, "INSIGHT_ROBBER_DETAIL", {}, Insight.Tone.BAD)]
	return [Insight.create("INSIGHT_PRODUCE", {"total": total}, "INSIGHT_PRODUCE_DETAIL",
		{"count": state.totals[total], "rolls": state.rolls}, Insight.Tone.GOOD if total in [6, 8] else Insight.Tone.NEUTRAL)]
