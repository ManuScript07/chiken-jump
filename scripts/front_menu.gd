class_name FrontMenu
extends Control

signal options_changed
signal action_requested
signal action_feedback(direction: int)

const ROWS := [&"PLAY", &"CUSTOMIZE", &"STATS", &"SETTINGS", &"ABOUT"]
@export var palette: MenuPalette = preload("res://assets/menu_backdrop.tres"):
	set(value):
		palette = value
		if is_node_ready():
			_apply_palette()

var page: StringName = &""
var options: PlayerOptions
var progress: CourseProgress
var courses: Array[RunMode]
var record: ArcadeRecord
var lettering := Control.new()
var page_fade: Tween
var heading: SculptedLabel
var preview := SquareAvatar.new()
var backdrop := ShaderMaterial.new()
var shade := ColorRect.new()
var ink := MenuLettering.material()
var marker := SelectionMarker.new()
var words: Array[SculptedLabel] = []
var hit_rows: Array[TapTarget] = []
var selection := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.shader = preload("res://shaders/menu_backdrop.gdshader")
	_apply_palette()
	shade.material = backdrop
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	lettering.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lettering)
	heading = MenuLettering.label(lettering, ink)
	lettering.add_child(preview)
	preview.hide()
	for i in ROWS.size():
		words.append(MenuLettering.label(lettering, ink))
		var row := TapTarget.new()
		row.tapped.connect(_tap_row.bind(i))
		hit_rows.append(row)
		add_child(row)
	lettering.add_child(marker)

func _apply_palette() -> void:
	backdrop.set_shader_parameter("lit_color", palette.lit_color)
	backdrop.set_shader_parameter("base_color", palette.base_color)

func bind_profile(settings: PlayerOptions, results: CourseProgress, catalog: Array[RunMode], arcade: ArcadeRecord) -> void:
	options = settings
	progress = results
	courses = catalog
	record = arcade

func _tap_row(index: int) -> void:
	if not _selectable(index):
		return
	selection = index
	navigate(0)

func _completed(clean := false) -> int:
	var count := 0
	for course in courses:
		var achieved := progress.clean(course) if clean else progress.best_ms(course) > 0
		if achieved:
			count += 1
	return count

func _selectable(index: int) -> bool:
	match page:
		&"STATS", &"ABOUT": return index == 3
		&"CUSTOMIZE": return index == 0 or index == 2
	return true

func navigate(direction: int) -> void:
	action_feedback.emit(direction)
	if direction != 0:
		var count := _rows().size()
		selection = posmod(selection + direction, count)
		while not _selectable(selection):
			selection = posmod(selection + direction, count)
	elif page == &"":
		if selection == 0:
			action_requested.emit()
			return
		page = ROWS[selection]
		_reveal_page()
		selection = 3 if page in [&"STATS", &"ABOUT"] else 0
	elif page == &"SETTINGS" and selection < PlayerOptions.SWITCHES.size():
		var key: StringName = PlayerOptions.SWITCHES[selection]
		options.enabled[key] = not options.enabled[key]
		_save_options()
	elif page == &"CUSTOMIZE" and selection == 0:
		var unlocked := mini(PlayerOptions.COLORS.size(), 1 + _completed())
		options.skin = (options.skin + 1) % unlocked
		_save_options()
		preview.rotation = -0.22
		create_tween().tween_property(preview, "rotation", 0.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		close_page()
		return
	relayout()

func _save_options() -> void:
	options.save()
	options_changed.emit()

func close_page() -> void:
	if page.is_empty():
		return
	selection = ROWS.find(page)
	page = &""
	_reveal_page()
	relayout()

func _reveal_page() -> void:
	if page_fade:
		page_fade.kill()
	lettering.modulate.a = 0.0
	page_fade = create_tween().set_trans(Tween.TRANS_SINE)
	page_fade.tween_interval(0.035)
	page_fade.tween_property(lettering, "modulate:a", 1.0, 0.18)

func reset_selection() -> void:
	page = &""
	selection = 0
	relayout()

func _rows() -> PackedStringArray:
	var rows := PackedStringArray()
	match page:
		&"SETTINGS":
			for key in PlayerOptions.SWITCHES:
				rows.append(tr(key) + "  ·  " + tr(&"ON" if options.enabled[key] else &"OFF"))
		&"STATS":
			rows.append(tr(&"TIMED") + "  ·  " + str(record.best))
			rows.append(tr(&"COMPLETED") + "  ·  %d/%d" % [_completed(), courses.size()])
			rows.append(tr(&"FLAWLESS") + "  ·  %d/%d" % [_completed(true), courses.size()])
		&"CUSTOMIZE":
			rows.append(tr(PlayerOptions.SKINS[options.skin]))
			rows.append(tr(&"SKIN_HINT") if _completed() < courses.size() else tr(&"COMPLETED") + "  ·  %d/%d" % [courses.size(), courses.size()])
		&"ABOUT":
			rows.append(tr(&"GAME_TITLE"))
			rows.append("YAP")
			rows.append(tr(&"BUILT_WITH"))
		_:
			for key in ROWS:
				rows.append(tr(key))
			return rows
	rows.append(tr(&"BACK"))
	return rows

func relayout() -> void:
	if not visible:
		return
	shade.size = size
	var safe := MobileLayout.safe_rect(get_viewport())
	var layout := MobileLayout.calculate(size, safe)
	var factor: float = minf(layout.factor, safe.size.y / 900.0)
	var center := safe.get_center().x
	var colors := GameArt.PALETTE
	# Keep the spacing tied to type size, even on tall displays. Nested pages
	# use the first slot for the heading, then three entries and Back.
	var rows := _rows()
	var space := minf(82.0 * factor, safe.size.y * 0.085)
	var first_slot := safe.position.y + safe.size.y * 0.44 - 2.0 * space
	var top := first_slot
	heading.visible = not page.is_empty()
	if heading.visible:
		var header := Vector2(center, first_slot - 0.38 * space)
		MenuLettering.place(heading, tr(page), header, 52.0 * factor, palette.heading_color, safe.size.x - 60 * factor)
		top += space
	preview.visible = page == &"CUSTOMIZE"
	if preview.visible:
		preview.face = PlayerOptions.COLORS[options.skin]
		preview.position = Vector2(center, first_slot + 0.83 * space)
		preview.scale = Vector2.ONE * 3.2 * factor
		preview.queue_redraw()
		top += space
	for i in words.size():
		words[i].visible = i < rows.size()
		hit_rows[i].visible = i < rows.size() and _selectable(i)
		if i >= rows.size():
			continue
		var point := Vector2(center, top + i * space)
		var font_size := 50.0 if i == selection else 44.0
		if preview.visible and i == 1:
			font_size = 24.0
		var face := colors.accent if i == selection else colors.text
		MenuLettering.place(words[i], rows[i], point, minf(font_size * factor, space * (0.78 if i == selection else 0.65)), face, safe.size.x - 90 * factor)
		hit_rows[i].position = Vector2(safe.position.x + 30 * factor, point.y - space * 0.5)
		hit_rows[i].size = Vector2(safe.size.x - 60 * factor, space)
	marker.mark(words[selection], factor)

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		relayout()
