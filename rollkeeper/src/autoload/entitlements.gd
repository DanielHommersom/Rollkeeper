extends Node
## Decides who may use what. A rewarded ad unlocks one item for 24 hours. Pro, switched off in
## MonetizationConfig for now, unlocks everything.

signal changed

const UNLOCK_SECONDS := 24 * 60 * 60

var pro := false
## Replaceable in tests.
var pro_enabled := MonetizationConfig.PRO_ENABLED
var unlocks: Dictionary[String, int] = {}
## Replaceable in tests.
var clock := func() -> int: return int(Time.get_unix_time_from_system())
var _timer := Timer.new()


func _ready() -> void:
	restore(Storage.read("entitlements", {}))
	_timer.one_shot = true
	_timer.timeout.connect(_expire)
	add_child(_timer)
	_schedule()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_inside_tree():
		_expire()


func restore(data: Dictionary) -> void:
	pro = pro_enabled and bool(data.get("pro", false))
	unlocks.clear()
	var saved: Dictionary = data.get("unlocks", {})
	for item: String in saved:
		# An end time further away than 24 hours means the clock was changed.
		if int(saved[item]) <= clock.call() + UNLOCK_SECONDS:
			unlocks[item] = int(saved[item])


func skin_item(skin_id: String) -> String:
	return "skin:" + skin_id


func has(item: String) -> bool:
	return pro or unlocks.get(item, 0) > clock.call()


func can_use_skin(skin: DiceSkin) -> bool:
	return not skin.premium or has(skin_item(skin.id))


## The chosen skin, or the first free one when its unlock has expired.
func active_skin() -> DiceSkin:
	var skin := DiceSkin.find(Settings.value("skin"))
	return skin if can_use_skin(skin) else DiceSkin.all()[0]


func surface_item(id: String) -> String:
	return "surface:" + id


func can_use_surface(id: String) -> bool:
	return not Surface.PREMIUM.has(id) or has(surface_item(id))


## The chosen table, or "auto" when its unlock has expired.
func active_surface() -> String:
	var id: String = Settings.value("surface")
	return id if can_use_surface(id) else "auto"


func seconds_left(item: String) -> int:
	return maxi(0, unlocks.get(item, 0) - int(clock.call()))


func unlock_for_a_day(item: String) -> void:
	unlocks[item] = int(clock.call()) + UNLOCK_SECONDS
	_save()


func set_pro(value: bool) -> void:
	value = value and pro_enabled
	if pro != value:
		pro = value
		_save()


func shows_ads() -> bool:
	return not pro


func to_dict() -> Dictionary:
	return {"pro": pro, "unlocks": unlocks}


func _expire() -> void:
	var expired := unlocks.keys().filter(func(item: String) -> bool: return unlocks[item] <= clock.call())
	for item: String in expired:
		unlocks.erase(item)
	if expired.is_empty():
		_schedule()
	else:
		_save()


func _schedule() -> void:
	if not _timer.is_inside_tree():
		return
	_timer.stop()
	if not unlocks.is_empty():
		_timer.start(maxf(1.0, unlocks.values().min() - clock.call() + 1.0))


func _save() -> void:
	Storage.queue("entitlements", to_dict)
	_schedule()
	changed.emit()
