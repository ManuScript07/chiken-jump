class_name BrowserTab
extends RefCounted
## What only the build for browsers needs.

## The page forgets a callback that nobody holds.
var _visibility: JavaScriptObject

## The wardrobe owns the bounded window of sheets on every platform.
func _init() -> void:
	for theme: MusicTheme in [MusicPlayer.MAIN, MusicPlayer.HARD]:
		AudioServer.register_stream_as_sample(theme.stream)
	_visibility = JavaScriptBridge.create_callback(_follow_visibility)
	JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _visibility)

func close() -> void:
	if _visibility:
		JavaScriptBridge.get_interface("document").removeEventListener("visibilitychange", _visibility)
		_visibility = null

## The music would play on behind another tab.
func _follow_visibility(_event: Array) -> void:
	AudioServer.set_bus_mute(0, JavaScriptBridge.get_interface("document").hidden)
