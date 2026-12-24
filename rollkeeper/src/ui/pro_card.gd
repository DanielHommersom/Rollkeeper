class_name ProCard
extends PanelContainer
## Rollkeeper Pro: buy and restore.


func _init() -> void:
	add_child(_content())


static func _content() -> Control:
	var box := UI.column(10)
	var head := UI.row()
	head.add_child(Glyph.make("star", 22, "brass"))
	head.add_child(UI.label(String(TranslationServer.translate("PRO")), "Number", true))
	box.add_child(head)
	box.add_child(UI.label(String(TranslationServer.translate("PRO_ACTIVE" if Entitlements.pro else "PRO_DESC")), "Muted", true))
	if not Entitlements.pro:
		box.add_child(buy_button())
		var restore := UI.button(String(TranslationServer.translate("PRO_RESTORE")), Purchases.restore, "Ghost")
		restore.disabled = Purchases.busy
		box.add_child(restore)
	return box


static func buy_button() -> Button:
	var text := String(TranslationServer.translate("PRO_BUY_NO_PRICE"))
	if Purchases.price:
		text = String(TranslationServer.translate("PRO_BUY")).format({"price": Purchases.price})
	var button := UI.button(text, Purchases.buy, "Primary")
	button.custom_minimum_size.y = 50
	button.disabled = Purchases.busy
	return button
