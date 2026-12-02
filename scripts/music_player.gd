class_name MusicPlayer
extends AudioStreamPlayer

const THEME := preload("res://assets/audio/main_theme.ogg")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var track := THEME.duplicate() as AudioStreamOggVorbis
	track.loop = true
	stream = track
	volume_db = -10.0

func restart_track() -> void:
	if AudioServer.get_driver_name() != "Dummy":
		play(0.0)

func audible_position() -> float:
	if not playing:
		return -1.0
	return maxf(0.0, get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency())
