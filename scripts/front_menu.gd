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
var shelf: Array[SquareAvatar] = []
var backdrop := ShaderMaterial.new()
var shade := ColorRect.new()
var skyline := MenuSkyline.new()
var ink := MenuLettering.material()
var row_ink := MenuLettering.relief_material()
var plate_ink := MenuLettering.relief_material(true)
var plate := ActionPlate.new()
var words: Array[SculptedLabel] = []
var values: Array[SculptedLabel] = []
var switches: Array[MenuSwitch] = []
var stars: Array[StarBadge] = []
var selection := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.shader = preload("res://shaders/menu_backdrop.gdshader")
	shade.material = backdrop
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	add_child(skyline)
	_apply_palette()
	lettering.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lettering)
	heading = MenuLettering.label(lettering, ink)
	heading.surface_material.set_shader_parameter("side_dark", GameArt.PALETTE.title_side_dark)
	heading.surface_material.set_shader_parameter("side_light", GameArt.PALETTE.title_side_light)
	lettering.add_child(preview)
	for color in PlayerOptions.COLORS:
		var cube := SquareAvatar.new()
		cube.face = color
		lettering.add_child(cube)
		shelf.append(cube)
	lettering.add_child(plate)
	for i in ROWS.size():
		words.append(MenuLettering.label(lettering, row_ink))
	for i in PlayerOptions.SWITCHES.size():
		values.append(MenuLettering.label(lettering, ink))
		var toggle := MenuSwitch.new()
		lettering.add_child(toggle)
		switches.append(toggle)
	for i in 2:
		var star := StarBadge.new()
		lettering.add_child(star)
		stars.append(star)

func _apply_palette() -> void:
	backdrop.set_shader_parameter("wall_color", palette.wall_color)
	backdrop.set_shader_parameter("wall_alt_color", palette.wall_alt_color)
	backdrop.set_shader_parameter("glow_color", palette.glow_color)
	backdrop.set_shader_parameter("floor_color", palette.floor_color)
	backdrop.set_shader_parameter("floor_far_color", palette.floor_far_color)
	backdrop.set_shader_parameter("horizon", palette.horizon)
	backdrop.set_shader_parameter("checker_columns", float(palette.checker_columns))
	backdrop.set_shader_parameter("checker_speed", palette.checker_speed)
	skyline.tint = palette.shadow_color
	skyline.reflection = Color(palette.shadow_color, 0.42)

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
		plate.hero.face = PlayerOptions.COLORS[options.skin]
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
	plate.reset()
	page_fade.tween_interval(0.035)
	page_fade.tween_property(lettering, "modulate:a", 1.0, 0.18)

func reset_selection() -> void:
	page = &""
	selection = 0
	plate.reset()
	relayout()

func _rows() -> PackedStringArray:
	var rows := PackedStringArray()
	match page:
		&"SETTINGS":
			for key in PlayerOptions.SWITCHES:
				rows.append(tr(key))
		&"STATS":
			for key in [&"BEST_RUN", &"COMPLETED", &"TOTAL_STARS"]:
				rows.append(tr(key))
		&"CUSTOMIZE":
			rows.append(tr(PlayerOptions.SKINS[options.skin]))
			rows.append(tr(&"SKIN_HINT") if progress.completed(courses) < PlayerOptions.COLORS.size() - 1 else tr(&"ALL_COLORS"))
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
	backdrop.set_shader_parameter("height_ratio", size.y / maxf(size.x, 1.0))
	var safe := MobileLayout.safe_rect(get_viewport())
	var layout := MobileLayout.calculate(size, safe)
	var factor: float = minf(layout.menu_factor, safe.size.y / 900.0)
	var center := safe.get_center().x
	skyline.position = Vector2(center, size.y * palette.horizon)
	skyline.scale = Vector2.ONE * 84.0 * minf(factor, size.x / 540.0)
	var home := page.is_empty()
	# Keep the spacing tied to type size, even on tall displays. Nested pages
	# use the first slot for the heading, then three entries and Back.
	var rows := _rows()
	var space := minf(82.0 * factor, safe.size.y * 0.085)
	var first_slot := safe.position.y + safe.size.y * 0.44 - 2.0 * space
	var top := first_slot
	var customize := page == &"CUSTOMIZE"
	if home:
		var logo := Vector2(center, lerpf(safe.position.y, first_slot, 0.5))
		MenuLettering.place(heading, tr(&"GAME_TITLE"), logo, 78.0 * factor, GameArt.PALETTE.title, safe.size.x * 0.8)
	else:
		var header := Vector2(center, first_slot - 0.38 * space)
		MenuLettering.place(heading, tr(page), header, 54.0 * factor, GameArt.PALETTE.title, safe.size.x - 60 * factor)
		top += space * (2.0 if customize else 1.0)
	preview.visible = customize
	if customize:
		preview.face = PlayerOptions.COLORS[options.skin]
		preview.position = Vector2(center, first_slot + 0.83 * space)
		preview.scale = Vector2.ONE * 3.2 * factor
		preview.queue_redraw()
	_layout_shelf(customize, Vector2(center, top + space), factor)
	# Leave room for the step and the cube on both sides, so that a selected
	# word never moves away from the center.
	var width := safe.size.x - 2.0 * (ActionPlate.PADDING + ActionPlate.STEP.x + 8.0) * factor
	var font_size := minf(ActionPlate.TYPE_SIZE * factor, space * 0.65)
	for i in words.size():
		var word := words[i]
		word.visible = i < rows.size()
		if not word.visible:
			continue
		var point := Vector2(center, top + i * space)
		var row_size := font_size
		if page == &"STATS" and i < values.size():
			row_size *= 0.84
		if customize and i == 1:
			point.y += 0.62 * space
			row_size = 24.0 * factor
		elif customize and i == 2:
			point.y += 0.35 * space
		word.material = plate_ink if i == selection else row_ink
		word.relief_size = row_size
		MenuLettering.place_row(word, rows[i], point, row_size, GameArt.PALETTE.accent_text if i == selection else GameArt.PALETTE.text, width)
	var row := _layout_values(Vector2(center, top), safe.size.x, width, space, font_size, factor)
	plate.mark(words[selection], row if selection < values.size() else Vector2.ZERO)

## Name on the left, state or number on the right. Returns the edges of a selectable row.
func _layout_values(origin: Vector2, safe_width: float, limit: float, space: float, font_size: float, factor: float) -> Vector2:
	var settings := page == &"SETTINGS"
	var stats := page == &"STATS"
	var column := minf(safe_width - 60.0 * factor, 420.0 * factor) if stats else minf(limit, 352.0 * factor)
	var numbers: Array[String] = []
	if stats:
		numbers = [str(record.best), "%d/%d" % [progress.completed(courses), courses.size()], str(progress.stars)]
	for star in stars:
		star.visible = stats
	for i in values.size():
		values[i].visible = stats
		switches[i].visible = settings
		if not settings and not stats:
			continue
		var middle := origin.y + i * space
		words[i].position.x = origin.x - column * 0.5 - 5.0
		var edge := origin.x + column * 0.5
		if settings:
			var point := Vector2(edge - MenuSwitch.SIZE.x * 0.5 * factor, words[i].position.y + words[i].optical_center_y())
			switches[i].show_state(options.enabled[PlayerOptions.SWITCHES[i]], point, factor, switches[i].visible and page_fade != null and not page_fade.is_running())
			continue
		var radius := 17.0 * factor
		if i != 1:
			stars[mini(i, 1)].place(Vector2(edge - radius, middle), radius)
			edge -= 2.0 * radius + 5.0 * factor
		MenuLettering.place_row(values[i], numbers[i], Vector2(origin.x, middle), font_size * 0.9, GameArt.PALETTE.reward, column * 0.38)
		values[i].position.x = edge - values[i].size.x + 5.0
	if not settings:
		return Vector2.ZERO
	var reach := column * 0.5 + ActionPlate.PADDING * factor
	return Vector2(origin.x - reach, origin.x + reach)

func _layout_shelf(shown: bool, center: Vector2, factor: float) -> void:
	var unlocked := mini(shelf.size(), 1 + progress.completed(courses)) if shown else 0
	for i in shelf.size():
		var cube := shelf[i]
		cube.visible = shown
		if not shown:
			continue
		cube.position = center + Vector2((i - (shelf.size() - 1) * 0.5) * 52.0 * factor, -0.1 * 82.0 * factor)
		cube.scale = Vector2.ONE * factor * (1.25 if i == options.skin else 0.95)
		cube.face = PlayerOptions.COLORS[i] if i < unlocked else palette.shadow_color
		cube.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		relayout()
