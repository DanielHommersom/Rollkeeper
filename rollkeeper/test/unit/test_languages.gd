extends GutTest
## Every language is complete, keeps its placeholders and is free of other people's trademarks.

const ONLY_IN_ENGLISH := ["PRESET_FIVE_DICE", "PRESET_PROPERTY_DICE", "PRESET_SETTLERS_DICE", "PREMIUM_BODY_PRO"]
const FORBIDDEN := ["yahtzee", "yatzy", "yatzee", "kniffel", "monopoly", "catan", "siedler", "d&d", "dungeons"]


func after_each() -> void:
	TranslationServer.set_locale("en")


func _texts(path: String, column: int) -> Dictionary:
	var result := {}
	var file := FileAccess.open(path, FileAccess.READ)
	file.get_csv_line()
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() > column:
			result[line[0]] = line[column]
	return result


func test_every_language_is_complete() -> void:
	var placeholder := RegEx.create_from_string("\\{\\w+\\}")
	var find := func(text: String) -> Array:
		var found := placeholder.search_all(text).map(func(hit: RegExMatch) -> String: return hit.get_string())
		found.sort()
		return found
	var english := _texts("res://assets/i18n/strings.csv", 1)
	for id in Languages.NAMES:
		if id == "en":
			continue
		var texts := _texts("res://assets/i18n/strings.csv", 2) if id == "nl" else _texts("res://assets/i18n/%s.csv" % id, 1)
		for key: String in english:
			if not texts.has(key) and (key in ONLY_IN_ENGLISH or key.begins_with("PRO")):
				continue
			if str(texts.get(key, "")).is_empty():
				fail_test("%s misses %s" % [id, key])
				continue
			if find.call(texts[key]) != find.call(english[key]):
				fail_test("%s changes the placeholders of %s" % [id, key])
			for word: String in FORBIDDEN:
				if str(texts[key]).to_lower().contains(word):
					fail_test("%s uses a trademark in %s" % [id, key])
	pass_test("checked")


func test_every_language_is_loaded() -> void:
	var english := TranslationServer.get_translation_object("en").get_message("CANCEL")
	for id in Languages.NAMES:
		TranslationServer.set_locale(id)
		assert_eq(Languages.current(), id)
		assert_true(id == "en" or tr("CANCEL") != english, id)
		assert_eq(tr("PRESET_FIVE_DICE"), "Five Dice", "%s falls back to English" % id)


func test_matching_the_device_language() -> void:
	var expected := {
		"en_US": "en", "nl_BE": "nl", "de_AT": "de", "pt": "pt_BR", "pt_BR": "pt_BR", "pt_PT": "pt_PT", "pt_AO": "pt_PT",
		"zh": "zh_Hans", "zh_CN": "zh_Hans", "zh-Hans_NL": "zh_Hans", "zh_Hans_HK": "zh_Hans", "zh-Hant_TW": "zh_Hant", "zh_TW": "zh_Hant",
		"zh_HK": "zh_Hant", "nb_NO": "nb", "no": "nb", "nn_NO": "nb", "iw_IL": "he", "in_ID": "id", "es_419": "es", "sw_KE": "en", "": "en",
	}
	for locale: String in expected:
		assert_eq(Languages.match_locale(locale), expected[locale], locale)


func test_dates_and_numbers() -> void:
	for entry: Array in [["en", "2026-12-05", "9.8"], ["nl", "5-12-2026", "9,8"], ["de", "5.12.2026", "9,8"], ["fr", "05/12/2026", "9,8"], ["ja", "2026/12/05", "9.8"]]:
		TranslationServer.set_locale(entry[0])
		assert_eq(Languages.date(2026, 12, 5), entry[1])
		assert_eq(Languages.decimal(9.8), entry[2])


func test_die_names() -> void:
	TranslationServer.set_locale("de")
	assert_eq(DiceSet.of({6: 2, 20: 1}).label(), "2W6 + W20")
	TranslationServer.set_locale("en")
	assert_eq(DiceSet.of({6: 2, 20: 1}).label(), "2d6 + d20")
