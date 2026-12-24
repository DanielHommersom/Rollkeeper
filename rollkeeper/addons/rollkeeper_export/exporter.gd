@tool
extends EditorExportPlugin
## Godot makes a folder per language but only translates its own permission texts. This adds the tracking question
## in every language and gives the folders the names Apple uses (pt-BR instead of pt_BR).

const KEY := "NSUserTrackingUsageDescription"
const TEXT_KEY := "TRACKING_REASON"

var _project := ""


func _get_name() -> String:
	return "RollkeeperExport"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformIOS


func _export_begin(features: PackedStringArray, _is_debug: bool, path: String, _flags: int) -> void:
	_project = path.get_basename() if features.has("ios") else ""
	if _project.is_relative_path() and _project:
		_project = ProjectSettings.globalize_path("res://").path_join(_project)


func _export_end() -> void:
	if not _project:
		return
	for locale in DirAccess.get_directories_at(_project):
		if locale.get_extension() == "lproj" and locale.get_basename() != "en":
			_add_question(locale.get_basename())
	_use_apple_names()


func _add_question(locale: String) -> void:
	var text := _question(locale)
	var file := FileAccess.open(_project.path_join(locale + ".lproj/InfoPlist.strings"), FileAccess.READ_WRITE)
	if text.is_empty() or file == null:
		push_warning("Rollkeeper: no tracking question for " + locale)
		return
	if not file.get_as_text().contains(KEY):
		file.seek_end()
		file.store_string("\n%s = \"%s\";\n" % [KEY, text.c_escape()])


func _question(locale: String) -> String:
	var own_file := "res://assets/i18n/%s.csv" % locale
	var file := FileAccess.open(own_file if FileAccess.file_exists(own_file) else "res://assets/i18n/strings.csv", FileAccess.READ)
	var column := file.get_csv_line().find(locale)
	while column > 0 and not file.eof_reached():
		var line := file.get_csv_line()
		if line[0] == TEXT_KEY and line.size() > column:
			return line[column]
	return ""


func _use_apple_names() -> void:
	var xcode := _project + ".xcodeproj/project.pbxproj"
	var text := FileAccess.get_file_as_string(xcode)
	for folder in DirAccess.get_directories_at(_project):
		if folder.get_extension() != "lproj" or not folder.contains("_"):
			continue
		var renamed := folder.replace("_", "-")
		var target := _project.path_join(renamed)
		if DirAccess.dir_exists_absolute(target):
			for old in DirAccess.get_files_at(target):
				DirAccess.remove_absolute(target.path_join(old))
			DirAccess.remove_absolute(target)
		DirAccess.rename_absolute(_project.path_join(folder), target)
		text = text.replace(folder, renamed).replace("name = %s;" % folder.get_basename(), "name = \"%s\";" % renamed.get_basename())
		text = text.replace("path = %s/InfoPlist.strings;" % renamed, "path = \"%s/InfoPlist.strings\";" % renamed)
	var file := FileAccess.open(xcode, FileAccess.WRITE)
	if text and file:
		file.store_string(text)
