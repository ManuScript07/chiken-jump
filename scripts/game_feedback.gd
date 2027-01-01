class_name GameFeedback
extends Node

signal pulse_requested(duration_ms: int, amplitude: float)
const PRESS_SOUND := preload("res://assets/audio/ui_press.wav")
const SELECT_SOUND := preload("res://assets/audio/ui_select.wav")
var button: AudioStreamPlayer
var landing: AudioStreamPlayer
var pickup: AudioStreamPlayer
var explosion: AudioStreamPlayer
var transition: AudioStreamPlayer
var jump: AudioStreamPlayer
var chime: AudioStreamPlayer
## Stars in quick succession climb this scale.
const CLIMB: Array[float] = [1.0, 1.125, 1.25, 1.5, 1.6667, 2.0]
const CLIMB_PAUSE_MS := 2600
var _climb := 0
var _last_star := -CLIMB_PAUSE_MS
var sounds_enabled := true
var haptics_enabled := true
var android_runtime: Variant
var haptic_effects: Dictionary[String, int] = {}
var last_button_pulse := -1000
var _last_impact_frame := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_prepare_haptics()
	button = AudioStreamPlayer.new()
	button.volume_db = -8.0
	add_child(button)
	landing = AudioStreamPlayer.new()
	landing.stream = preload("res://assets/audio/cube_land.wav")
	add_child(landing)
	pickup = AudioStreamPlayer.new()
	pickup.stream = preload("res://assets/audio/star_pickup.wav")
	pickup.volume_db = -10.0
	pickup.max_polyphony = 3
	add_child(pickup)
	explosion = AudioStreamPlayer.new()
	explosion.stream = preload("res://assets/audio/bomb_burst.wav")
	explosion.volume_db = -6.0
	add_child(explosion)
	jump = AudioStreamPlayer.new()
	jump.stream = preload("res://assets/audio/jump.wav")
	jump.volume_db = -19.0
	add_child(jump)
	chime = AudioStreamPlayer.new()
	chime.volume_db = -8.0
	add_child(chime)

func _exit_tree() -> void:
	for player: AudioStreamPlayer in [button, landing, pickup, explosion, transition, jump, chime]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null

func _play(player: AudioStreamPlayer) -> void:
	if sounds_enabled and AudioServer.get_driver_name() != "Dummy":
		player.play()

func button_pressed(action: String, navigating_menu: bool) -> void:
	button.stream = SELECT_SOUND if navigating_menu else PRESS_SOUND
	button.pitch_scale = 0.94 if navigating_menu and action == "left" else 1.0
	_play(button)
	var now := Time.get_ticks_msec()
	if now-last_button_pulse<30:
		return
	last_button_pulse = now
	_request_haptic(22,0.35,"button")

func on_land(impact_speed: float) -> void:
	if impact_speed < 150.0:
		return
	var impact := smoothstep(150.0, 760.0, impact_speed)
	landing.volume_db = lerpf(-22.0, -8.0, impact)
	landing.pitch_scale = lerpf(1.15, 0.92, impact)
	_play(landing)

func star_collected(_index: int, _point: Vector2, goal := CourseStage.Goal.STARS) -> void:
	var now := Time.get_ticks_msec()
	_climb = mini(_climb + 1, CLIMB.size() - 1) if now - _last_star < CLIMB_PAUSE_MS else 0
	_last_star = now
	var pitch := CLIMB[_climb]
	match goal:
		CourseStage.Goal.EGGS: pitch *= 0.84
		CourseStage.Goal.LANTERNS: pitch *= 1.12
		CourseStage.Goal.BEAM: pitch *= 0.94
	pickup.volume_db = -13.0 if goal == CourseStage.Goal.BEAM else -10.0
	pickup.pitch_scale = pitch
	_play(pickup)
	_request_haptic(45,0.65,"star")

func egg_taken() -> void:
	_chime(preload("res://assets/audio/egg.wav"))
	_request_haptic(45, 0.65, "star")

func on_jump(in_air: bool) -> void:
	jump.pitch_scale = 1.26 if in_air else 1.0
	_play(jump)

func level_won() -> void:
	_chime(preload("res://assets/audio/win.wav"))

func hero_fading() -> void:
	_chime(preload("res://assets/audio/fade.wav"))

func item_bought() -> void:
	_chime(preload("res://assets/audio/coin.wav"))
	_request_haptic(45, 0.65, "star")

func refused() -> void:
	_chime(preload("res://assets/audio/deny.wav"))

func _chime(sound: AudioStream) -> void:
	chime.stream = sound
	_play(chime)

func bomb_exploded() -> void:
	explosion.volume_db = -6.0
	explosion.pitch_scale = 1.0
	_play(explosion)
	_request_haptic(75, 1.0, "bomb")

func drop_landed() -> void:
	# A simultaneous pair should sound like a single, quieter impact.
	var frame := Engine.get_physics_frames()
	if frame == _last_impact_frame:
		return
	_last_impact_frame = frame
	explosion.volume_db = -15.0
	explosion.pitch_scale = 1.3
	_play(explosion)

func hard_started() -> void:
	if transition == null:
		transition = AudioStreamPlayer.new()
		transition.stream = SELECT_SOUND
		transition.pitch_scale = 0.68
		transition.volume_db = -5.0
		add_child(transition)
	_play(transition)
	_request_haptic(42, 0.75, "star")

func _request_haptic(duration: int, amplitude: float, kind: String) -> void:
	if not haptics_enabled:
		return
	pulse_requested.emit(duration,amplitude)
	if android_runtime == null:
		return
	var activity = android_runtime.getActivity()
	if activity == null:
		return
	var effect: int = haptic_effects[kind]
	var feedback := func() -> void:
		activity.getWindow().getDecorView().performHapticFeedback(effect)
	activity.runOnUiThread(android_runtime.createRunnableFromGodotCallable(feedback))

func _prepare_haptics() -> void:
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return
	android_runtime = Engine.get_singleton("AndroidRuntime")
	var constants = JavaClassWrapper.wrap("android.view.HapticFeedbackConstants")
	var version = JavaClassWrapper.wrap("android.os.Build$VERSION")
	haptic_effects["button"] = constants.KEYBOARD_TAP
	haptic_effects["star"] = constants.CONFIRM if version.SDK_INT >= 30 else constants.KEYBOARD_TAP
	haptic_effects["bomb"] = constants.REJECT if version.SDK_INT >= 30 else constants.LONG_PRESS
