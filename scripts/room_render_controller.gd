class_name RoomRenderController
extends Node

const PROFILE := preload("res://assets/room_render_profile.tres")

var _tier := 0
var _source := 0
var _settle_remaining := 0.0
var _elapsed := 0.0
var _frames := 0
var _slow_frames := 0
var _target_fps := float(PROFILE.target_fps)

func _ready() -> void:
	if OS.has_feature("mobile"):
		var refresh_rate := DisplayServer.screen_get_refresh_rate()
		if refresh_rate > 0.0:
			_target_fps = minf(_target_fps, refresh_rate)
		if Engine.max_fps > 0:
			_target_fps = minf(_target_fps, Engine.max_fps)

func render_size(layout: Vector2, surface: Vector2i, mobile: bool) -> Vector2i:
	return PROFILE.render_size(layout, surface, _tier if mobile else -1)

func observe_frame(source: int, delta: float) -> bool:
	if _tier >= PROFILE.mobile_pixel_budgets.size():
		return false
	if _source != source:
		_source = source
		_start_sample(PROFILE.settle_seconds)
	if _settle_remaining > 0.0:
		_settle_remaining -= delta
		return false
	_elapsed += delta
	_frames += 1
	_slow_frames += int(delta > PROFILE.slow_frame_factor / _target_fps)
	if _elapsed < PROFILE.sample_seconds:
		return false
	var overloaded := float(_slow_frames) / _frames >= PROFILE.slow_frame_fraction
	# Hold the chosen budget across room changes and restarts. Grow it on the next launch.
	_tier += int(overloaded)
	_start_sample(PROFILE.settle_seconds if overloaded else 0.0)
	return overloaded

func stop_observing(source: int) -> void:
	if _source == source:
		_source = 0

func _start_sample(settle_seconds: float) -> void:
	_settle_remaining = settle_seconds
	_elapsed = 0.0
	_frames = 0
	_slow_frames = 0
