class_name BrowserTab
extends RefCounted
## What only the build for browsers needs.

## The page forgets a callback that nobody holds.
var _visibility: JavaScriptObject
var _copied: JavaScriptObject
var _refused: JavaScriptObject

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

## Calls back with the row that tells the player where the text is. A browser can
## refuse the clipboard, and a page without encryption has none.
func copy(text: String, done: Callable) -> void:
	_copied = JavaScriptBridge.create_callback(func(_nothing: Array) -> void: done.call(&"JOURNAL_COPIED"))
	_refused = JavaScriptBridge.create_callback(func(_reason: Array) -> void: _download(text, done))
	var clipboard: JavaScriptObject = JavaScriptBridge.get_interface("navigator").clipboard
	if clipboard:
		clipboard.writeText(text).then(_copied, _refused)
	else:
		_download(text, done)

func _download(text: String, done: Callable) -> void:
	JavaScriptBridge.download_buffer(text.to_utf8_buffer(), "chiken-jump.txt", "text/plain")
	done.call(&"JOURNAL_SAVED")

## The music would play on behind another tab.
func _follow_visibility(_event: Array) -> void:
	AudioServer.set_bus_mute(0, JavaScriptBridge.get_interface("document").hidden)
