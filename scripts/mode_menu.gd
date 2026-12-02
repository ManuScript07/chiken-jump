class_name ModeMenu
extends Control

signal navigate_requested(direction: int)
signal back_requested

var ink := MenuLettering.material()
var marker := SelectionMarker.new()
var navigation := NavigationKeys.new()
var back_target := TapTarget.new()
var back_arrow: SculptedLabel
var heading: SculptedLabel
var mode_name: SculptedLabel
var caption: SculptedLabel
var record_digits: SculptedLabel
var mode: RunMode
var best := 0
var star_clock := 0.0
var badge_center := Vector2.ZERO
var factor := 1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	back_arrow = MenuLettering.label(self, ink)
	heading = MenuLettering.label(self, ink)
	mode_name = MenuLettering.label(self, ink)
	caption = MenuLettering.label(self, ink, 0.15)
	record_digits = MenuLettering.label(self, ink, 0.15)
	add_child(marker)
	add_child(back_target)
	back_target.tapped.connect(back_requested.emit)
	add_child(navigation)
	navigation.pressed.connect(navigate_requested.emit)

func show_mode(value: RunMode, record: int) -> void:
	mode = value
	best = record
	relayout()

func relayout() -> void:
	if mode == null:
		return
	var safe := MobileLayout.safe_rect(get_viewport())
	var layout := MobileLayout.calculate(size, safe)
	factor = layout.factor
	var nav_y := safe.position.y + 51.0 * factor
	var left := safe.position.x + 27.0 * factor
	back_arrow.configure("", 22.0 * factor, MenuLettering.CAPTION_INK, -1)
	back_arrow.position = Vector2(left, nav_y) - Vector2(0, back_arrow.size.y * 0.5)
	heading.configure(tr(&"MODE"), 28.0 * factor, MenuLettering.TITLE_INK)
	heading.position = Vector2(back_arrow.get_rect().end.x + 8.0 * factor, nav_y - heading.size.y * 0.5)
	back_target.tooltip_text = tr(&"BACK")
	back_target.position = Vector2(left - 8.0 * factor, nav_y - 27.0 * factor)
	back_target.size = Vector2(heading.get_rect().end.x - left + 18.0 * factor, 54.0 * factor)
	var focal_point := Vector2(safe.get_center().x, safe.position.y + safe.size.y * 0.275)
	MenuLettering.place(mode_name, tr(mode.title_key), focal_point, 47.0 * factor, MenuLettering.SELECTED_INK, safe.size.x - 85.0 * factor)
	marker.mark(mode_name, factor, true)
	var subheading := focal_point + Vector2(0, 54.0 * factor)
	MenuLettering.place(caption, tr(mode.caption_key), subheading, 29.0 * factor, MenuLettering.CAPTION_INK)
	record_digits.visible = mode != null and mode.is_timed()
	if mode != null and mode.is_timed():
		record_digits.configure(str(best), 29.0 * factor, MenuLettering.SCORE_INK)
		var total_width := caption.size.x + record_digits.size.x + 37.0 * factor
		caption.position.x = subheading.x - total_width * 0.5
		record_digits.position = Vector2(caption.get_rect().end.x, caption.position.y)
		badge_center = Vector2(record_digits.get_rect().end.x + 15.0 * factor, subheading.y)
	navigation.layout(layout)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		relayout()

func _process(delta: float) -> void:
	if visible and mode != null and mode.is_timed():
		star_clock = fposmod(star_clock + delta * 2.4, TAU)
		queue_redraw()

func _draw() -> void:
	if mode != null and mode.is_timed():
		GameArt.draw_star(self, badge_center, 14.0 * factor, sin(star_clock))
