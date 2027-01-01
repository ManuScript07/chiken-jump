class_name FrontRoom
extends Control

const INTERRUPTED_SPEED := 2.35
const BURST_SPEED := 1.95
const RATE_CHANGE := 12.0

var room := DiskDiorama.new()
var pilot: ShowcasePilot
var slide: Tween
var _rate := 1.0
var _target_rate := 1.0
var _returning := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(room)

func set_showcase(active: bool) -> void:
	if active:
		pilot = ShowcasePilot.new()
		add_child(pilot)
		pilot.mount(room)
	elif pilot != null:
		pilot.detach()
		pilot = null

func set_covered(covered: bool) -> void:
	room.set_simulation_paused(covered)
	visible = not covered
	process_mode = Node.PROCESS_MODE_DISABLED if covered else Node.PROCESS_MODE_INHERIT

func show_modes(installation: PackedScene) -> void:
	set_showcase(false)
	if not room.installation or room.installation.scene_file_path != installation.resource_path:
		room.show_installation(installation)
	room.rotor.show()
	room.rotor.position.x = LevelDesign.RIG_CENTER.x
	set_covered(false)

func advance_intro(beats: float, beats_per_phrase: int) -> void:
	pilot.beats = beats
	pilot.beats_per_phrase = beats_per_phrase

func advance_preview(delta: float) -> void:
	if is_sliding() and _rate != _target_rate:
		_rate = move_toward(_rate, _target_rate, RATE_CHANGE * delta)
		slide.set_speed_scale(_rate)
	room.set_angle(room.rotor.rotation.y + delta * 0.18)
	if room.part_motion != null:
		room.part_motion.preview(delta)

## Finish the paired rotors together so the incoming shadows and mirrors
## keep the same lifetime as their meshes, even on a quick reversal.
func redirect(path: String) -> bool:
	if not is_sliding():
		return false
	if room.floor_reflection.extra_plain_disk and room.installation.scene_file_path == path:
		if not _returning:
			slide.kill()
			slide = room.return_installation(_rate)
			_returning = true
			_rate = 1.0
			_target_rate = 1.0
		return true
	_target_rate = INTERRUPTED_SPEED
	return false

func switch_installation(scene: PackedScene, direction: int, fast := false) -> void:
	_returning = false
	slide = room.slide_installation(scene, direction)
	_rate = BURST_SPEED if fast else 1.0
	_target_rate = _rate
	slide.set_speed_scale(_rate)

func is_sliding() -> bool:
	return slide != null and slide.is_running()
