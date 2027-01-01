class_name RunSession
extends RefCounted

signal changed
signal state_changed(state: int)
signal star_collected(index: int, point: Vector2)
signal egg_taken(index: int, point: Vector2)
signal wave_completed(index: int)
signal targets_replaced
signal hard_started

enum State { RUNNING, PAUSED, FINISHED }
enum EndReason { TIME, FALL, CRUSH, HAZARD, COURSE_COMPLETE, BOMB, FLOOD }
const DURATION := 20.0
const STAR_BONUS := 1.5
## No target glides this far in a tick. A toy has started its route again.
const LEAP := 30.0
## A target in the shadow of a toy is out of reach and looks dim.
const SHADED_OPACITY := 0.36
const SHADE_TIME := 0.15

var state := State.RUNNING
var end_reason := EndReason.TIME
var remaining := DURATION
var elapsed := 0.0
# The HUD shows the count of the current stage in trials.
var total_stars := 0
## Touched targets of the wave. An egg counts here and gives no star.
var step := 0
var goal := CourseStage.Goal.STARS
var goal_stars: int:
	get: return targets.size() / 2 if goal == CourseStage.Goal.EGGS else targets.size()
var carrying: bool:
	get: return goal == CourseStage.Goal.EGGS and step % 2 == 1
## Part of the next second in the light.
var beam_charge := 0.0
var _previous_stage_stars := 0
var attempt_stars: int:
	get: return _previous_stage_stars + total_stars
var wave_index := 0
var waves_completed := 0
var targets := PackedVector2Array()
var _last_targets := PackedVector2Array()
var collected: Array[bool] = []
var _shaded: Array[bool] = []
var _shades := PackedFloat32Array()
var awaiting_wave := false
var timed := true
var hard := false
var ordered := false
## The run is slower than real time, so it sets no record. RunGuard watches this.
var slowed := false
var has_next_course := false
var stage_limit := 0.0
var _scheduled := false
var _wave_started_at := 0.0
var _star_phases: Dictionary[int, StarPhaseModifier] = {}

func start(points: PackedVector2Array, use_timer: bool = true, scheduled: bool = false) -> void:
	timed = use_timer
	hard = false
	ordered = false
	slowed = false
	_scheduled = scheduled and use_timer
	stage_limit = 0.0
	remaining = DURATION
	elapsed = 0.0
	total_stars = 0
	_previous_stage_stars = 0
	wave_index = 0
	waves_completed = 0
	end_reason = EndReason.TIME
	state = State.RUNNING
	_set_targets(points, _scheduled)
	state_changed.emit(state)
	changed.emit()

func _set_targets(points: PackedVector2Array, allow_empty: bool = false) -> void:
	assert(allow_empty or not points.is_empty(), "A wave must contain at least one target")
	targets = points.duplicate()
	collected.clear()
	collected.resize(targets.size())
	collected.fill(false)
	_shaded.resize(targets.size())
	_shaded.fill(false)
	_shades.resize(targets.size())
	_shades.fill(0.0)
	awaiting_wave = false
	step = 0
	goal = CourseStage.Goal.STARS
	beam_charge = 0.0
	_wave_started_at = elapsed
	_star_phases.clear()
	keep_targets()
	targets_replaced.emit()

## Before a tick moves them.
func keep_targets() -> void:
	_last_targets = targets.duplicate()

## Targets that ride on toys are drawn between two ticks, as the toys are.
func shown_target(index: int) -> Vector2:
	var now := targets[index]
	if index >= _last_targets.size() or _last_targets[index].distance_to(now) > LEAP:
		return now
	return _last_targets[index].lerp(now, Engine.get_physics_interpolation_fraction())

func apply_star_phase(modifier: StarPhaseModifier) -> void:
	for number in modifier.star_numbers:
		var index := number - 1
		if index >= 0 and index < targets.size():
			_star_phases[index] = modifier

func star_cooldown(index: int) -> float:
	var modifier := _star_phases.get(index) as StarPhaseModifier
	return -1.0 if modifier == null else modifier.cooldown(elapsed - _wave_started_at)

func star_opacity(index: int) -> float:
	var modifier := _star_phases.get(index) as StarPhaseModifier
	var light := lerpf(1.0, SHADED_OPACITY, _shades[index]) if index < _shades.size() else 1.0
	return light if modifier == null else light * modifier.opacity_at(elapsed - _wave_started_at)

func set_shaded(index: int, value: bool) -> void:
	_shaded[index] = value

func fade_shades(delta: float) -> void:
	for i in _shaded.size():
		_shades[i] = move_toward(_shades[i], 1.0 if _shaded[i] else 0.0, delta / SHADE_TIME)

func next_wave(points: PackedVector2Array) -> void:
	if state!=State.RUNNING or not awaiting_wave:
		return
	wave_index += 1
	if not timed:
		_previous_stage_stars += total_stars
		total_stars = 0
	_set_targets(points)
	changed.emit()

## A clock that several stages share goes on and gains these seconds.
func start_stage_clock(seconds: float, shared := false) -> void:
	var rest := remaining if shared and stage_limit > 0.0 else 0.0
	remaining = seconds + rest
	stage_limit = maxf(remaining, stage_limit if rest > 0.0 else 0.0)
	changed.emit()

func has_countdown() -> bool:
	return not hard if timed else stage_limit > 0.0

func tick(delta: float, continue_in_hard := false) -> void:
	if state!=State.RUNNING or delta<=0.0:
		return
	elapsed += delta
	if not has_countdown():
		return
	remaining = maxf(0.0,remaining-delta)
	if timed and remaining <= 0.0:
		if not continue_in_hard:
			finish(EndReason.TIME)
			return
		hard = true
		hard_started.emit()
	if timed:
		changed.emit()

func collect(index: int) -> bool:
	if state!=State.RUNNING or awaiting_wave or index<0 or index>=targets.size() or collected[index]:
		return false
	if ordered and index != step:
		return false
	var modifier := _star_phases.get(index) as StarPhaseModifier
	if modifier != null and not modifier.is_collectible(elapsed - _wave_started_at):
		return false
	collected[index] = true
	step += 1
	if carrying:
		egg_taken.emit(index, targets[index])
	else:
		_award_star(index, targets[index])
	if not collected.has(false):
		awaiting_wave = true
		waves_completed += 1
		wave_completed.emit(wave_index)
	changed.emit()
	return true

## Charge drains slower than it grows, so a short miss is not punished twice.
func stay_in_beam(delta: float, inside: bool) -> void:
	if state != State.RUNNING or awaiting_wave:
		return
	beam_charge = maxf(0.0, beam_charge + (delta if inside else delta * -0.5))
	if beam_charge >= 1.0:
		beam_charge -= 1.0
		collect(step)

func collect_scheduled_star(id: int, point: Vector2) -> bool:
	if not _scheduled or state != State.RUNNING:
		return false
	_award_star(id, point)
	changed.emit()
	return true

func _award_star(id: int, point: Vector2) -> void:
	total_stars += 1
	if timed and has_countdown():
		remaining = minf(DURATION, remaining + STAR_BONUS)
	if goal == CourseStage.Goal.LANTERNS:
		remaining = stage_limit
	star_collected.emit(id, point)

func pause() -> void:
	if state==State.RUNNING:
		state = State.PAUSED
		state_changed.emit(state)
		changed.emit()

func resume() -> void:
	if state==State.PAUSED:
		state = State.RUNNING
		state_changed.emit(state)
		changed.emit()

func finish(reason: EndReason) -> void:
	if state==State.FINISHED:
		return
	end_reason = reason
	state = State.FINISHED
	state_changed.emit(state)
	changed.emit()

func time_ratio() -> float:
	var duration := DURATION if timed else stage_limit
	return clampf(remaining/duration,0.0,1.0) if duration>0.0 else 1.0
