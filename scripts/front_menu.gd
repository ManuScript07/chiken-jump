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
var courses: Array[CourseCard]
var record: ArcadeRecord
var lettering := Control.new()
var page_fade: Tween
var heading: SculptedLabel
var preview := SquareAvatar.new()
var backdrop := ShaderMaterial.new()
var shade := ColorRect.new()
var ink := MenuLettering.material()
var home_ink := MenuLettering.home_material(false)
var home_selected_ink := MenuLettering.home_material(true)
var marker := SelectionMarker.new()
var words: Array[SculptedLabel] = []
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
	lettering.add_child(marker)

func _apply_palette() -> void:
	backdrop.set_shader_parameter("lit_color", palette.lit_color)
	backdrop.set_shader_parameter("base_color", palette.base_color)
	backdrop.set_shader_parameter("home_base_color", palette.home_base_color)
	backdrop.set_shader_parameter("home_alt_color", palette.home_alt_color)
	backdrop.set_shader_parameter("checker_columns", float(palette.checker_columns))
	backdrop.set_shader_parameter("checker_speed", palette.checker_speed)

func bind_profile(settings: PlayerOptions, results: CourseProgress, catalog: Array[CourseCard], arcade: ArcadeRecord) -> void:
	options = settings
	progress = results
	courses = catalog
	record = arcade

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
		var unlocked := mini(PlayerOptions.COLORS.size(), 1 + progress.completed(courses))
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
			rows.append(tr(&"COMPLETED") + "  ·  %d/%d" % [progress.completed(courses), courses.size()])
			rows.append(tr(&"TOTAL_STARS").format({"count": progress.stars}))
		&"CUSTOMIZE":
			rows.append(tr(PlayerOptions.SKINS[options.skin]))
			rows.append(tr(&"SKIN_HINT") if progress.completed(courses) < PlayerOptions.COLORS.size() - 1 else tr(&"COMPLETED") + "  ·  %d/%d" % [progress.completed(courses), courses.size()])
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
	var home := page.is_empty()
	backdrop.set_shader_parameter("home", home)
	backdrop.set_shader_parameter("height_ratio", size.y / maxf(size.x, 1.0))
	var safe := MobileLayout.safe_rect(get_viewport())
	var layout := MobileLayout.calculate(size, safe)
	var factor: float = minf(layout.menu_factor, safe.size.y / 900.0)
	var center := safe.get_center().x
	var colors := GameArt.PALETTE
	var selected_ink := colors.home_selection if home else colors.accent
	var normal_ink := colors.title if home else colors.text
	var selected_size := 52.5 if home else 50.0
	var active_material := home_selected_ink if home else ink
	var normal_material := home_ink if home else ink
	# Keep the spacing tied to type size, even on tall displays. Nested pages
	# use the first slot for the heading, then three entries and Back.
	var rows := _rows()
	var space := minf(82.0 * factor, safe.size.y * 0.085)
	var first_slot := safe.position.y + safe.size.y * 0.44 - 2.0 * space
	var top := first_slot
	heading.visible = not home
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
		if i >= rows.size():
			continue
		var point := Vector2(center, top + i * space)
		words[i].material = active_material if i == selection else normal_material
		words[i].relief_size = minf(selected_size * factor, space * 0.78) if home else 0.0
		var font_size := selected_size if i == selection else 44.0
		if preview.visible and i == 1:
			font_size = 24.0
		var face := selected_ink if i == selection else normal_ink
		MenuLettering.place(words[i], rows[i], point, minf(font_size * factor, space * (0.78 if i == selection else 0.65)), face, safe.size.x - 90 * factor)
	for arrow in marker.arrows:
		arrow.material = home_selected_ink if home else marker.ink
		arrow.relief_size = SelectionMarker.ARROW_SIZE * factor if home else 0.0
	marker.mark(words[selection], factor)

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		relayout()
