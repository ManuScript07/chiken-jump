class_name ModeMenu
extends Control


var ink := MenuLettering.material()
var marker := SelectionMarker.new()
var heading: SculptedLabel
var mode_name: SculptedLabel
var caption: SculptedLabel
var record_digits: SculptedLabel
var mode: CourseCard
var chapter: CampaignChapter
var lock := ChapterLock.new()
var trail_clip := Control.new()
var failed := false
var locked := false
var configured := false
var trail := CourseTrail.new()
var course_index := -1
var progress: CourseProgress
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
	for label: SculptedLabel in [heading, mode_name, caption, record_digits]:
		label.live_first_frame = true
	add_child(marker)
	trail_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trail_clip.clip_contents = true
	add_child(trail_clip)
	trail_clip.add_child(trail)
	add_child(lock)
	trail.hide()

func reset_motion() -> void:
	trail.reset_motion()

func show_mode(value: CourseCard, group: CampaignChapter, results: CourseProgress, record: int) -> void:
	trail.clear()
	course_index = -1
	mode = value
	chapter = group
	progress = results
	locked = group != null and not group.unlocked(results.stars)
	failed = false
	configured = true
	best = record
	relayout()

func show_course(card: CourseCard, index: int, results: CourseProgress) -> void:
	progress = results
	course_index = index
	mode = card
	locked = false
	failed = false
	trail.select(index)
	configured = true
	relayout()

func show_failure() -> void:
	failed = true
	relayout()

func relayout() -> void:
	if not configured:
		return
	var safe := MobileLayout.safe_rect(get_viewport())
	var layout := MobileLayout.calculate(size, safe)
	factor = minf(layout.menu_factor, safe.size.y / 960.0)
	var colors := GameArt.PALETTE
	var origin := Vector2(safe.get_center().x, safe.position.y)
	var width := safe.size.x - 85.0 * factor
	var in_course := course_index >= 0
	heading.visible = not in_course
	lock.set_locked(locked and not failed)
	if in_course:
		trail.layout(trail_clip, origin + Vector2.DOWN * colors.trail_top * factor, safe.size.x, minf(factor, safe.size.x / 540.0))
	else:
		heading.configure(tr(&"MODE"), 28.0 * factor, colors.title)
		heading.position = safe.position + Vector2(27.0, 51.0) * factor - Vector2.DOWN * heading.size.y * 0.5

	# Use the lowercase body, since descenders and accents move the mesh bounds.
	var title: StringName = &"BACK" if not mode else mode.title_key
	if chapter and not in_course and mode:
		title = chapter.title_key
	var center := origin + Vector2.DOWN * colors.picker_title_y * factor
	MenuLettering.place(mode_name, tr(title), center, 50.0 * factor, colors.accent, width)
	mode_name.position.y = center.y - mode_name.optical_center_y()
	marker.mark(mode_name, factor, true)

	caption.visible = mode != null and not lock.visible
	record_digits.hide()
	if lock.visible:
		lock.position = origin + Vector2.DOWN * colors.picker_lock_y * factor
		lock.scale = Vector2.ONE * colors.picker_lock_scale * factor
		_layout_result(origin + Vector2.DOWN * colors.picker_goal_y * factor, width)
	elif mode:
		var hint := &"COURSE_COUNT" if chapter and not in_course else mode.hint_key
		var point := origin + Vector2.DOWN * colors.picker_hint_y * factor
		MenuLettering.place(caption, tr(&"LOAD_FAILED" if failed else hint), point, 27.0 * factor, colors.text, width)
		if not failed:
			_layout_result(origin + Vector2.DOWN * colors.picker_score_y * factor, width)
	queue_redraw()

func _layout_result(center: Vector2, width: float) -> void:
	var colors := GameArt.PALETTE
	if course_index >= 0:
		var ms := progress.best_ms(mode)
		if ms > 0:
			record_digits.show()
			var result := tr(&"RECORD") + "  " + CourseProgress.format_time(ms)
			MenuLettering.place(record_digits, result, center, 26.0 * factor, colors.title, width)
	elif not chapter or locked:
		record_digits.show()
		var amount := str(best)
		if locked:
			amount = tr(&"COURSE_SCORE").format({"count": progress.stars, "total": chapter.required_stars})
		var radius := 16.0 * factor
		MenuLettering.place(record_digits, amount, center - Vector2.RIGHT * radius, 36.0 * factor, colors.text, width - radius * 2.0)
		badge_center = Vector2(record_digits.get_rect().end.x + radius, center.y)

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		relayout()

func _process(delta: float) -> void:
	if configured and visible and course_index < 0 and record_digits.visible:
		star_clock = fposmod(star_clock + delta * 2.4, TAU)
		queue_redraw()

func _draw() -> void:
	if configured and course_index < 0 and record_digits.visible:
		GameArt.draw_star(self, badge_center, 16.0 * factor, sin(star_clock))
