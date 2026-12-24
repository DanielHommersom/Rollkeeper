class_name SettingsScreen
extends ScrollPage


func title_key() -> String:
	return "TAB_SETTINGS"


func build() -> void:
	if MonetizationConfig.PRO_ENABLED:
		content.add_child(ProCard.new())
	section("SETTINGS_ROLLING")
	_group([["quick_mode", "QUICK_MODE", "QUICK_MODE_DESC"], ["swipe", "SWIPE"], ["shake", "SHAKE"], ["auto_advance", "AUTO_ADVANCE"]])
	section("SETTINGS_LOOK")
	var look := _card()
	look.add_child(_choice("THEME", "appearance", [["system", tr("THEME_SYSTEM")], ["light", tr("THEME_LIGHT")], ["dark", tr("THEME_DARK")]]))
	look.add_child(HSeparator.new())
	look.add_child(_language())
	look.add_child(HSeparator.new())
	look.add_child(_switch("pips", "PIPS"))
	section("SETTINGS_FEEL")
	_group([["sound", "SOUND"], ["haptics", "HAPTICS"], ["keep_awake", "KEEP_AWAKE"]])
	_privacy()
	var version := UI.label("Rollkeeper %s" % ProjectSettings.get_setting("application/config/version"), "Small")
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(version)


func _ready() -> void:
	super()
	Purchases.changed.connect(refresh)
	Ads.privacy_changed.connect(refresh)


## People who chose in the consent form must be able to change their mind.
func _privacy() -> void:
	if not Ads.needs_privacy_button():
		return
	section("SETTINGS_PRIVACY")
	_card().add_child(UI.button(tr("PRIVACY_OPTIONS"), Ads.show_privacy_options))


func _card() -> VBoxContainer:
	var card := PanelContainer.new()
	var box := UI.column(8)
	card.add_child(box)
	content.add_child(card)
	return box


func _group(rows: Array) -> void:
	var box := _card()
	for i in rows.size():
		if i > 0:
			box.add_child(HSeparator.new())
		box.add_child(_switch(rows[i][0], rows[i][1], rows[i][2] if rows[i].size() > 2 else ""))


func _language() -> Control:
	var row := UI.row()
	row.add_child(UI.label(tr("LANGUAGE"), "", true))
	var current: String = Settings.value("language")
	var button := UI.button(Languages.NAMES[Languages.current()] if current == "system" else Languages.NAMES[current],
		func() -> void: LanguageSheet.show_in(main))
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	row.add_child(button)
	return row


func _switch(setting: String, title: String, description := "") -> Control:
	var row := UI.row()
	var texts := UI.column(1)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_child(UI.label(tr(title), "", true))
	if description:
		texts.add_child(UI.label(tr(description), "Small", true))
	row.add_child(texts)
	row.add_child(SwitchControl.make(Settings.value(setting), func(on: bool) -> void: Settings.put(setting, on), tr(title)))
	return row


func _choice(title: String, setting: String, options: Array) -> Control:
	var box := UI.column(8)
	box.add_child(UI.label(tr(title)))
	box.add_child(Segmented.make(options, Settings.value(setting), func(id: String) -> void: Settings.put.call_deferred(setting, id)))
	return box
