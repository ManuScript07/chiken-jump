class_name ModeMenu
extends Control


var ink := MenuLettering.material()
var marker := SelectionMarker.new()
var heading: SculptedLabel
var mode_name: SculptedLabel
var caption: SculptedLabel
var record_digits: SculptedLabel
var mode: RunMode
var configured := false
var transition: Tween
var course_index := -1
var catalog: Array[RunMode]
var progress: CourseProgress
var trail_center: Vector2
var best := 0
var star_clock := 0.0
var badge_center := Vector2.ZERO
var factor := 1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading = MenuLettering.label(self, ink)
	mode_name = MenuLettering.label(self, ink)
	caption = MenuLettering.label(self, ink, 0.15)
	record_digits = MenuLettering.label(self, ink, 0.15)
	add_child(marker)

# Fade the cached lettering before replacing its mesh. Keep the keys fixed.
func transition_to(update: Callable, direction: int) -> void:
	if transition:
		transition.kill()
	var travel := 32.0 * factor * direction
	transition = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	transition.tween_property(self, "modulate:a", 0.0, 0.115)
	transition.parallel().tween_property(self, "position:x", -travel, 0.115)
	transition.tween_callback(_replace.bind(travel, update))
	transition.tween_interval(0.035)
	transition.tween_property(self, "modulate:a", 1.0, 0.225)
	transition.parallel().tween_property(self, "position:x", 0.0, 0.225).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _replace(travel: float, update: Callable) -> void:
	position.x = travel
	update.call()

func reset_motion() -> void:
	if transition:
		transition.kill()
	position.x = 0.0
	modulate.a = 1.0

func show_mode(value: RunMode, record: int) -> void:
	course_index = -1
	mode = value
	configured = true
	best = record
	relayout()

func show_course(courses: Array[RunMode], index: int, results: CourseProgress) -> void:
	catalog = courses
	progress = results
	course_index = index
	mode = catalog[index]
	configured = true
	relayout()

func _layout_course(safe: Rect2) -> void:
	var center := safe.get_center().x
	var top := safe.position.y
	var unit := minf(factor, safe.size.y / 960.0)
	var colors := GameArt.PALETTE
	var width := safe.size.x - 70.0 * unit
	MenuLettering.place(heading, tr(&"LEVEL_NUMBER").format({"n": course_index + 1}), Vector2(center, top + 55 * unit), 27 * unit, colors.title)
	trail_center = Vector2(center, top + 106 * unit)
	MenuLettering.place(mode_name, tr(mode.course_name), Vector2(center, top + 177 * unit), 50 * unit, colors.accent, width)
	marker.mark(mode_name, unit, true)
	caption.show()
	MenuLettering.place(caption, tr(mode.course_hint), Vector2(center, top + 236 * unit), 27 * unit, colors.text, width)
	var ms := progress.best_ms(mode)
	record_digits.visible = ms > 0
	if ms > 0:
		var result := tr(&"RECORD") + "  " + CourseProgress.format_time(ms)
		MenuLettering.place(record_digits, result, Vector2(center, top + 283 * unit), 26 * unit, colors.title, width)
	queue_redraw()

func relayout() -> void:
	if not configured:
		return
	var safe := MobileLayout.safe_rect(get_viewport())
	var layout := MobileLayout.calculate(size, safe)
	factor = layout.factor
	if course_index >= 0:
		_layout_course(safe)
		return
	var colors := GameArt.PALETTE
	var nav_y := safe.position.y + 51.0 * factor
	var left := safe.position.x + 27.0 * factor
	heading.configure(tr(&"MODE"), 28.0 * factor, colors.title)
	heading.position = Vector2(left, nav_y - heading.size.y * 0.5)
	var focal_point := Vector2(safe.get_center().x, safe.position.y + safe.size.y * 0.275)
	var lift := 3.0 * factor
	MenuLettering.place(mode_name, tr(mode.title_key if mode != null else &"BACK"), focal_point - Vector2(0, lift), 47.0 * factor, colors.accent, safe.size.x - 85.0 * factor)
	marker.mark(mode_name, factor, true, lift)
	var subheading := focal_point + Vector2(0, 54.0 * factor)
	caption.visible = mode != null
	record_digits.visible = mode != null and mode.is_timed()
	if caption.visible:
		MenuLettering.place(caption, tr(mode.caption_key), subheading, 29.0 * factor, colors.text)
	if record_digits.visible:
		var record_center := subheading + Vector2(0, 34.0 * factor)
		MenuLettering.place(record_digits, str(best), record_center - Vector2(14.0 * factor, 0), 33.0 * factor, colors.text)
		badge_center = Vector2(record_digits.get_rect().end.x + 14.0 * factor, record_center.y)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		relayout()

func _process(delta: float) -> void:
	if visible and mode != null and mode.is_timed():
		star_clock = fposmod(star_clock + delta * 2.4, TAU)
		queue_redraw()

func _draw() -> void:
	if course_index >= 0:
		var spacing := minf(49.0 * factor, size.x * 0.82 / catalog.size())
		var step := Vector2(spacing, 0)
		var start := trail_center - step * (catalog.size() - 1) * 0.5
		draw_line(start, start + step * (catalog.size() - 1), Color("99546c"), 4 * factor, true)
		for i in catalog.size():
			var point := start + step * i
			var radius := (14.0 if i == course_index else 10.0) * factor
			draw_circle(point + Vector2.DOWN * 3 * factor, radius + 1.5 * factor, Color("602e46"), true, -1, true)
			draw_circle(point, radius, GameArt.PALETTE.accent if i == course_index else GameArt.PALETTE.text, true, -1, true)
			if progress.clean(catalog[i]):
				GameArt.draw_star(self, point, 12 * factor, 0)
			elif progress.best_ms(catalog[i]) > 0:
				draw_circle(point, radius * 0.58, Color("13af96"), true, -1, true)
		return
	if mode != null and mode.is_timed():
		GameArt.draw_star(self, badge_center, 14.0 * factor, sin(star_clock))
