class_name MusicPlayer
extends AudioStreamPlayer

const CUES := preload("res://assets/audio/main_theme_cues.tres")
const THEME := preload("res://assets/audio/main_theme.ogg")

var track_time := 0.0
var loop_count := 0
var clock_active := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var track := THEME.duplicate() as AudioStreamOggVorbis
	track.loop = true
	stream = track
	volume_db = -10.0

func restart_track() -> void:
	track_time = 0.0
	loop_count = 0
	clock_active = true
	if AudioServer.get_driver_name() != "Dummy":
		play(0.0)

func audible_position() -> float:
	if not playing:
		return -1.0
	return maxf(0.0, get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency())


func _process(delta: float) -> void:
	if not clock_active:
		return
	var duration := stream.get_length()
	var heard := audible_position()
	if heard < 0.0:
		if AudioServer.get_driver_name() != "Dummy":
			return
		heard = fposmod(track_time + delta, duration)
	if track_time - heard > duration * 0.5:
		loop_count += 1
		track_time = heard
	else:
		track_time = maxf(track_time, heard)

func beats_elapsed() -> float:
	return loop_count * CUES.beats.size() + CUES.position(track_time)

func accent() -> float:
	return CUES.pulse(track_time)
