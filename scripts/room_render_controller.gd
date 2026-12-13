class_name RoomRenderController
extends Node

signal memory_budget_reduced

const PROFILE := preload("res://assets/room_render_profile.tres")
const ROOM_MSAA_SETTING := "game/rendering/room_msaa"

var _tier := 0
var _source := 0
var _settle_remaining := 0.0
var _elapsed := 0.0
var _frames := 0
var _slow_frames := 0
var _target_fps := float(PROFILE.target_fps)

func _ready() -> void:
	if OS.has_feature("mobile"):
		_tier = PROFILE.initial_tier(_device_memory_bytes())
		var refresh_rate := DisplayServer.screen_get_refresh_rate()
		if refresh_rate > 0.0:
			_target_fps = minf(_target_fps, refresh_rate)
		if Engine.max_fps > 0:
			_target_fps = minf(_target_fps, Engine.max_fps)
	# Positional shadow filtering is global, shared by every room and preview.
	RenderingServer.positional_soft_shadow_filter_set_quality(PROFILE.shadow_quality(_tier))

static func _device_memory_bytes() -> int:
	var reported := int(OS.get_memory_info().get("physical", 0))
	if reported > 0 or not OS.has_feature("android"):
		return maxi(reported, 0)
	# Some Android builds return -1 for physical memory. Read the page
	# count once on startup, using the device's actual page size.
	var system = JavaClassWrapper.wrap("android.system.Os")
	var constants = JavaClassWrapper.wrap("android.system.OsConstants")
	if system == null or constants == null:
		return 0
	var pages: int = system.sysconf(constants._SC_PHYS_PAGES)
	if JavaClassWrapper.get_exception() != null or pages <= 0:
		return 0
	var size: int = system.sysconf(constants._SC_PAGESIZE)
	if JavaClassWrapper.get_exception() != null or size <= 0:
		return 0
	return pages * size

func _reduce_quality(tier: int) -> void:
	var previous := PROFILE.shadow_quality(_tier)
	_tier = tier
	if is_inside_tree() and PROFILE.shadow_quality(_tier) != previous:
		RenderingServer.positional_soft_shadow_filter_set_quality(PROFILE.shadow_quality(_tier))

func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_MEMORY_WARNING and OS.has_feature("mobile"):
		reduce_memory()

func reduce_memory() -> void:
	if _tier == PROFILE.mobile_pixel_budgets.size():
		return
	_reduce_quality(PROFILE.mobile_pixel_budgets.size())
	memory_budget_reduced.emit()

func room_msaa(mobile: bool) -> Viewport.MSAA:
	var requested := ProjectSettings.get_setting_with_override(ROOM_MSAA_SETTING) as Viewport.MSAA
	return PROFILE.room_msaa(requested, _tier if mobile else -1, Engine.get_version_info().hex)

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
	if overloaded:
		_reduce_quality(_tier + 1)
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
