class_name SheetKeeper
extends RefCounted
## Unpacking the pictures of a character takes longer than a frame. A worker
## does it for the looks that can come next, and they stay in memory until
## others are expected. Several owners can expect the same look.

var _paths: Array[String] = []

func expect(looks: Array[WardrobeItem]) -> void:
	var wanted: Array[String] = []
	for look in looks:
		if not look.sheet_path.is_empty() and look.sheet_path not in wanted:
			wanted.append(look.sheet_path)
	for path in wanted:
		if path not in _paths:
			ResourceLoader.load_threaded_request(path)
	for path in _paths:
		if path in wanted:
			continue
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			# Waiting for the worker would hold the frame. The next change lets it go.
			wanted.append(path)
		else:
			# Only a request that was collected leaves the memory.
			ResourceLoader.load_threaded_get(path)
	_paths = wanted

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for path in _paths:
			ResourceLoader.load_threaded_get(path)
