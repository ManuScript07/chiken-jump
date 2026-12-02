class_name GameFeedback
extends Node

signal pulse_requested(duration_ms: int, amplitude: float)
const MUSIC_PATH := "res://assets/audio/main_theme.mp3"
const PRESS_SOUND := preload("res://assets/audio/ui_press.wav")
const SELECT_SOUND := preload("res://assets/audio/ui_select.wav")
var button: AudioStreamPlayer
var landing: AudioStreamPlayer
var pickup: AudioStreamPlayer
var music: AudioStreamPlayer
var last_button_pulse := -1000

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	music = AudioStreamPlayer.new()
	music.name = "Music"
	music.process_mode = Node.PROCESS_MODE_ALWAYS
	var track := load(MUSIC_PATH) as AudioStreamMP3
	assert(track!=null,"The supplied music must be imported as an MP3 stream")
	track = track.duplicate() as AudioStreamMP3
	track.loop = true
	music.stream = track
	music.volume_db = -10.0
	add_child(music)
	# A dummy audio driver has no output device; avoid keeping an unused playback.
	if AudioServer.get_driver_name()!="Dummy":
		music.play()

func _exit_tree() -> void:
	for player: AudioStreamPlayer in [button, landing, pickup, music]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null

func button_pressed(action: String, navigating_menu: bool) -> void:
	button.stream = SELECT_SOUND if navigating_menu else PRESS_SOUND
	button.pitch_scale = 0.94 if navigating_menu and action == "left" else 1.0
	button.play()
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
	landing.play()

func star_collected(_index: int, _point: Vector2) -> void:
	pickup.play()
	_request_haptic(45,0.65,"star")

func _request_haptic(duration: int, amplitude: float, kind: String) -> void:
	pulse_requested.emit(duration,amplitude)
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return
	var android_runtime = Engine.get_singleton("AndroidRuntime")
	var activity = android_runtime.getActivity()
	if activity == null:
		return
	var constants = JavaClassWrapper.wrap("android.view.HapticFeedbackConstants")
	var effect: int = constants.KEYBOARD_TAP
	if kind == "star":
		# CONFIRM is a distinct, stronger semantic event on Android 11+.
		var version = JavaClassWrapper.wrap("android.os.Build$VERSION")
		if version.SDK_INT >= 30:
			effect = constants.CONFIRM
	var feedback := func() -> void:
		activity.getWindow().getDecorView().performHapticFeedback(effect)
	activity.runOnUiThread(android_runtime.createRunnableFromGodotCallable(feedback))
