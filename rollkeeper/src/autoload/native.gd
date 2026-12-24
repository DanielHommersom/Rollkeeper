extends Node
## Bridge to the Swift module in native/ (App Store purchases and the tracking question).

signal event(data: Dictionary)

var _bridge: Object
var _timer := Timer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_name() == "iOS" and ClassDB.class_exists(&"RollkeeperNative"):
		_bridge = ClassDB.instantiate(&"RollkeeperNative")
	_timer.wait_time = 0.2
	_timer.timeout.connect(_poll)
	add_child(_timer)
	if _bridge:
		_timer.start()


func available() -> bool:
	return _bridge != null


func send(command: String, argument := "") -> void:
	if _bridge:
		_bridge.call(&"send", command, argument)


func _poll() -> void:
	while true:
		var text: String = _bridge.call(&"poll")
		if text.is_empty():
			return
		var data: Variant = JSON.parse_string(text)
		if data is Dictionary:
			event.emit(data)


func _exit_tree() -> void:
	if _bridge:
		_bridge.free()
		_bridge = null
