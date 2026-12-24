class_name LanguageSheet
extends RefCounted
## Every language by its own name, so you can always find your way back.


static func show_in(main: Control) -> void:
	var sheet := Sheet.open(main.overlay(), main.tr("LANGUAGE"))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = main.size.y * 0.6
	var list := UI.column(4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	sheet.body.add_child(scroll)
	var current: String = Settings.value("language")
	for id: String in ["system"] + Languages.NAMES.keys():
		var title: String = main.tr("THEME_SYSTEM") if id == "system" else Languages.NAMES[id]
		var button := UI.button(title, func() -> void:
			Feedback.tick()
			sheet.close()
			Settings.put.call_deferred("language", id), "Primary" if id == current else "Ghost")
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.custom_minimum_size.y = 46
		if id == current:
			scroll.ready.connect(func() -> void: scroll.ensure_control_visible.call_deferred(button))
		list.add_child(button)
	UI.pass_touches(list)
