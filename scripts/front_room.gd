class_name FrontRoom
extends Control

const CUES := preload("res://assets/audio/main_theme_cues.tres")
const TAKEOFF := Vector2(102, 585)
var room := DiskDiorama.new()
var avatar := SquareAvatar.new()
var slide: Tween
var showcase := false
var previous_jump := false
var preview_ready := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(room)
	room.projection_canvas.add_child(avatar)
	avatar.position = TAKEOFF

func set_showcase(active: bool) -> void:
	showcase = active
	avatar.visible = active
	if not active:
		avatar.reset_pose()

func set_covered(covered: bool) -> void:
	room.set_simulation_paused(covered)
	visible = not covered
	process_mode = Node.PROCESS_MODE_DISABLED if covered else Node.PROCESS_MODE_INHERIT

func show_modes(installation: PackedScene) -> void:
	set_showcase(false)
	if not preview_ready:
		preview_ready = true
		room.show_installation(installation)
	set_covered(false)

func step(dt: float, music_time: float) -> float:
	if not showcase:
		room.set_angle(room.rotor.rotation.y + dt * 0.18)
		return 0.0
	var beats: float = CUES.position(music_time)
	var accent := pow(1.0 - fposmod(beats, 1.0), 4.0)
	var phrase := beats / CUES.beats_per_phrase
	room.set_angle(0.55 * sin(TAU * phrase) + 0.075 * sin(beats * TAU))
	var cycle := fposmod(beats, 4.0)
	var jump := clampf((cycle - 0.12) / 1.14, 0.0, 1.0)
	var airborne := jump > 0.0 and jump < 1.0
	var direction := 1 if floori(beats / 4.0) % 2 == 0 else -1
	var offset := (jump if direction > 0 else 1.0 - jump) * 47.0
	if airborne and not previous_jump:
		avatar.on_jump(false)
	avatar.position = TAKEOFF + Vector2(offset, -400.0 * jump * (1.0 - jump))
	avatar.update_pose(dt, not airborne, direction, airborne)
	if previous_jump and not airborne:
		avatar.on_land(455.0)
	previous_jump = airborne
	return accent

func switch_installation(scene: PackedScene, direction: int) -> void:
	slide = room.slide_installation(scene, direction)

func is_sliding() -> bool:
	return slide != null and slide.is_running()
