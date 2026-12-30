@tool
extends EditorPlugin
## Android refuses to back up more than 25 MB, and Godot keeps its shader cache
## next to the saves. This adds the rules from library/ to every Android build.

var _export := BackupExport.new()

func _enter_tree() -> void:
	add_export_plugin(_export)

func _exit_tree() -> void:
	remove_export_plugin(_export)

class BackupExport extends EditorExportPlugin:
	const SOURCE := "res://addons/android_backup/library/"
	const LIBRARY := "res://.godot/android_backup.aar"
	const FILES: PackedStringArray = [
		"AndroidManifest.xml",
		"res/xml/backup_rules.xml",
		"res/xml/data_extraction_rules.xml",
	]

	func _get_name() -> String:
		return "AndroidBackupRules"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		var packer := ZIPPacker.new()
		if packer.open(LIBRARY) != OK:
			push_error("Cannot write the Android backup rules: " + LIBRARY)
			return []
		for file: String in FILES:
			_add(packer, file, FileAccess.get_file_as_bytes(SOURCE + file))
		# The archive format requires both entries even without code.
		_add(packer, "R.txt", PackedByteArray())
		var empty_jar := "PK".to_ascii_buffer() + PackedByteArray([5, 6])
		empty_jar.resize(22)
		_add(packer, "classes.jar", empty_jar)
		packer.close()
		return [LIBRARY]

	func _add(packer: ZIPPacker, path: String, data: PackedByteArray) -> void:
		packer.start_file(path)
		packer.write_file(data)
		packer.close_file()
