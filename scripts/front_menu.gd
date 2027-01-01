class_name FrontMenu
extends Control

signal options_changed
signal action_requested
signal action_feedback(direction: int)
signal item_bought
signal copy_requested

const ROWS := [&"PLAY", &"CUSTOMIZE", &"STATS", &"SETTINGS", &"ABOUT"]
const WARDROBE_ROWS := [&"WARDROBE_LOOK", &"WARDROBE_TRAIL", &"WARDROBE_LANDING"]
const SETTING_ROWS := PlayerOptions.SWITCHES + [&"LANGUAGE"]
const STAT_ROWS := [&"BEST_RUN", &"GHOST_RUN", &"COMPLETED", &"TOTAL_STARS", &"TOTAL_JUMPS", &"PLAY_TIME"]
const STAT_SIGNS := [SignBadge.Sign.CUP, SignBadge.Sign.GHOST, SignBadge.Sign.FLAG, SignBadge.Sign.STAR, SignBadge.Sign.JUMP, SignBadge.Sign.CLOCK]
## Back stands in the slot of the last row of the main list on every page.
const BACK_SLOT := 4.0
const PAGE_TIME := 0.2
const PAGE_SHIFT := 34.0
const LOGO := preload("res://assets/branding/yap.svg")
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
var ghost_record: ArcadeRecord
var journal: PlayJournal
var lettering := Control.new()
var page_motion: Tween
var wall_motion: Tween
var heading: SculptedLabel
var stage := HeroStage.new()
var wardrobe := WardrobePage.new()
var wallet := CoinCount.new()
var daily := DailyCard.new()
var backdrop := ShaderMaterial.new()
var shade := ColorRect.new()
var ink := MenuLettering.material()
var row_ink := MenuLettering.relief_material()
var selected_ink := MenuLettering.relief_material(MenuLettering.Role.SELECTED)
var muted_ink := MenuLettering.relief_material(MenuLettering.Role.LOCKED)
var caption_ink := MenuLettering.relief_material(MenuLettering.Role.CAPTION)
var cursor := SelectionMarker.new(SelectionMarker.Way.TOWARD)
var words: Array[SculptedLabel] = []
var values: Array[SculptedLabel] = []
var states: Array[PickerLabel] = []
var signs: Array[SignBadge] = []
var logo := TextureRect.new()
var notes: Array[SculptedLabel] = []
var selection := 0
## The row of the journal on the page about us. It tells how the copy went.
var _journal_row := &"COPY_JOURNAL"
var _walls := PackedColorArray()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.shader = preload("res://shaders/menu_backdrop.gdshader")
	shade.material = backdrop
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_apply_palette()
	lettering.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lettering)
	heading = MenuLettering.label(lettering, ink)
	heading.surface_material.set_shader_parameter("side_dark", GameArt.PALETTE.title_side_dark)
	heading.surface_material.set_shader_parameter("side_light", GameArt.PALETTE.title_side_light)
	stage.jump_speed = 190.0
	stage.rest_time = 3.2
	lettering.add_child(stage)
	lettering.add_child(cursor)
	for i in STAT_ROWS.size() + 1:
		words.append(MenuLettering.label(lettering, row_ink))
	for i in STAT_ROWS.size():
		values.append(MenuLettering.label(lettering, ink))
	for i in SETTING_ROWS.size():
		var state := PickerLabel.new(PickerLabel.Style.TITLE)
		lettering.add_child(state)
		states.append(state)
	for kind: SignBadge.Sign in STAT_SIGNS:
		var badge := SignBadge.new(kind)
		lettering.add_child(badge)
		signs.append(badge)
	var stamp := ShaderMaterial.new()
	stamp.shader = preload("res://shaders/ink_mask.gdshader")
	stamp.set_shader_parameter("ink", GameArt.PALETTE.title)
	stamp.set_shader_parameter("side", GameArt.PALETTE.title_side_dark)
	logo.texture = LOGO
	logo.material = stamp
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lettering.add_child(logo)
	for i in 2:
		notes.append(MenuLettering.label(lettering, ink, 0.16))
	lettering.add_child(daily)
	lettering.add_child(wardrobe)
	wardrobe.closed.connect(_leave_wardrobe)
	wardrobe.worn.connect(_save_options.unbind(1))
	wardrobe.bought.connect(_on_bought.unbind(1))
	# The wallet stays while the pages of the wardrobe change below it.
	add_child(wallet)

func _apply_palette() -> void:
	backdrop.set_shader_parameter("checker_columns", float(palette.checker_columns))
	backdrop.set_shader_parameter("checker_speed", palette.checker_speed)
	_paint_wall(palette.paints(page))

func _paint_wall(paints: PackedColorArray) -> void:
	_walls = paints
	backdrop.set_shader_parameter("wall_color", paints[0])
	backdrop.set_shader_parameter("wall_alt_color", paints[1])
	backdrop.set_shader_parameter("glow_color", paints[2])

func _blend_wall() -> void:
	var from := _walls
	var to := palette.paints(page)
	if wall_motion:
		wall_motion.kill()
	wall_motion = create_tween().set_trans(Tween.TRANS_SINE)
	wall_motion.tween_method(func(weight: float) -> void:
		var mixed := PackedColorArray()
		for i in to.size():
			mixed.append(from[i].lerp(to[i], weight))
		_paint_wall(mixed), 0.0, 1.0, 0.32)

func bind_profile(settings: PlayerOptions, results: CourseProgress, catalog: Array[CourseCard], arcade: ArcadeRecord, ghost: ArcadeRecord) -> void:
	options = settings
	progress = results
	courses = catalog
	record = arcade
	ghost_record = ghost

func bind_confirm_key(key: SculptedKey) -> void:
	cursor.confirm_key = key
	wardrobe.confirm_key = key

func _selectable(index: int) -> bool:
	return page != &"STATS" or index == _rows().size() - 1

func navigate(direction: int) -> void:
	action_feedback.emit(direction)
	if wardrobe.visible:
		wardrobe.navigate(direction)
		return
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
		if page == &"CUSTOMIZE":
			wardrobe.stand_by(options)
		# These two pages are for reading.
		selection = _rows().size() - 1 if page in [&"STATS", &"ABOUT"] else 0
		_turn_page(1)
	elif page == &"SETTINGS" and selection < PlayerOptions.SWITCHES.size():
		var key: StringName = PlayerOptions.SWITCHES[selection]
		options.enabled[key] = not options.enabled[key]
		_save_options()
	elif page == &"SETTINGS" and selection < SETTING_ROWS.size():
		options.next_language()
		_save_options()
		_turn_page(0)
	elif page == &"CUSTOMIZE" and selection < WARDROBE_ROWS.size():
		wardrobe.open(selection as WardrobeItem.Kind, options, progress)
		_turn_page(1)
	elif page == &"ABOUT" and selection < _rows().size() - 1:
		copy_requested.emit()
		return
	else:
		close_page()
		return
	relayout()

func confirm_copy(row: StringName) -> void:
	if page == &"ABOUT":
		_journal_row = row
		relayout()

func _save_options() -> void:
	options.save()
	options_changed.emit()

func _on_bought() -> void:
	wallet.show_amount(progress.coins, true)
	_save_options()
	item_bought.emit()

func _leave_wardrobe() -> void:
	_turn_page(-1)
	relayout()

## One step up: from a turntable to its list, from a page to the main list.
func close_page() -> void:
	if wardrobe.visible:
		wardrobe.close()
		return
	if page.is_empty():
		return
	selection = ROWS.find(page)
	page = &""
	wardrobe.stand_down()
	_turn_page(-1)
	relayout()

func _turn_page(direction: int) -> void:
	_journal_row = &"COPY_JOURNAL"
	_blend_wall()
	cursor.reset()
	stage.restart(stage.rest_time)
	if page_motion:
		page_motion.kill()
	lettering.modulate.a = 0.0
	lettering.position.x = PAGE_SHIFT * direction
	page_motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	page_motion.tween_interval(0.035)
	page_motion.tween_property(lettering, "modulate:a", 1.0, PAGE_TIME)
	page_motion.parallel().tween_property(lettering, "position:x", 0.0, PAGE_TIME)

func reset_selection() -> void:
	page = &""
	selection = 0
	wardrobe.hide()
	wardrobe.stand_down()
	if page_motion:
		page_motion.kill()
	if wall_motion:
		wall_motion.kill()
	lettering.modulate.a = 1.0
	lettering.position.x = 0.0
	_paint_wall(palette.paints(page))
	cursor.reset()
	relayout()

func _rows() -> PackedStringArray:
	var keys: Array = ROWS
	match page:
		&"SETTINGS": keys = SETTING_ROWS + [&"BACK"]
		&"STATS": keys = STAT_ROWS + [&"BACK"]
		&"CUSTOMIZE": keys = WARDROBE_ROWS + [&"BACK"]
		&"ABOUT":
			keys = [&"BACK"]
			if journal != null and not journal.empty:
				keys.push_front(_journal_row)
	var rows := PackedStringArray()
	for key: StringName in keys:
		rows.append(tr(key))
	return rows

## Slots of the rows, counted in steps of the main list.
func _slot(index: int, count: int) -> float:
	if index == count - 1:
		return BACK_SLOT
	match page:
		&"STATS": return index * 3.1 / (count - 2)
		&"CUSTOMIZE": return 1.55 + index * 0.8
		&"ABOUT": return 3.12
	return index

func relayout() -> void:
	if not visible:
		return
	shade.size = size
	backdrop.set_shader_parameter("height_ratio", size.y / maxf(size.x, 1.0))
	var safe := MobileLayout.safe_rect(get_viewport())
	var layout := MobileLayout.calculate(size, safe)
	var factor: float = minf(layout.menu_factor, safe.size.y / 900.0)
	var center := safe.get_center().x
	var home := page.is_empty()
	var open := wardrobe.visible
	wallet.visible = page == &"CUSTOMIZE"
	wallet.place(Vector2(safe.end.x - 26.0 * factor, safe.position.y + 42.0 * factor), 30.0 * factor)
	wallet.show_amount(progress.coins)
	wardrobe.size = size
	wardrobe.relayout()
	# Keep the spacing tied to type size, even on tall displays. The name of the
	# game and the headings of the pages share one place.
	var rows := _rows()
	var space := minf(82.0 * factor, safe.size.y * 0.085)
	var top := safe.position.y + safe.size.y * 0.465 - 2.0 * space
	var title := Vector2(center, lerpf(safe.position.y, top, 0.5))
	heading.visible = not open
	MenuLettering.place_row(heading, tr(&"GAME_TITLE") if home else tr(page), title, (78.0 if home else 56.0) * factor, GameArt.PALETTE.title, safe.size.x * 0.84)
	var width := safe.size.x - 2.0 * (SelectionMarker.REACH + 10.0) * factor
	var font_size := minf(SelectionMarker.TYPE_SIZE * factor, space * 0.65)
	for i in words.size():
		var word := words[i]
		word.visible = i < rows.size() and not open
		if not word.visible:
			continue
		var point := Vector2(center, top + _slot(i, rows.size()) * space)
		var row_size := font_size * (0.8 if page == &"STATS" and i < values.size() else 1.0)
		word.material = selected_ink if i == selection else caption_ink if page == &"STATS" else row_ink
		word.relief_size = row_size
		MenuLettering.place_row(word, rows[i], point, row_size, GameArt.PALETTE.accent if i == selection else GameArt.PALETTE.text, width)
	_layout_settings(center, font_size, factor)
	_layout_stats(center, safe.size.x, top, space, font_size, factor)
	_layout_about(Vector2(center, top), space, factor)
	stage.visible = page == &"CUSTOMIZE" and not open
	if stage.visible:
		options.show_on(stage, progress)
		stage.scale = Vector2.ONE * 2.4 * factor
		stage.position = Vector2(center, top + 0.12 * space)
	_layout_daily(center, top + BACK_SLOT * space, layout.controls_top, factor, safe.size.x)
	cursor.visible = not open
	if not open:
		cursor.mark(words[selection], states[selection] if page == &"SETTINGS" and selection < states.size() else null)

func _layout_daily(center: float, last_row: float, keys_top: float, factor: float, width: float) -> void:
	var gap := keys_top - last_row
	var unit := minf(factor, gap / (DailyCard.HEIGHT + 74.0))
	daily.visible = page.is_empty() and unit > 0.6 * factor
	if daily.visible:
		daily.layout(progress, Vector2(center, last_row + gap * 0.56), unit, width * 0.84)

## The name and the state form one centered row between the arrows.
func _layout_settings(center: float, font_size: float, factor: float) -> void:
	for i in states.size():
		var state := states[i]
		state.visible = page == &"SETTINGS"
		if not state.visible:
			continue
		var on: bool = options.enabled.get(SETTING_ROWS[i], true)
		var text := tr(&"LANGUAGE_NAME") if SETTING_ROWS[i] == &"LANGUAGE" else tr(&"ON" if on else &"OFF")
		var word := words[i]
		var middle := word.position.y + word.optical_center_y()
		MenuLettering.place_row(state, text, Vector2(center, middle), font_size, GameArt.PALETTE.text if on else GameArt.PALETTE.locked, font_size * 4.0)
		state.material = row_ink if on else muted_ink
		# Both labels have an empty margin of 5 pixels.
		var gap := 17.0 * factor - 10.0
		var left := center - (word.size.x + gap + state.size.x) * 0.5
		word.position.x = left
		state.position.x = left + word.size.x + gap

## A sign, a name and a number in each row. The numbers share their right edge.
func _layout_stats(center: float, safe_width: float, top: float, space: float, font_size: float, factor: float) -> void:
	var shown := page == &"STATS"
	for i in STAT_ROWS.size():
		signs[i].visible = shown
		values[i].visible = shown
	if not shown:
		return
	var column := minf(safe_width - 56.0 * factor, 456.0 * factor)
	var left := center - column * 0.5
	var radius := 17.0 * factor
	var numbers: Array[String] = [
		str(record.best), str(ghost_record.best), "%d/%d" % [progress.completed(courses), courses.size()], str(progress.stars),
		str(progress.total(&"JUMPS")), _play_time(progress.total(&"SECONDS")),
	]
	for i in values.size():
		var middle := top + _slot(i, words.size()) * space
		words[i].position.x = left + 2.0 * radius + 12.0 * factor - MenuText.MARGIN
		# A sign stands between the middle of the letters and of the digits.
		signs[i].place(Vector2(left + radius, middle - 0.05 * font_size), radius)
		var room := left + column - words[i].get_rect().end.x - 8.0 * factor
		MenuLettering.place_row(values[i], numbers[i], Vector2(center, middle), font_size * 0.86, GameArt.PALETTE.text, room)
		values[i].position.x = left + column - values[i].size.x + MenuText.MARGIN

static func _play_time(seconds: int) -> String:
	var minutes := seconds / 60
	if minutes < 60:
		return String(TranslationServer.translate(&"MINUTES")) % minutes
	return String(TranslationServer.translate(&"HOURS")) % [minutes / 60, minutes % 60]

func _layout_about(origin: Vector2, space: float, factor: float) -> void:
	logo.visible = page == &"ABOUT"
	for note in notes:
		note.visible = logo.visible
	if not logo.visible:
		return
	logo.size = LOGO.get_size() * (236.0 * factor / LOGO.get_width())
	logo.position = origin + Vector2(0, 0.45 * space) - logo.size * 0.5
	var version := "%s %s" % [tr(&"GAME_TITLE"), ProjectSettings.get_setting("application/config/version")]
	for i in notes.size():
		var point := origin + Vector2(0, (1.72 + 0.56 * i) * space)
		MenuLettering.place_row(notes[i], [version, tr(&"BUILT_WITH")][i], point, 30.0 * factor, GameArt.PALETTE.text, 440.0 * factor)

func _notification(what: int) -> void:
	# A game that stayed open overnight comes back to a new task of the day.
	if what in [NOTIFICATION_TRANSLATION_CHANGED, NOTIFICATION_APPLICATION_FOCUS_IN] and is_node_ready():
		relayout()
