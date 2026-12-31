class_name BrowserTab
extends RefCounted
## What only the build for browsers needs.

## Kept for good. A browser has no worker that could load them again unnoticed.
var _sheets: Array[Resource] = []
## The page forgets a callback that nobody holds.
var _visibility: JavaScriptObject

## Unpacks behind the loading screen what would hold many frames later: the
## music and the pictures of the characters.
func _init() -> void:
	for theme: MusicTheme in [MusicPlayer.MAIN, MusicPlayer.HARD]:
		AudioServer.register_stream_as_sample(theme.stream)
	for look in PlayerOptions.WARDROBE.of_kind(WardrobeItem.Kind.LOOK):
		if not look.sheet_path.is_empty():
			_sheets.append(load(look.sheet_path))
	_visibility = JavaScriptBridge.create_callback(_follow_visibility)
	JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _visibility)

## The music would play on behind another tab.
func _follow_visibility(_event: Array) -> void:
	AudioServer.set_bus_mute(0, JavaScriptBridge.get_interface("document").hidden)
