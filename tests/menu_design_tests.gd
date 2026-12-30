extends SceneTree

# Every color of the interface has one meaning, and the round key always
# confirms the item that has its color.
var failures := 0
var app: GameEntry
var save_path := "user://design-%d.cfg" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if value:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)

func frames(count: int) -> void:
	for i in count:
		await process_frame

func luminance(color: Color) -> float:
	var linear := color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b

func contrast(a: Color, b: Color) -> float:
	var light := maxf(luminance(a), luminance(b))
	var dark := minf(luminance(a), luminance(b))
	return (light + 0.05) / (dark + 0.05)

## Distance in Oklab, close to what the eye sees.
func difference(a: Color, b: Color) -> float:
	return oklab(a).distance_to(oklab(b))

func oklab(color: Color) -> Vector3:
	var c := color.srgb_to_linear()
	var l := pow(0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b, 1.0 / 3.0)
	var m := pow(0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b, 1.0 / 3.0)
	var s := pow(0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b, 1.0 / 3.0)
	return Vector3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)

func _run() -> void:
	_check_colors()
	app = load("res://scenes/game.tscn").instantiate()
	app.progress = CourseProgress.new(save_path)
	app.record = ArcadeRecord.new(save_path + ".record")
	app.options = PlayerOptions.new(save_path + ".options")
	app.options.skin = 0
	root.add_child(app)
	while app.screen != GameEntry.Screen.TITLE:
		await process_frame
	app._show_menu()
	while app._transitioning():
		await process_frame
	for dimensions: Vector2i in [Vector2i(320, 568), Vector2i(720, 960), Vector2i(540, 1260), Vector2i(540, 960)]:
		root.size = dimensions
		for locale: String in ["ru", "en"]:
			TranslationServer.set_locale(locale)
			await frames(3)
			await _check_list("%s at %s" % [locale, dimensions])
	await _check_press()
	await _check_pickers()
	app.queue_free()
	await process_frame
	for suffix: String in ["", ".record", ".options"]:
		for copy: String in ["", SaveFile.BACKUP]:
			if FileAccess.file_exists(save_path + suffix + copy):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path + suffix + copy))
	print("RESULT: ", failures, " failures")
	quit(0 if failures == 0 else 1)

func _check_colors() -> void:
	var colors := GameArt.PALETTE
	var roles := {"text": colors.text, "action": colors.accent, "reward": colors.reward, "danger": colors.danger, "shadow": colors.letter_outline, "locked": colors.locked}
	var closest := INF
	var pair := ""
	for a: String in roles:
		for b: String in roles:
			if a < b and difference(roles[a], roles[b]) < closest:
				closest = difference(roles[a], roles[b])
				pair = a + " and " + b
	check(closest > 0.1, "no two roles look alike, the closest are %s at %.3f" % [pair, closest])
	check(contrast(colors.accent_text, colors.accent) > 4.5 and contrast(colors.accent_text, colors.locked) > 4.5, "letters on the plate are easy to read")
	var menu: MenuPalette = load("res://assets/menu_backdrop.tres")
	check(contrast(colors.text, menu.glow_color) > 3.0 and contrast(colors.reward, menu.glow_color) > 2.3, "menu text stands out at the brightest point of the wall")
	var catalog: CampaignCatalog = load("res://assets/campaign.tres")
	var weakest := INF
	for card in catalog.all_courses():
		weakest = minf(weakest, contrast(colors.letter_outline, card.wall_color))
	check(weakest > 5.0, "the dark outline holds the text on every wall, at least %.1f" % weakest)

func _check_list(locale: String) -> void:
	var menu := app.menu
	var screen := Rect2(Vector2.ZERO, menu.size)
	var inside := true
	var centered := true
	var covered := true
	for row in FrontMenu.ROWS.size():
		menu.selection = row
		menu.relayout()
		var face := menu.plate.target()
		var word := menu.words[row]
		inside = inside and screen.encloses(face.grow_individual(ActionPlate.STEP.x, 0.0, 0.0, ActionPlate.DEPTH))
		centered = centered and absf(face.get_center().x - screen.get_center().x) < 0.6
		covered = covered and face.position.x < word.position.x and face.end.x > word.get_rect().end.x
	check(inside and centered and covered, "the plate and its cube fit every item in " + locale)
	for index in range(1, FrontMenu.ROWS.size()):
		menu.selection = index
		menu.navigate(0)
		await frames(2)
		var tidy := true
		for i in menu.words.size():
			var word := menu.words[i]
			tidy = tidy and (not word.visible or screen.encloses(word.get_rect()))
			if i < menu.values.size() and menu.values[i].visible:
				tidy = tidy and word.get_rect().end.x < menu.values[i].position.x + 6.0
			if i < menu.switches.size() and menu.switches[i].visible:
				tidy = tidy and word.get_rect().end.x < menu.switches[i].position.x
		tidy = tidy and screen.encloses(menu.plate.target())
		check(tidy, "names and values do not touch on %s in %s" % [menu.page, locale])
		menu.close_page()

func _check_press() -> void:
	var menu := app.menu
	menu.selection = 0
	menu.relayout()
	await frames(30)
	var start := menu.plate.hero.position
	app._navigate(1)
	var highest := start.y
	for i in 24:
		await process_frame
		highest = minf(highest, menu.plate.hero.position.y)
	check(highest < start.y - 8.0 and menu.plate.hero.position.y > start.y + 40.0, "the cube jumps to the next item")
	check(menu.plate.area.is_equal_approx(menu.plate.target()) and is_zero_approx(menu.plate.hero.spin), "the plate and the cube come to rest")
	var word := menu.words[menu.selection]
	var rest := word.position.y
	var confirm := app.navigation.keys[2]
	confirm.hold_pointer(9)
	await frames(3)
	check(is_equal_approx(menu.plate.pressure, 1.0) and word.position.y > rest + 3.0, "the plate goes down with the round key")
	confirm.release_pointer(9)
	await frames(12)
	check(is_zero_approx(menu.plate.pressure) and is_equal_approx(word.position.y, rest), "the plate rises with the key")
	app.options.skin = 3
	app._apply_options()
	check(menu.plate.hero.face == PlayerOptions.COLORS[3] and app.modes.plate.hero.face == PlayerOptions.COLORS[3], "the cube keeps the player's color in every menu")

func _check_pickers() -> void:
	app._open_modes()
	while app._transitioning():
		await process_frame
	var seen := 0
	for i in app.campaign.chapters.size() + 2:
		var plate := app.modes.plate
		var arrows := app.modes.marker.arrows
		var screen := Rect2(Vector2.ZERO, app.modes.size)
		if screen.encloses(plate.target()) and screen.encloses(arrows[0].get_rect()) and screen.encloses(arrows[1].get_rect()) and arrows[0].get_rect().end.x < plate.target().position.x and arrows[1].position.x > plate.target().end.x and plate.locked == app.modes.locked:
			seen += 1
		app._navigate(1)
		await frames(45)
	check(seen == app.campaign.chapters.size() + 2, "arrows flank the plate for every mode, and a locked chapter is not orange")
