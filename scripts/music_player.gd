class_name MusicPlayer
extends Node
## Plays one theme at a time and blends into the next one. The beat clock
## follows what is heard, so pictures stay in step with the music.

const MENU: MusicTheme = preload("res://assets/audio/themes/menu.tres")
const ARCADE: MusicTheme = preload("res://assets/audio/themes/arcade.tres")
const VOLUME := -9.5
const BLEND_TIME := 0.55
## Behind the pause and result menus.
const QUIET := 0.45
const QUIET_TIME := 0.3
## Hard mode turns the record a little faster.
const HARD_SPEED := 1.06
const HARD_TIME := 1.4

var enabled := true:
	set(value):
		enabled = value
		_mix()
var theme: MusicTheme
var track_time := 0.0
var loop_count := 0
var playing: bool:
	get: return _voice != null and _voice.playing
var _voices: Array[AudioStreamPlayer] = []
var _voice: AudioStreamPlayer
var _blend := 1.0
var _level := 1.0
var _clock_active := false
var _fade: Tween
var _duck: Tween
var _speed: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var voice := AudioStreamPlayer.new()
		_voices.append(voice)
		add_child(voice)
	_voice = _voices[0]

## The same theme goes on unless it has to start over.
func play_theme(next: MusicTheme, from_start := false) -> void:
	set_quiet(false)
	set_hard(false)
	if next == theme and not from_start and _clock_active:
		return
	var leaving := _voice
	if theme != null:
		_voice = _voices[1 - _voices.find(_voice)]
	theme = next
	track_time = 0.0
	loop_count = 0
	_clock_active = true
	if _fade:
		_fade.kill()
	_voice.stream = theme.stream
	_voice.pitch_scale = 1.0
	if AudioServer.get_driver_name() != "Dummy":
		_voice.play()
	if not leaving.playing or leaving == _voice:
		_blend = 1.0
		_mix()
		return
	_blend = 0.0
	_mix()
	_fade = create_tween()
	_fade.tween_method(_set_blend, 0.0, 1.0, BLEND_TIME)
	_fade.tween_callback(leaving.stop)

func stop() -> void:
	_clock_active = false
	for voice in _voices:
		voice.stop()

func set_quiet(quiet: bool) -> void:
	if _duck:
		_duck.kill()
	_duck = create_tween()
	_duck.tween_method(_set_level, _level, QUIET if quiet else 1.0, QUIET_TIME)

func set_hard(hard: bool) -> void:
	if _speed:
		_speed.kill()
	if hard:
		_speed = create_tween()
		_speed.tween_property(_voice, "pitch_scale", HARD_SPEED, HARD_TIME)
	elif _voice.pitch_scale != 1.0:
		_voice.pitch_scale = 1.0

func voice() -> AudioStreamPlayer:
	return _voice

func _set_blend(value: float) -> void:
	_blend = value
	_mix()

func _set_level(value: float) -> void:
	_level = value
	_mix()

func _mix() -> void:
	if _voice == null:
		return
	var base := db_to_linear(VOLUME) * _level if enabled else 0.0
	for voice in _voices:
		# Equal power, so the sum stays level in the middle of the blend.
		voice.volume_linear = base * sin((_blend if voice == _voice else 1.0 - _blend) * PI * 0.5)

func audible_position() -> float:
	if not _voice.playing:
		return -1.0
	return maxf(0.0, _voice.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency())

func _process(delta: float) -> void:
	if not _clock_active:
		return
	var duration := theme.stream.get_length()
	var heard := audible_position()
	if heard < 0.0:
		if AudioServer.get_driver_name() != "Dummy":
			return
		heard = fposmod(track_time + delta * _voice.pitch_scale, duration)
	if track_time - heard > duration * 0.5:
		loop_count += 1
		track_time = heard
	else:
		track_time = maxf(track_time, heard)

func beats_elapsed() -> float:
	return loop_count * theme.beats + theme.position(track_time) if theme != null else 0.0

func accent() -> float:
	return theme.pulse(track_time) if theme != null else 0.0
