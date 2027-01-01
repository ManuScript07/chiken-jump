class_name RunGuard
extends RefCounted
## Tells whether the time of a run is real. Programs that slow a game down, or write
## another time into its memory, cannot slow the sound card: it goes on playing the
## music at its own pace.

## A run that took less of the real time than this sets no record.
const SLOWEST := 0.8
## Seconds of music that make the comparison reliable.
const LEAST := 4.0
## The music has started again, or the app was away.
const LEAP := 1.0

var _run := 0.0
var _music := 0.0
var _played := 0.0
var _heard := 0.0
var _watching := false

func reset() -> void:
	_played = 0.0
	_heard = 0.0
	_watching = false

## Every frame. In a pause and between two stages only the music goes on.
func watch(running: bool, run_time: float, music_time: float) -> void:
	var heard := music_time - _music
	if running and _watching and heard >= 0.0 and heard < LEAP:
		_played += run_time - _run
		_heard += heard
	_run = run_time
	_music = music_time
	_watching = running

## One is the real speed.
func pace() -> float:
	return _played / _heard if _heard >= LEAST else 1.0

func slowed() -> bool:
	return pace() < SLOWEST
