extends Node
## Saves JSON in user://. Writes are atomic (temporary file, then rename) with one backup, and are
## bundled so a fast series of rolls does not hit the disk every time.

const VERSION := 1
const DELAY := 0.8

var directory := "user://"
var _pending: Dictionary[String, Callable] = {}
var _timer := Timer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_timer.one_shot = true
	_timer.wait_time = DELAY
	_timer.timeout.connect(flush)
	add_child(_timer)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE]:
		flush()


## `provider` returns the value to save; it is called at the moment of writing.
func queue(key: String, provider: Callable) -> void:
	_pending[key] = provider
	if _timer.is_stopped():
		_timer.start()


func flush() -> void:
	var pending := _pending
	_pending = {}
	for key in pending:
		write(key, pending[key].call())


func write(key: String, value: Variant) -> bool:
	var path := _path(key)
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_error("Cannot write %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return false
	var written := file.store_string(JSON.stringify({"version": VERSION, "data": value}))
	file.close()
	if not written:
		return false
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


## Returns the saved value, the backup if the file is damaged, or `fallback`.
func read(key: String, fallback: Variant) -> Variant:
	for path: String in [_path(key), _path(key) + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
			push_warning("Damaged file ignored: " + path)
			continue
		var data: Variant = json.data.get("data")
		if typeof(data) == typeof(fallback):
			return data
	return fallback


func _path(key: String) -> String:
	return directory.path_join(key + ".json")
