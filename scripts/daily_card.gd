class_name DailyCard
extends Control
## The task of the day under the main menu. Nothing to press, it pays itself.

const HEIGHT := 86.0
const BAR := Vector2(236, 13)
const DONE_BAR := Vector2(236, 36)
const BAR_BORDER := 2.2
const TYPE := 23.0
var caption := PickerLabel.new()
var goal := PickerLabel.new()
var reward := CoinCount.new()
var bar := ColorRect.new()
var _paint := ShaderMaterial.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink := MenuLettering.material()
	for label: PickerLabel in [caption, goal]:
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
	var colors := GameArt.PALETTE
	size = Vector2(width, HEIGHT * factor)
	position = center - size * 0.5
	var middle := size * 0.5
	MenuLettering.place(caption, tr(&"DAILY"), middle + Vector2.UP * 29.0 * factor, 21.0 * factor, colors.locked_light, width)
	var text := tr(&"DAILY_COMPLETE") if done else tr("DAILY_" + kind).format({"count": mini(progress.daily_count, total), "total": total})
	var label_center := middle + Vector2.DOWN * 9.0 * factor if done else middle
	MenuLettering.place(goal, text, label_center, (23.0 if done else 27.0) * factor, colors.text, width)
	# The bar and the reward are centered together.
	reward.visible = not done
	reward.show_amount(DailyTask.REWARD)
	reward.place(Vector2.ZERO, TYPE * factor)
	var both := BAR.x * factor + (0.0 if done else 12.0 * factor + reward.size.x)
	var row := middle + Vector2(-both * 0.5, (9.0 if done else 31.0) * factor)
	bar.size = (DONE_BAR if done else BAR) * factor
	_paint.set_shader_parameter("fill", colors.success if done else colors.reward)
	bar.position = row + Vector2.UP * bar.size.y * 0.5
	reward.place(row + Vector2.RIGHT * both, TYPE * factor)
	_paint.set_shader_parameter("extent", bar.size)
	_paint.set_shader_parameter("border", BAR_BORDER * factor)
	_paint.set_shader_parameter("part", 1.0 if done else clampf(float(progress.daily_count) / total, 0.0, 1.0))
