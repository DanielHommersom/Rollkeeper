extends Node
## Rollkeeper Pro: one-time purchase and restore. The App Store is the source of truth;
## Entitlements remembers the answer for when there is no connection.

signal changed
## A translation key to show to the player.
signal message(key: String)

var price := ""
var busy := false


func _ready() -> void:
	if not MonetizationConfig.PRO_ENABLED:
		return
	Native.event.connect(handle)
	Native.send("start", MonetizationConfig.PRO_PRODUCT)


func buy() -> void:
	_request("buy")


func restore() -> void:
	_request("restore")


func _request(command: String) -> void:
	if busy:
		return
	if not Native.available():
		message.emit("PRO_UNAVAILABLE")
		return
	busy = true
	changed.emit()
	Native.send(command)


func handle(data: Dictionary) -> void:
	match data.get("event"):
		"product":
			price = str(data.get("price", ""))
			changed.emit()
		"ownership":
			Entitlements.set_pro(bool(data.get("owned", false)))
		"purchase":
			_finish({"unavailable": "PRO_UNAVAILABLE", "failed": "PRO_FAILED", "pending": "PRO_PENDING", "success": "PRO_ACTIVE"}.get(data.get("result"), ""))
		"restore":
			_finish({"success": "PRO_RESTORED", "nothing": "PRO_NOTHING", "failed": "PRO_UNAVAILABLE"}.get(data.get("result"), ""))


func _finish(key: String) -> void:
	busy = false
	changed.emit()
	if key:
		message.emit(key)
