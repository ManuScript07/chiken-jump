extends SceneTree

# Every color of the interface has one meaning, and the round key confirms the
# word that has its color.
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
	app.journal = PlayJournal.new(save_path + ".journal")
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
	_check_language()
	await _check_press()
	await _check_pickers()
	app.queue_free()
	await process_frame
	for suffix: String in ["", ".record", ".options", ".journal"]:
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
	check(contrast(colors.accent, colors.letter_outline) > 4.5 and contrast(colors.locked, colors.letter_outline) > 4.5, "the outline holds a selected and a muted word")
	check(difference(colors.accent, colors.reward) > 0.1 and difference(colors.accent, colors.text) > 0.15, "a selected word differs from plain and gold ones")
	check(contrast(colors.text, colors.success) > 4.5, "the word of a finished task is easy to read on its enamel")
	var menu: MenuPalette = load("res://assets/menu_backdrop.tres")
	for page: StringName in [&""] + menu.page_walls.keys():
		var glow := menu.paints(page)[2]
		check(contrast(colors.text, glow) > 3.0 and contrast(colors.reward, glow) > 2.3, "text stands out at the brightest point of the wall '%s'" % page)
		check(difference(colors.accent, menu.paints(page)[0]) > 0.2, "the action color differs from the wall '%s'" % page)
	var catalog: CampaignCatalog = load("res://assets/campaign.tres")
	var weakest := INF
	for card in catalog.all_courses():
		weakest = minf(weakest, contrast(colors.letter_outline, card.wall_color))
	check(weakest > 5.0, "the dark outline holds the text on every wall, at least %.1f" % weakest)

## The arrows and the visible body of the word share one center line.
func level_with(marker: SelectionMarker, word: MenuText) -> bool:
	var line := word.position.y + word.optical_center_y()
	return absf(marker.target(0).get_center().y - line) < 0.01 and absf(marker.target(1).get_center().y - line) < 0.01

func _check_list(locale: String) -> void:
	var menu := app.menu
	var screen := Rect2(Vector2.ZERO, menu.size)
	var tidy := true
	for row in FrontMenu.ROWS.size():
		menu.selection = row
		menu.relayout()
		var word := menu.words[row].get_rect()
		tidy = tidy and _flanked(menu.cursor, word, screen) and level_with(menu.cursor, menu.words[row])
		tidy = tidy and absf(word.get_center().x - screen.get_center().x) < 1.0
	check(tidy, "arrows stand on both sides of every word and on its center line in " + locale)
	for index in range(1, FrontMenu.ROWS.size()):
		menu.selection = index
		menu.navigate(0)
		await frames(2)
		var rows := menu._rows().size()
		tidy = true
		for row in rows:
			if not menu._selectable(row):
				continue
			menu.selection = row
			menu.relayout()
			var span := menu.words[row].get_rect()
			if menu.page == &"SETTINGS" and row < menu.states.size():
				span = span.merge(menu.states[row].get_rect())
			tidy = tidy and _flanked(menu.cursor, span, screen) and level_with(menu.cursor, menu.words[row])
			tidy = tidy and absf(span.get_center().x - screen.get_center().x) < 2.0
		for i in menu.words.size():
			var word := menu.words[i]
			tidy = tidy and (not word.visible or screen.encloses(word.get_rect()))
			var beside: Array[MenuText] = []
			if i < menu.values.size():
				beside.append(menu.values[i])
			if i < menu.states.size():
				beside.append(menu.states[i])
			for value in beside:
				tidy = tidy and (not value.visible or word.get_rect().end.x < value.position.x + 10.0)
		check(tidy, "names, values and arrows do not touch on %s in %s" % [menu.page, locale])
		check(menu.wallet.visible == (menu.page == &"CUSTOMIZE"), "coins are shown only where they are spent, on %s" % menu.page)
		if menu.page == &"CUSTOMIZE":
			await _check_wardrobe(locale, screen)
		menu.close_page()

func _flanked(marker: SelectionMarker, word: Rect2, screen: Rect2) -> bool:
	var left := marker.target(0)
	var right := marker.target(1)
	var even := absf((word.position.x - left.end.x) - (right.position.x - word.end.x)) < 0.5
	return screen.encloses(left) and screen.encloses(right) and left.end.x < word.position.x + 5.0 and right.position.x > word.end.x - 5.0 and even

func _check_wardrobe(locale: String, screen: Rect2) -> void:
	var menu := app.menu
	var room := menu.wardrobe
	var limit: float = MobileLayout.calculate(menu.size, screen).controls_top
	var tidy := true
	for kind in FrontMenu.WARDROBE_ROWS.size():
		menu.selection = kind
		menu.navigate(0)
		for i in room.items.size():
			menu.navigate(1)
			var title := room.item_name.get_rect()
			tidy = tidy and _flanked(room.marker, title, screen) and level_with(room.marker, room.item_name)
			for label: PickerLabel in [room.heading, room.status, room.action]:
				tidy = tidy and (not label.visible or screen.encloses(label.get_rect()))
			tidy = tidy and (not room.action.visible or room.action.get_rect().end.y < limit)
			tidy = tidy and (not room.status.visible or room.status.position.y > title.get_center().y)
		menu.close_page()
	check(tidy and menu.page == &"CUSTOMIZE", "every item of the wardrobe fits between the edges and the keys in " + locale)

func _check_language() -> void:
	var menu := app.menu
	var path := save_path + ".options"
	TranslationServer.set_locale("de")
	menu.selection = FrontMenu.ROWS.find(&"SETTINGS")
	menu.navigate(0)
	menu.selection = FrontMenu.SETTING_ROWS.find(&"LANGUAGE")
	menu.relayout()
	var name_of := func() -> String: return menu.states[menu.selection].value
	check(app.options.language.is_empty() and name_of.call() == "english", "a phone in another language starts in English, and nothing is stored")
	app._navigate(0)
	check(TranslationServer.get_locale() == "ru" and name_of.call() == "русский" and menu.words[menu.selection].value == "язык" and menu.heading.value == "настройки", "the round key changes the language of the whole page")
	check(PlayerOptions.new(path).language == "ru", "the choice is stored")
	app._navigate(0)
	check(name_of.call() == "english" and menu.heading.value == "settings", "the next press leads back to the first language")
	menu.close_page()
	TranslationServer.set_locale("ru")
	app.options = PlayerOptions.new(path)
	app._apply_options()
	check(TranslationServer.get_locale() == "en" and menu.words[0].value == "play", "the next start speaks the chosen language, whatever the system says")
	var damaged := ConfigFile.new()
	damaged.set_value("interface", "language", "xx")
	damaged.save(path)
	check(PlayerOptions.new(path).language.is_empty(), "an unknown language in the file follows the system")
	TranslationServer.set_locale("ru")

func _check_press() -> void:
	var menu := app.menu
	var marker := menu.cursor
	menu.selection = 0
	menu.relayout()
	await frames(30)
	check(marker.arrows[0].pointing == 1 and marker.arrows[1].pointing == -1 and marker.arrows[0].action, "arrows of a list point at the word in the color of the round key")
	var widest := 0.0
	var before := marker.arrows[0].position.x
	var fractions := 0
	for i in 80:
		await process_frame
		var x := marker.arrows[0].position.x
		widest = maxf(widest, absf(x - before))
		fractions += int(not is_equal_approx(x, roundf(x)))
		before = x
	check(widest < 0.6 and fractions > 60, "arrows glide by parts of a pixel, at most %.2f per frame" % widest)
	app._navigate(1)
	var last := marker.arrows[0].position.y
	var jump := 0.0
	for i in 40:
		await process_frame
		jump = maxf(jump, absf(marker.arrows[0].position.y - last))
		last = marker.arrows[0].position.y
	check(jump < menu.words[1].position.y - menu.words[0].position.y - 20.0, "arrows travel to the next word without a jump")
	check(absf(marker.arrows[0].position.y - marker.target(0).get_center().y) < 0.2, "arrows come to rest at the word")
	var word := menu.words[menu.selection]
	var rest := word.position.y
	var confirm := app.navigation.keys[2]
	confirm.hold_pointer(9)
	await frames(3)
	check(word.position.y > rest + 2.0 and marker.arrows[0].position.y > marker.target(0).get_center().y + 1.0, "the word and its arrows go down with the round key")
	confirm.release_pointer(9)
	await frames(12)
	check(is_equal_approx(word.position.y, rest), "the word returns with the key")

func _check_pickers() -> void:
	app._open_modes()
	while app._transitioning():
		await process_frame
	var screen := Rect2(Vector2.ZERO, app.modes.size)
	var marker := app.modes.marker
	check(marker.arrows[0].pointing == -1 and marker.arrows[1].pointing == 1 and not marker.arrows[0].action, "arrows of a picker point away from the name like the side keys")
	var seen := 0
	var pages := app.arcades.size() + app.campaign.chapters.size() + 1
	for i in pages:
		var title := app.modes.mode_name
		if screen.encloses(title.get_rect()) and _flanked(marker, title.get_rect(), screen) and level_with(marker, title):
			seen += int((title.material == app.modes.locked_ink) == app.modes.locked)
		app._navigate(1)
		await frames(45)
	check(seen == pages, "arrows flank every name on its center line, and a closed chapter is muted")
