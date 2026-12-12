class_name PickerPreview
extends RefCounted

signal failed
var _direction := 1
var _target := ""
var _scene: PackedScene
var _pending := false

func select(front: FrontRoom, loader: CourseLoader, path: String, direction: int) -> void:
	if not front.is_sliding() and _visible_path(front) == path:
		return
	_direction = direction
	_target = path
	_pending = true
	if not path.is_empty():
		loader.request(_target, _loaded)

func _loaded(resource: Resource) -> void:
	_scene = resource as PackedScene
	if not _scene or _scene.resource_path != _target:
		_target = ""
		failed.emit()

func advance(front: FrontRoom) -> void:
	if not _pending or front.is_sliding() or (not _target.is_empty() and not _scene):
		return
	_pending = false
	if _visible_path(front) != _target:
		front.switch_installation(_scene, _direction)
	_scene = null

func _visible_path(front: FrontRoom) -> String:
	return front.room.installation.scene_file_path if front.room.rotor.visible else ""

func ready(front: FrontRoom, card: CourseCard) -> bool:
	return not _pending and not front.is_sliding() and _visible_path(front) == card.preview_path

func clear() -> void:
	_pending = false
	_scene = null
