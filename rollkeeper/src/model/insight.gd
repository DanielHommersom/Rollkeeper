class_name Insight
extends RefCounted
## What a roll means in the game. Holds translation keys, never finished sentences.

enum Tone { NEUTRAL, GOOD, BAD, GREAT }

var title := ""
var title_args := {}
var detail := ""
var detail_args := {}
var tone := Tone.NEUTRAL


static func create(p_title: String, p_title_args := {}, p_detail := "", p_detail_args := {}, p_tone := Tone.NEUTRAL) -> Insight:
	var result := Insight.new()
	result.title = p_title
	result.title_args = p_title_args
	result.detail = p_detail
	result.detail_args = p_detail_args
	result.tone = p_tone
	return result


func title_text() -> String:
	return _render(title, title_args)


func detail_text() -> String:
	return "" if detail.is_empty() else _render(detail, detail_args)


## Arguments that are arrays of [key, points] become "Full house 25 · Small straight 30".
static func _render(key: String, args: Dictionary) -> String:
	var values := {}
	for name in args:
		var arg: Variant = args[name]
		if arg is Array:
			var parts := PackedStringArray()
			for item: Array in arg:
				parts.append("%s %d" % [TranslationServer.translate(item[0]), int(item[1])])
			values[name] = " · ".join(parts)
		elif arg is float:
			values[name] = str(int(arg))
		else:
			values[name] = str(arg)
	return String(TranslationServer.translate(key)).format(values)


func to_dict() -> Dictionary:
	return {"t": title, "ta": title_args, "d": detail, "da": detail_args, "tone": tone}


static func from_dict(data: Dictionary) -> Insight:
	return create(str(data.get("t", "")), data.get("ta", {}), str(data.get("d", "")), data.get("da", {}), int(data.get("tone", 0)))
