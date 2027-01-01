class_name DailyCard
extends Control
## The task of the day under the main menu. Nothing to press, it pays itself.

const HEIGHT := 86.0
const TYPE := 23.0
## The bar of a running and of a finished task: size, depth, outline and frame.
const BAR := Vector2(222, 18)
const DONE_BAR := Vector2(232, 42)
const DEPTH := Vector2(3.0, 4.0)
const BORDER := Vector2(1.6, 2.2)
const RIM := Vector2(1.8, 2.4)
const BAR_Y := 31.0
const DONE_Y := 9.0
const MEDAL_RADIUS := 25.0
## The medal covers the left end of the bar. The word is centred on the rest.
const MEDAL_INSET := 19.0
const WORD_SHIFT := 14.0
const COMPLETE_TIME := 1.0
var caption := PickerLabel.new()
var goal := PickerLabel.new()
var _previous := PickerLabel.new()
var reward := CoinCount.new()
var bar := ColorRect.new()
var medal := SignBadge.new(SignBadge.Sign.MEDAL)
var _paint := ShaderMaterial.new()
var _pending_day := -1
var _unit := 1.0
## Seconds since the completion began to show.
var _clock := 0.0
var _part := 0.0
var _from_part := 0.0

## Only a live payout can request the transition. Restoring a profile never does.
func celebrate(day: int) -> void:
	_pending_day = day
	_from_part = _part
	_clock = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink := MenuLettering.material()
	set_process(false)
	var colors := GameArt.PALETTE
	_paint.shader = preload("res://shaders/progress_capsule.gdshader")
	_paint.set_shader_parameter("outline", colors.letter_outline)
	_paint.set_shader_parameter("slot", colors.meter_slot)
	bar.material = _paint
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	for label: PickerLabel in [caption, goal, _previous]:
		label.material = ink
		add_child(label)
	reward.prefix = "+"
	add_child(reward)
	add_child(medal)

func layout(progress: CourseProgress, center: Vector2, factor: float, width: float) -> void:
	progress.refresh_day()
	var kind := DailyTask.kind(progress.daily_day)
	var total := DailyTask.goal(progress.daily_day)
	var done := progress.daily_done
	if not done or _pending_day != progress.daily_day:
		_pending_day = -1
		_clock = COMPLETE_TIME if done else 0.0
	_part = clampf(float(progress.daily_count) / total, 0.0, 1.0)
	_unit = factor
	var colors := GameArt.PALETTE
	size = Vector2(width, HEIGHT * factor)
	position = center - size * 0.5
	var middle := size * 0.5
	MenuLettering.place(caption, tr(&"DAILY"), middle + Vector2.UP * 29.0 * factor, 21.0 * factor, colors.locked_light, width)
	var task := tr("DAILY_" + kind).format({"count": mini(progress.daily_count, total), "total": total})
	if done:
		MenuLettering.place_row(goal, tr(&"DAILY_COMPLETE"), middle + Vector2(WORD_SHIFT, DONE_Y) * factor, 27.0 * factor, colors.text, DONE_BAR.x * 0.72 * factor)
	elif progress.daily_rests:
		MenuLettering.place_row(goal, tr(&"DAILY_RESTS"), middle + Vector2.DOWN * DONE_Y * factor, 27.0 * factor, colors.text, width)
	else:
		MenuLettering.place(goal, task, middle, 27.0 * factor, colors.text, width)
	_previous.visible = _pending_day >= 0
	if _previous.visible:
		MenuLettering.place(_previous, task, middle, 27.0 * factor, colors.text, width)
	reward.show_amount(DailyTask.REWARD)
	reward.place(Vector2.ZERO, TYPE * factor)
	var both := (BAR.x + 12.0) * factor + reward.size.x
	reward.place(middle + Vector2(both * 0.5, BAR_Y * factor), TYPE * factor)
	set_process(_previous.visible)
	bar.visible = not progress.daily_rests
	_paint_frame()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock = move_toward(_clock, COMPLETE_TIME, delta)
	_paint_frame()
	if _clock >= COMPLETE_TIME:
		_pending_day = -1
		_previous.hide()
		set_process(false)

## The bar fills up, grows into an enamel sign, and the medal is struck on it.
func _paint_frame() -> void:
	var colors := GameArt.PALETTE
	var grown := smoothstep(0.12, 0.38, _clock)
	var fade := smoothstep(0.06, 0.20, _clock)
	_previous.modulate.a = 1.0 - fade
	reward.visible = bar.visible and fade < 1.0
	reward.modulate.a = 1.0 - fade
	goal.modulate.a = smoothstep(0.26, 0.42, _clock) if _pending_day >= 0 else 1.0
	var middle := size * 0.5
	var extent := BAR.lerp(DONE_BAR, grown) * _unit
	var depth := lerpf(DEPTH.x, DEPTH.y, grown) * _unit
	# The coins beside the bar, and later the medal, belong to one centred group.
	var beside := Vector2(-0.5 * (12.0 * _unit + reward.size.x), BAR_Y * _unit)
	var above := Vector2((MEDAL_RADIUS - MEDAL_INSET) * 0.5, DONE_Y) * _unit
	bar.size = extent + Vector2.DOWN * depth
	bar.position = middle + beside.lerp(above, grown) - extent * 0.5
	var struck := clampf((_clock - 0.36) / 0.16, 0.0, 1.0)
	medal.visible = struck > 0.0
	if medal.visible:
		var left := middle + Vector2(above.x - DONE_BAR.x * 0.5 * _unit, above.y + DEPTH.y * 0.5 * _unit)
		medal.place(left + Vector2.RIGHT * MEDAL_INSET * _unit, MEDAL_RADIUS * _unit * lerpf(1.9, 1.0, struck * struck))
		medal.modulate.a = smoothstep(0.0, 0.5, struck)
	var done := _clock > 0.0 or _pending_day >= 0
	for pair: Array in [
		["extent", extent], ["depth", depth],
		["border", lerpf(BORDER.x, BORDER.y, grown) * _unit], ["rim", lerpf(RIM.x, RIM.y, grown) * _unit],
		["part", lerpf(_from_part if _pending_day >= 0 else 1.0, 1.0, smoothstep(0.0, 0.14, _clock)) if done else _part],
		["fill", colors.reward.lerp(colors.success, grown)],
		["frame", colors.meter_rim.lerp(colors.reward, grown)], ["side", colors.meter_side.lerp(colors.reward_side, grown)],
		["glint", smoothstep(0.55, COMPLETE_TIME, _clock)],
	]:
		_paint.set_shader_parameter(pair[0], pair[1])
