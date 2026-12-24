class_name PremiumSheet
extends RefCounted
## Shown for a locked skin or table: watch an ad for 24 hours (or buy Pro, when enabled).


## `kind` is "skin" or "surface": the setting, and the first part of the unlock and of the text key.
static func show_in(main: Control, kind: String, id: String) -> void:
	var item := kind + ":" + id
	var title := main.tr("%s_%s" % [kind.to_upper(), id.to_upper()])
	var sheet := Sheet.open(main.overlay(), main.tr("PREMIUM_TITLE").format({"name": title}))
	sheet.body.add_child(UI.label(main.tr("PREMIUM_BODY_PRO" if MonetizationConfig.PRO_ENABLED else "PREMIUM_BODY"), "Muted", true))
	var watch := UI.button(main.tr("PREMIUM_WATCH"), Callable(), "" if MonetizationConfig.PRO_ENABLED else "Primary")
	watch.pressed.connect(func() -> void:
		watch.disabled = true
		var ready := await Ads.prepare_rewarded()
		if not is_instance_valid(sheet) or sheet.is_queued_for_deletion():
			return # Closed while waiting.
		watch.disabled = false
		var shown := ready and Ads.show_rewarded(func() -> void:
			Entitlements.unlock_for_a_day(item)
			Settings.put(kind, id)
			main.call("toast", main.tr("PREMIUM_UNLOCKED").format({"name": title})))
		if shown:
			sheet.close()
		else:
			main.call("toast", main.tr("PREMIUM_NO_AD")))
	watch.custom_minimum_size.y = 50
	sheet.body.add_child(watch)
	if MonetizationConfig.PRO_ENABLED:
		sheet.body.add_child(ProCard.buy_button())
	# Closes by itself as soon as it is available, also through a purchase or restore.
	var check := func() -> void:
		if Entitlements.has(item):
			sheet.close()
	Entitlements.changed.connect(check)
	sheet.closed.connect(Ads.forget_reward)
	sheet.closed.connect(func() -> void: Entitlements.changed.disconnect(check))
