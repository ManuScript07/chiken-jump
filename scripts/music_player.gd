class_name MusicPlayer
extends Node
## One theme plays everywhere, hard mode blends into its tense version. The beat
## clock follows what is heard, so pictures stay in step with the music.

const MAIN: MusicTheme = preload("res://assets/audio/themes/main.tres")
const HARD: MusicTheme = preload("res://assets/audio/themes/hard.tres")
const VOLUME := -9.5
const BLEND_TIME := 0.35
## Behind the pause and result menus.
const QUIET := 0.45
const QUIET_TIME := 0.3
## The sound card asks for the next piece more often than this. A longer gap
## means that the app was away and nothing was played.
const LONGEST_MIX := 0.2
## The beat clock makes up this share of its distance to the sound in a second.
const FOLLOW := 4.0
## A larger distance is a jump of the sound and not the noise of its clock.
const LOST := 0.12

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

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var voice := AudioStreamPlayer.new()
		_voices.append(voice)
		add_child(voice)
	_voice = _voices[0]

func play() -> void:
	set_quiet(false)
	if not _clock_active:
		_start(MAIN, 0.0)

func set_hard(hard: bool) -> void:
	var next := HARD if hard else MAIN
	if _clock_active and next != theme:
		_start(next, next.matching(theme.position(_playhead())))

## The new theme takes over from the given second, on the beat of the old one.
func _start(next: MusicTheme, from: float) -> void:
	var leaving := _voice
	if theme != null:
		_voice = _voices[1 - _voices.find(_voice)]
	theme = next
	track_time = from
	loop_count = 0
	_clock_active = true
	if _fade:
		_fade.kill()
	# A restart can reverse a running crossfade. Keep both playheads and
	# each voice's instantaneous gain instead of restarting the louder one.
	if _voice.playing and _voice.stream == theme.stream:
		track_time = _voice.get_playback_position()
		_blend = 1.0 - _blend
	else:
		_voice.stream = theme.stream
		_blend = 0.0 if leaving.playing and leaving != _voice else 1.0
		_mix()
		if AudioServer.get_driver_name() != "Dummy":
			_voice.play(from)
	if not leaving.playing or leaving == _voice:
		_blend = 1.0
		_mix()
		return
	_mix()
	_fade = create_tween()
	_fade.tween_method(_set_blend, _blend, 1.0, BLEND_TIME * (1.0 - _blend))
	_fade.tween_callback(leaving.stop)

func stop() -> void:
	_clock_active = false
	if _fade:
		_fade.kill()
	for voice in _voices:
		voice.stop()

func set_quiet(quiet: bool) -> void:
	if _duck:
		_duck.kill()
	_duck = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_duck.tween_method(_set_level, _level, QUIET if quiet else 1.0, QUIET_TIME)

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

## The place that is being mixed now. It is heard a moment later.
func _playhead() -> float:
	return _voice.get_playback_position() if _voice.playing else track_time

func audible_position() -> float:
	if not _voice.playing:
		return -1.0
	var since_mix := minf(AudioServer.get_time_since_last_mix(), LONGEST_MIX)
	return maxf(0.0, _voice.get_playback_position() + since_mix - AudioServer.get_output_latency())

func _process(delta: float) -> void:
	if not _clock_active:
		return
	var duration := theme.stream.get_length()
	var heard := audible_position()
	if heard < 0.0:
		if AudioServer.get_driver_name() != "Dummy":
			return
		heard = fposmod(track_time + delta, duration)
	if track_time - heard > duration * 0.5:
		loop_count += 1
		track_time -= duration
	track_time = follow(track_time, heard, delta)

## The sound card tells its place in uneven steps, and everything that moved to
## them would tremble. The clock runs with the frames and only leans to the sound.
static func follow(time: float, heard: float, delta: float) -> float:
	var next := time + delta
	var distance := heard - next
	if absf(distance) > LOST:
		return maxf(time, heard)
	return next + clampf(distance * FOLLOW, -0.5, 0.5) * delta

## Seconds of the theme that have been played since it began.
func heard_time() -> float:
	return loop_count * theme.stream.get_length() + track_time if theme != null else 0.0

func beats_elapsed() -> float:
	return loop_count * theme.beats + theme.position(track_time) if theme != null else 0.0

func accent() -> float:
	return theme.pulse(track_time) if theme != null else 0.0
