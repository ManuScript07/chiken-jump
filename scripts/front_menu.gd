class_name FrontMenu
extends Control

signal page_changed(open: bool)
signal options_changed
signal action_requested
signal action_feedback(direction: int)

const ROWS := [&"PLAY", &"CUSTOMIZE", &"STATS", &"SETTINGS", &"ABOUT"]
@export var palette: MenuPalette = preload("res://assets/menu_green.tres"):
	set(value):
		palette = value
		if is_node_ready():
			_apply_palette()

var page: StringName = &""
var options: PlayerOptions
var progress: CourseProgress
var courses: Array[RunMode]
var record: ArcadeRecord
var heading: SculptedLabel
var preview := SquareAvatar.new()
var checker := ShaderMaterial.new()
var shade := ColorRect.new()
var ink := MenuLettering.material()
var marker := SelectionMarker.new()
var words: Array[SculptedLabel] = []
var hit_rows: Array[TapTarget] = []
var selection := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	checker.shader = preload("res://shaders/menu_checker.gdshader")
	_apply_palette()
	shade.material = checker
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	heading = MenuLettering.label(self, ink)
	add_child(preview)
	preview.hide()
	for i in ROWS.size():
		words.append(MenuLettering.label(self, ink))
		var row := TapTarget.new()
		row.tapped.connect(_tap_row.bind(i))
		hit_rows.append(row)
		add_child(row)
	add_child(marker)

func _apply_palette() -> void:
	checker.set_shader_parameter("light_tile", palette.light_tile)
	checker.set_shader_parameter("dark_tile", palette.dark_tile)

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
		page_changed.emit(true)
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
	page_changed.emit(false)
	page = &""
	relayout()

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
	shade.visible = not page.is_empty()
	heading.visible = true
	if page.is_empty():
		MenuLettering.place(heading, tr(&"GAME_TITLE"), Vector2(center, safe.position.y + safe.size.y * 0.083), 56 * factor, colors.title, safe.size.x - 60 * factor)
	else:
		MenuLettering.place(heading, tr(page), Vector2(center, safe.position.y + safe.size.y * 0.15), 46 * factor, colors.title, safe.size.x - 60 * factor)
	preview.visible = page == &"CUSTOMIZE"
	if preview.visible:
		preview.face = PlayerOptions.COLORS[options.skin]
		preview.position = Vector2(center, safe.position.y + safe.size.y * 0.31)
		preview.scale = Vector2.ONE * 3.2 * factor
		preview.queue_redraw()
	var top := safe.position.y + safe.size.y * (0.46 if preview.visible else 0.30)
	var bottom := minf(safe.position.y + safe.size.y * 0.61, layout.controls_top - 70 * factor)
	if page.is_empty():
		top = safe.position.y + safe.size.y * 0.16
		bottom = safe.position.y + safe.size.y * 0.363
	var rows := _rows()
	var space := (bottom - top) / (rows.size() - 1)
	for i in words.size():
		words[i].visible = i < rows.size()
		hit_rows[i].visible = i < rows.size() and _selectable(i)
		if i >= rows.size():
			continue
		var point := Vector2(center, top + i * space)
		var font_size := 49.0 if i == selection else 40.0
		if page.is_empty():
			font_size = 39.0 if i == selection else 31.0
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
