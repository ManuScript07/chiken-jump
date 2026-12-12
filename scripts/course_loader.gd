class_name CourseLoader
extends RefCounted

## One in-flight load. Only the latest selection owns a callback. Godot
## still needs load_threaded_get for cancelled requests to release them.
var _active := ""
var _wanted := ""
var _receive: Callable

func request(path: String, receive: Callable) -> void:
	_wanted = path
	_receive = receive
	if _active.is_empty():
		_start()

func cancel() -> void:
	_wanted = ""
	_receive = Callable()

func _start() -> void:
	if not ResourceLoader.exists(_wanted) or ResourceLoader.load_threaded_request(_wanted) != OK:
		_deliver(null)
		return
	_active = _wanted

func poll() -> void:
	if _active.is_empty():
		return
	var status := ResourceLoader.load_threaded_get_status(_active)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var path := _active
	_active = ""
	var resource := ResourceLoader.load_threaded_get(path)
	if path == _wanted:
		_deliver(resource)
	elif not _wanted.is_empty():
		_start()

func _deliver(resource: Resource) -> void:
	var receive := _receive
	cancel()
	if receive.is_valid():
		receive.call(resource)

func shutdown() -> void:
	cancel()
	if not _active.is_empty():
		ResourceLoader.load_threaded_get(_active)
		_active = ""
