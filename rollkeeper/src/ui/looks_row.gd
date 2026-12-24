class_name LooksRow
extends HBoxContainer
## Every skin and table in one row. The table behind it is the preview. Follows choices and unlocks by itself.

var _main: Control


func _init(main: Control) -> void:
	_main = main
	add_theme_constant_override("separation", 8)
	_fill()
	Settings.changed.connect(_on_setting)
	Entitlements.changed.connect(_on_setting.bind("skin"))


func _on_setting(key: String) -> void:
	if key in ["skin", "surface"]:
		_fill.call_deferred() # A tile in this row may be the sender.


func _fill() -> void:
	UI.clear(self)
	for skin in DiceSkin.all():
		_add("skin", skin.id)
	for id in Surface.IDS:
		_add("surface", id)
	UI.pass_touches(self)


func _add(kind: String, id: String) -> void:
	var tile := LookTile.choice(_main, kind, id)
	tile.compact = true
	tile.custom_minimum_size = Vector2(74, 78)
	add_child(tile)
