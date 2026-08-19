@tool
extends EditorPlugin


class NaoyunBciAndroidExportPlugin:
	extends EditorExportPlugin

	func _get_name() -> String:
		return "NaoyunBciAndroid"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(
		_platform: EditorExportPlatform,
		debug: bool
	) -> PackedStringArray:
		if debug:
			return PackedStringArray([
				"naoyun_bci/bin/debug/NaoyunBci.debug.aar",
			])
		return PackedStringArray([
			"naoyun_bci/bin/release/NaoyunBci.release.aar",
		])


var _android_export_plugin: EditorExportPlugin


func _enter_tree() -> void:
	_android_export_plugin = NaoyunBciAndroidExportPlugin.new()
	add_export_plugin(_android_export_plugin)


func _exit_tree() -> void:
	if _android_export_plugin == null:
		return
	remove_export_plugin(_android_export_plugin)
	_android_export_plugin = null
