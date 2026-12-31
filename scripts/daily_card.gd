class_name DailyCard
extends Control
## The task of the day under the main menu. Nothing to press, it pays itself.

const HEIGHT := 86.0
const BAR := Vector2(236, 9)
var caption := PickerLabel.new()
var goal := PickerLabel.new()
var reward := CoinCount.new()
var _bar := Rect2()
var _part := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink := MenuLettering.material()
	for label: PickerLabel in [caption, goal]:
		label.material = ink
		add_child(label)
	reward.prefix = "+"
	add_child(reward)

func layout(progress: CourseProgress, center: Vector2, factor: float, width: float) -> void:
	progress.refresh_day()
	var kind := DailyTask.kind(progress.daily_day)
	var total := DailyTask.goal(progress.daily_day)
	var done := progress.daily_done
	var colors := GameArt.PALETTE
	_part = 1.0 if done else clampf(float(progress.daily_count) / total, 0.0, 1.0)
	MenuLettering.place(caption, tr(&"DAILY"), center + Vector2.UP * 29.0 * factor, 21.0 * factor, colors.locked_light, width)
	var text := tr(&"DAILY_DONE") if done else tr("DAILY_" + kind).format({"count": mini(progress.daily_count, total), "total": total})
	MenuLettering.place(goal, text, center, 27.0 * factor, colors.text, width)
	# The bar and the reward are centered together.
	reward.visible = not done
	reward.show_amount(DailyTask.REWARD)
	reward.place(Vector2.ZERO, 23.0 * factor)
	var gap := 12.0 * factor
	var both := BAR.x * factor + (0.0 if done else gap + reward.width())
	var row := center + Vector2.DOWN * 31.0 * factor
	_bar = Rect2(row - Vector2(both * 0.5, BAR.y * 0.5 * factor), BAR * factor)
	reward.place(row + Vector2.RIGHT * both * 0.5, 23.0 * factor)
	queue_redraw()

func _draw() -> void:
	var colors := GameArt.PALETTE
	_capsule(_bar.grow(_bar.size.y * 0.24), colors.letter_outline)
	_capsule(_bar, colors.meter_slot)
	if _part > 0.0:
		_capsule(Rect2(_bar.position, Vector2(maxf(_bar.size.y, _bar.size.x * _part), _bar.size.y)), colors.reward)

func _capsule(box: Rect2, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(ceili(box.size.y * 0.5))
	style.corner_detail = 6
	draw_style_box(style, box)
