class_name DailyCard
extends Control
## The task of the day under the main menu. Nothing to press, it pays itself.

const HEIGHT := 86.0
const BAR := Vector2(236, 13)
const DONE_BAR := Vector2(236, 36)
const BAR_BORDER := 2.2
const TYPE := 23.0
const COMPLETE_TIME := 0.38
var caption := PickerLabel.new()
var goal := PickerLabel.new()
var _previous := PickerLabel.new()
var reward := CoinCount.new()
var bar := ColorRect.new()
var _paint := ShaderMaterial.new()
var _pending_day := -1
var _unit := 1.0
var _phase := 0.0
var _part := 0.0
var _from_part := 0.0

## Only a live payout can request the transition. Restoring a profile never does.
func celebrate(day: int) -> void:
	_pending_day = day
	_from_part = _part
	_phase = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink := MenuLettering.material()
	set_process(false)
	for label: PickerLabel in [caption, goal, _previous]:
		label.material = ink
		add_child(label)
	_paint.shader = preload("res://shaders/progress_capsule.gdshader")
	var colors := GameArt.PALETTE
	_paint.set_shader_parameter("rim", colors.letter_outline)
	_paint.set_shader_parameter("slot", colors.meter_slot)
	bar.material = _paint
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	move_child(bar, 0)
	reward.prefix = "+"
	add_child(reward)

func layout(progress: CourseProgress, center: Vector2, factor: float, width: float) -> void:
	progress.refresh_day()
	var kind := DailyTask.kind(progress.daily_day)
	var total := DailyTask.goal(progress.daily_day)
	var done := progress.daily_done
	if not done or _pending_day != progress.daily_day:
		_pending_day = -1
		_phase = 1.0 if done else 0.0
	_part = clampf(float(progress.daily_count) / total, 0.0, 1.0)
	_unit = factor
	var colors := GameArt.PALETTE
	size = Vector2(width, HEIGHT * factor)
	position = center - size * 0.5
	var middle := size * 0.5
	MenuLettering.place(caption, tr(&"DAILY"), middle + Vector2.UP * 29.0 * factor, 21.0 * factor, colors.locked_light, width)
	var task := tr("DAILY_" + kind).format({"count": mini(progress.daily_count, total), "total": total})
	var text := tr(&"DAILY_COMPLETE") if done else task
	var label_center := middle + Vector2.DOWN * 9.0 * factor if done else middle
	MenuLettering.place(goal, text, label_center, (23.0 if done else 27.0) * factor, colors.text, width)
	_previous.visible = _pending_day >= 0
	if _previous.visible:
		MenuLettering.place(_previous, task, middle, 27.0 * factor, colors.text, width)
	reward.show_amount(DailyTask.REWARD)
	reward.place(Vector2.ZERO, TYPE * factor)
	var both := (BAR.x + 12.0) * factor + reward.size.x
	reward.place(middle + Vector2(both * 0.5, 31.0 * factor), TYPE * factor)
	_paint.set_shader_parameter("border", BAR_BORDER * factor)
	set_process(_previous.visible)
	_paint_frame()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_phase = move_toward(_phase, 1.0, delta / COMPLETE_TIME)
	_paint_frame()
	if _phase >= 1.0:
		_pending_day = -1
		_previous.hide()
		set_process(false)

func _paint_frame() -> void:
	var colors := GameArt.PALETTE
	var expand := smoothstep(0.25, 0.94, _phase)
	var fade := smoothstep(0.14, 0.49, _phase)
	_previous.modulate.a = 1.0 - fade
	reward.visible = fade < 1.0
	reward.modulate.a = 1.0 - fade
	goal.modulate.a = smoothstep(0.63, 1.0, _phase) if _pending_day >= 0 else 1.0
	var offset := Vector2(-0.5 * (12.0 * _unit + reward.size.x), 31.0 * _unit)
	bar.size = BAR.lerp(DONE_BAR, expand) * _unit
	bar.position = (size - bar.size) * 0.5 + offset.lerp(Vector2.DOWN * 9.0 * _unit, expand)
	var fill := lerpf(_from_part, 1.0, smoothstep(0.0, 0.32, _phase)) if _pending_day >= 0 else _part
	_paint.set_shader_parameter("part", fill)
	_paint.set_shader_parameter("extent", bar.size)
	_paint.set_shader_parameter("fill", colors.reward.lerp(colors.success, expand))
