extends SceneTree

# Coins, the task of the day, the wardrobe and what the hero looks like.
var failures := 0
var base := "user://wardrobe-%d" % OS.get_process_id()
var paths: Array[String] = []
var card: CourseCard = (load("res://assets/campaign.tres") as CampaignCatalog).all_courses()[0]
var items := PlayerOptions.WARDROBE

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if value:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)

func new_path(id: String) -> String:
	var path := "%s-%s.cfg" % [base, id]
	paths.append(path)
	return path

func _run() -> void:
	_test_catalog()
	_test_wallet()
	_test_purchase()
	_test_daily()
	_test_strip()
	_test_old_colors()
	await _test_recovery()
	_test_random()
	await _test_same_physics()
	await _test_shop()
	await _test_daily_on_screen()
	for path in paths:
		for copy: String in ["", SaveFile.BACKUP]:
			if FileAccess.file_exists(path + copy):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path + copy))
	print("RESULT: ", failures, " failures")
	quit(0 if failures == 0 else 1)

func _test_catalog() -> void:
	var seen := {}
	var valid := true
	var readable := true
	for item in items.items:
		var key := "%d/%s" % [item.kind, item.id]
		valid = valid and not seen.has(key) and not (item.price > 0 and item.levels > 0)
		seen[key] = true
		if not item.sheet_path.is_empty():
			var sheet: Texture2D = load(item.sheet_path)
			valid = valid and sheet != null and sheet.get_width() * CharacterMotion.Mood.size() == sheet.get_height() * CharacterMotion.COLUMNS
		for locale: String in ["ru", "en"]:
			TranslationServer.set_locale(locale)
			var title := tr(item.title_key)
			readable = readable and title != String(item.title_key)
			for glyph in title:
				readable = readable and (glyph == " " or PickerGlyphs.ALPHABET.contains(glyph))
	check(valid, "every item has its own name, one way to get it and a full sheet of frames")
	check(readable, "every item has a name in both languages with ready glyphs")
	var phrases := true
	for key: StringName in [&"WORN", &"OWNED", &"WEAR", &"PRICE", &"BUY", &"BUY_SURE", &"COURSE_SCORE", &"NEED_LEVELS", &"DAILY", &"DAILY_DONE", &"DAILY_COMPLETE", &"DAILY_RESTS", &"SAVE_FAILED", &"DAILY_STARS", &"DAILY_LEVELS", &"DAILY_JUMPS", &"DAILY_SECONDS"]:
		for locale: String in ["ru", "en"]:
			TranslationServer.set_locale(locale)
			for glyph in tr(key).format({"count": 1, "total": 2}):
				phrases = phrases and (glyph == " " or PickerGlyphs.ALPHABET.contains(glyph))
	check(phrases, "phrases of the shop and the daily task have ready glyphs")
	for kind: int in PlayerOptions.SLOTS:
		var first := items.of_kind(kind)[0]
		check(first.price == 0 and first.levels == 0, "the first item of kind %d is free" % kind)

func _test_wallet() -> void:
	var path := new_path("old")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("[_profile]\n\nstars=50\n\n[light]\n\nbest_ms=14321\n\n[lagoon]\n\nbest_ms=20000\n")
	file.close()
	var progress := CourseProgress.new(path)
	progress.initialize_wallet()
	check(progress.coins == 10 and progress.stars == 50, "an older profile gets five coins for each finished level")
	progress.initialize_wallet()
	CourseProgress.new(path).initialize_wallet()
	check(CourseProgress.new(path).coins == 10, "older levels are paid once")
	progress = CourseProgress.new(new_path("new"))
	progress.today = 100
	progress.initialize_wallet()
	check(progress.coins == 0, "a new profile starts with an empty wallet")
	check(progress.register(card, 30.0, 10) == 5 and progress.coins == 5, "the first finish pays five coins")
	check(progress.register(card, 30.0, 10) == 2 and progress.coins == 7, "a repeat pays for its time")
	check(progress.register(card, 29.9, 10) == 2, "a tiny improvement pays like a repeat")
	# 30 + 29.9 + 24 seconds hold six coins, four of them are paid above.
	check(progress.register(card, 24.0, 10) == 2 + 2, "a clear improvement adds two coins")
	var before := progress.coins
	var earned := 0
	for i in 10:
		earned += progress.earn_time(7.0)
	check(earned == 6 and progress.coins == before + 6, "seconds below a coin wait for the next run")

func _test_purchase() -> void:
	var path := new_path("shop")
	var progress := CourseProgress.new(path)
	var chick := items.pick(WardrobeItem.Kind.LOOK, "chick")
	var berry := items.pick(WardrobeItem.Kind.LOOK, "berry")
	progress.initialize_wallet()
	var failed := CourseProgress.new(path + "/missing/profile.cfg")
	failed._add(&"coins", 20)
	check(not failed.buy(chick) and failed.coins == 20 and not failed.owns(chick) and failed._dirty, "a failed purchase keeps funds and pending progress")
	check(not progress.buy(chick) and not progress.owns(chick), "an empty wallet buys nothing")
	progress._add(&"coins", 20)
	check(progress.buy(chick) and progress.coins == 5 and progress.owns(chick), "a purchase takes the price and gives the item")
	check(not progress.buy(chick) and progress.coins == 5, "the same item is never sold twice")
	check(not progress.buy(berry) and not progress.owns(berry), "colors for levels are not for sale")
	var saved := CourseProgress.new(path)
	check(saved.owns(chick) and saved.coins == 5, "the item and the change are saved together")
	progress.register(card, 20.0, 3)
	check(progress.owns(berry), "a finished level opens its color")
	var free := items.of_kind(WardrobeItem.Kind.TRAIL)[0]
	check(progress.owns(free) and not progress.owns(items.of_kind(WardrobeItem.Kind.TRAIL)[1]), "only the first trail is free")

func _test_daily() -> void:
	var path := new_path("daily")
	var progress := CourseProgress.new(path)
	var day := 0
	while DailyTask.kind(day) != &"JUMPS":
		day += 1
	progress.today = day + 800
	progress.initialize_wallet()
	progress.refresh_day()
	var paid: Array[int] = []
	var source: WeakRef = weakref(progress)
	progress.daily_finished.connect(func() -> void: paid.append(source.get_ref().coins))
	var goal := DailyTask.goal(progress.today)
	progress.count(&"STARS", 500)
	check(progress.daily_count == 0, "other goals do not move the task")
	progress.count(&"JUMPS", goal - 1)
	check(progress.daily_count == goal - 1 and not progress.daily_done, "the task counts up to its goal")
	progress.count(&"JUMPS", 5)
	progress.count(&"JUMPS", 5)
	check(paid == [DailyTask.REWARD] and progress.coins == DailyTask.REWARD, "the task pays once")
	check(progress.total(&"JUMPS") == goal + 9, "the statistics keep counting after the task")
	progress.today -= 1
	progress.refresh_day()
	check(progress.daily_done, "a clock that was turned back does not renew the task")
	progress.today += 2
	progress.refresh_day()
	check(not progress.daily_done and progress.daily_count == 0, "the next day brings a new task")
	progress.today += 30
	progress.refresh_day()
	progress.today -= 28
	progress.refresh_day()
	check(progress.daily_day == progress.today and not progress.daily_rests, "a clock that only ran ahead costs no task when it is set right")
	_test_borrowed_days()
	_test_wandering_clock()
	_test_daily_of_old_profiles()
	var kinds := {}
	for i in DailyTask.TASKS.size():
		kinds[DailyTask.kind(i)] = true
		check(tr("DAILY_" + DailyTask.kind(i)) != "DAILY_" + DailyTask.kind(i) and DailyTask.kind(i) != DailyTask.kind(i + 1), "task %d has a text and differs from the next day" % i)
	check(kinds.size() == 4, "tasks have four different goals")

func _finish_task(progress: CourseProgress, day: int) -> void:
	progress.today = day
	progress.refresh_day()
	progress.count(DailyTask.kind(day), DailyTask.goal(day))

## The clock is moved ahead for three more tasks and then set right.
func _test_borrowed_days() -> void:
	var path := new_path("borrowed")
	var progress := CourseProgress.new(path)
	progress.today = 20000
	progress.initialize_wallet()
	for day in range(20000, 20004):
		_finish_task(progress, day)
	check(progress.coins == 4 * DailyTask.REWARD and progress.daily_done, "every day pays once, whatever the clock says")
	progress.today = 20000
	progress.refresh_day()
	progress.flush()
	progress = CourseProgress.new(path)
	var resting := 0
	for day in range(20000, 20010):
		_finish_task(progress, day)
		if not progress.daily_rests:
			break
		check(not progress.daily_done and progress.daily_count == 0, "day %d brings no task and is not called finished" % day)
		resting += 1
	check(resting == 4 and progress.coins == 5 * DailyTask.REWARD, "three borrowed tasks cost the next three days: %d, %d" % [resting, progress.coins])
	_finish_task(progress, 20400)
	for day in [20010, 20011]:
		_finish_task(progress, day)
	check(progress.coins == 7 * DailyTask.REWARD and not progress.daily_rests, "one task from next year costs one day")
	_finish_task(progress, 20030)
	progress.today -= 1
	progress.refresh_day()
	check(progress.daily_done, "a journey over the date line changes nothing")
	progress.today += 2
	progress.refresh_day()
	check(not progress.daily_done and not progress.daily_rests, "and costs no task")

## Whoever plays with the clock gets no more tasks than the clock has shown dates.
func _test_wandering_clock() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for walk in 40:
		var progress := CourseProgress.new(new_path("wandering%d" % walk))
		progress.today = 20000
		progress.initialize_wallet()
		var shown := {}
		for step in 60:
			var day := 20000 + random.randi_range(-6, 12)
			_finish_task(progress, day)
			shown[progress.daily_day] = true
		if progress.coins > shown.size() * DailyTask.REWARD:
			check(false, "walk %d: %d coins for %d dates" % [walk, progress.coins, shown.size()])
			return
		_finish_task(progress, 20050)
		check(progress.daily_done, "walk %d: the tasks go on after the last of these dates" % walk)

## Version 0.3 stored only the last day. A damaged list must not stop the tasks.
func _test_daily_of_old_profiles() -> void:
	var path := new_path("old-daily")
	for days: String in ["", "paid=[\"x\", 2.5, 20300]\n", "paid=7\n"]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string("[_profile]\n\ncoins=0\n\n[_daily]\n\nday=20300\ncount=45\ndone=true\n" + days)
		file.close()
		var progress := CourseProgress.new(path)
		_finish_task(progress, 20200)
		check(progress.daily_rests and progress.coins == 0, "a task that version 0.3 paid ahead of time costs a day %s" % days.strip_edges())
		_finish_task(progress, 20201)
		check(progress.daily_done and progress.coins == DailyTask.REWARD, "and the tasks go on the next day")
		for day in range(20202, 20260):
			_finish_task(progress, day)
		check(progress.coins == 59 * DailyTask.REWARD, "a long row of days pays each of them")

func _test_old_colors() -> void:
	var path := new_path("colors")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("[enabled]\n\nMUSIC=false\n\n[avatar]\n\nskin=3\n")
	file.close()
	var options := PlayerOptions.new(path)
	check(options.worn(WardrobeItem.Kind.LOOK).id == "sky" and not options.enabled[&"MUSIC"], "the color of version 0.3 stays on the hero")
	options.wear(items.pick(WardrobeItem.Kind.TRAIL, "rainbow"))
	options.save()
	options = PlayerOptions.new(path)
	check(options.worn(WardrobeItem.Kind.TRAIL).id == "rainbow" and options.worn(WardrobeItem.Kind.LOOK).id == "sky", "a trail and a look persist together")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("[avatar]\n\nlook=\"phoenix\"\ntrail=5\n")
	file.close()
	options = PlayerOptions.new(path)
	check(options.worn(WardrobeItem.Kind.LOOK).id == "mint" and options.worn(WardrobeItem.Kind.TRAIL).id == "squares", "unknown names fall back to the free items")

func _test_recovery() -> void:
	var settings := PlayerOptions.new(new_path("restored-options"))
	var path := new_path("restored")
	var progress := CourseProgress.new(path)
	settings.wear(items.pick(WardrobeItem.Kind.LOOK, "cat"))
	settings.wear(items.pick(WardrobeItem.Kind.TRAIL, "rainbow"))
	settings.reconcile(progress)
	check(settings.worn(WardrobeItem.Kind.LOOK).id == "mint" and settings.worn(WardrobeItem.Kind.TRAIL).id == "squares", "a mismatched backup equips only available items")
	var watcher := SaveRecovery.new()
	root.add_child(watcher)
	watcher.watch(progress.storage, progress.flush)
	progress._path = path + "/missing/profile.cfg"
	progress.register(card, 20.0, 3)
	var coins := progress.coins
	check(watcher.notice.visible and progress.storage.failed and progress._dirty, "a failed finish remains pending and visible")
	progress._path = path
	watcher._process(SaveRecovery.FIRST_RETRY)
	watcher.retry()
	var saved := CourseProgress.new(path)
	check(saved.stars == 3 and saved.coins == coins and saved.total(&"LEVELS") == 1, "retry persists a single finish")
	check(not watcher.notice.visible and not watcher.is_processing(), "successful recovery retires the warning and timer")
	watcher.queue_free()
	await process_frame

func _test_random() -> void:
	var progress := CourseProgress.new(new_path("random"))
	progress._add(&"coins", 100)
	for id: String in ["chick", "cat"]:
		progress.buy(items.pick(WardrobeItem.Kind.LOOK, id))
	var options := PlayerOptions.new(new_path("random-options"))
	check(not options.has_random(), "nothing is random by default")
	for kind: int in PlayerOptions.SLOTS:
		var item := items.pick(kind, "random")
		check(item.random and progress.owns(item) and not items.owned(kind, progress).has(item), "random is free and never picks itself in kind %d" % kind)
		options.wear(item)
	var avatar := SquareAvatar.new()
	root.add_child(avatar)
	var seen := {}
	var repeated := false
	var last := ""
	for i in 40:
		options.dress(avatar, progress)
		var look := avatar.character.sheet.resource_path if avatar.character != null else "cube"
		repeated = repeated or look == last
		last = look
		seen[look] = true
	check(seen.size() == 3 and not repeated and not seen.has(items.pick(WardrobeItem.Kind.LOOK, "random").sheet_path), "random shows every owned look and never the same one twice in a row")
	check(options.has_random() and options.worn(WardrobeItem.Kind.LOOK).id == "random", "a drawn look does not replace the choice")
	avatar.free()

## A character draws another picture on the same body.
func _test_same_physics() -> void:
	var paths_by_look := {}
	var upright := true
	for id: String in ["mint", "rooster"]:
		var level: ChickenLevel = load("res://scenes/main.tscn").instantiate()
		root.add_child(level)
		level.player.avatar.wear(items.pick(WardrobeItem.Kind.LOOK, id), items.pick(WardrobeItem.Kind.TRAIL, "rainbow"), items.pick(WardrobeItem.Kind.LANDING, "feet"))
		var track := PackedVector2Array()
		for i in 150:
			if i in [30, 45, 90]:
				level.player.request_jump()
			level.player.input_axis = 0.4 if i > 60 else 0.0
			await physics_frame
			track.append(level.player.position)
			if id == "rooster" and level.player.is_on_floor() and i > 140:
				upright = upright and absf(level.player.avatar.spin - level.player.avatar.ground_angle) < 0.05 and level.player.avatar.character.roll == 0.0
		paths_by_look[id] = track
		level.free()
		paused = false
		await process_frame
	check(paths_by_look["mint"] == paths_by_look["rooster"], "a character moves exactly like the cube")
	check(upright, "a character always lands on its feet")

func _open_lobby(label: String, day := 0) -> GameEntry:
	var app: GameEntry = load("res://scenes/game.tscn").instantiate()
	app.progress = CourseProgress.new(new_path(label))
	app.progress.today = day
	app.record = ArcadeRecord.new(new_path(label + "-record"))
	app.ghost_record = ArcadeRecord.new(new_path(label + "-ghost"))
	app.options = PlayerOptions.new(new_path(label + "-options"))
	app.journal = PlayJournal.new(new_path(label + "-journal"))
	root.add_child(app)
	while app.screen != GameEntry.Screen.TITLE:
		await process_frame
	app._show_menu()
	await _settle(app)
	return app

func _settle(app: GameEntry) -> void:
	while app._transitioning():
		await process_frame

## The coins of the task come with a word, whatever ends the attempt.
func _test_daily_on_screen() -> void:
	var day := 800
	while DailyTask.kind(day) != &"JUMPS":
		day += 1
	var app := await _open_lobby("task", day)
	app._start_run(load("res://assets/modes/slope.tres"))
	for i in DailyTask.goal(day):
		app.level.player.jumped.emit(false)
	app.level.session.finish(RunSession.EndReason.FALL)
	var result := app.level.hud.menu
	check(app.progress.daily_done and result.daily_view.visible and result.daily_coins.amount == DailyTask.REWARD and not result.coins_view.visible, "a failed trial tells that the task of the day is done")
	app.level.restart()
	app.level.session.finish(RunSession.EndReason.FALL)
	check(not app.level.hud.menu.daily_view.visible and not app.level.hud.menu.daily_coins.visible, "the next attempt does not repeat it")
	app.progress.today += DailyTask.TASKS.size()
	app.progress.refresh_day()
	app.level.restart()
	for i in DailyTask.goal(day):
		app.level.player.jumped.emit(false)
	app.level.session.pause()
	app.level.restart()
	app.level.session.finish(RunSession.EndReason.FALL)
	check(app.progress.daily_done and app.level.hud.menu.daily_view.visible, "a task that a restart completes is told at the next result")
	app.progress.today += DailyTask.TASKS.size()
	app.progress.refresh_day()
	app.level.restart()
	for i in DailyTask.goal(day):
		app.level.player.jumped.emit(false)
	app.level.session.pause()
	app._leave_run(app.level)
	check(app.progress.daily_done and app.menu.daily.goal.value == tr(&"DAILY_COMPLETE"), "the lobby shows the finished task at once")
	var daily := app.menu.daily
	check(daily._paint.get_shader_parameter("part") < 1.0, "the bar is not full before the celebration begins")
	await _settle(app)
	var initial := daily.bar.size.y
	var balance := app.progress.coins
	for tick in 11:
		await process_frame
	var middle := daily.bar.size.y
	app.menu.relayout()
	check(is_equal_approx(middle, daily.bar.size.y) and middle > initial, "the completion grows smoothly through relayout")
	for tick in ceili(DailyCard.COMPLETE_TIME * 60.0):
		await process_frame
	check(daily.bar.size.y > middle and not daily.reward.visible and daily.goal.modulate.a == 1.0, "the word settles inside the completed meter")
	var locale := TranslationServer.get_locale()
	for language: String in ["ru", "en"]:
		TranslationServer.set_locale(language)
		app.menu.relayout()
		var word := daily.goal.get_rect().grow(-MenuText.MARGIN)
		check(word.position.x >= daily.medal.get_rect().get_center().x + daily.medal.radius and word.end.x < daily.bar.get_rect().end.x - 8.0, "the word stands clear of the medal and the frame in " + language)
	TranslationServer.set_locale(locale)
	app.menu.relayout()
	check(not daily.is_processing() and balance == app.progress.coins, "the celebration and payout do not repeat")
	app.progress.today += 1
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(app.menu.daily.goal.value != tr(&"DAILY_COMPLETE") and not daily.medal.visible, "a game that stayed open overnight shows the new task")
	_finish_task(app.progress, app.progress.today + 9)
	app.progress.today -= 5
	app.menu.relayout()
	check(daily.goal.value == tr(&"DAILY_RESTS") and not daily.bar.visible and not daily.reward.visible and not daily.medal.visible, "a day without a task says so and shows neither a bar nor a reward")
	app.progress.today += 6
	app.menu.relayout()
	check(daily.goal.value != tr(&"DAILY_RESTS") and daily.bar.visible and daily.reward.visible, "and the next task has both again")
	app.queue_free()
	await process_frame

## Sheets that are on the screen, by their path.
func _sheets(room: WardrobePage) -> Dictionary:
	var found := {}
	for avatar: SquareAvatar in room.neighbours + [room.stage.avatar]:
		if avatar.character != null:
			found[avatar.character.sheet.resource_path] = avatar.character.sheet.get_instance_id()
	return found

func _test_strip() -> void:
	var hop := AvatarTrail.strip_normals([Vector2(0, 40), Vector2(0, 20), Vector2(0, 5), Vector2(0, 0), Vector2(0, 5), Vector2(0, 20), Vector2(0, 40)])
	check(Array(hop).all(func(normal: Vector2) -> bool: return normal.is_equal_approx(hop[0]) and is_zero_approx(normal.y)), "a strip does not twist at the top of a hop on the spot")
	var there_and_back := AvatarTrail.strip_normals([Vector2(0, 0), Vector2(20, -12), Vector2(34, -14), Vector2(20, -8), Vector2(0, 4)])
	check(Array(there_and_back).all(func(normal: Vector2) -> bool: return normal.y >= 0.0), "its upper band stays on top when the hero turns around")

func _test_shop() -> void:
	var app := await _open_lobby("app")
	app.progress._add(&"coins", 20)
	app._navigate(1)
	app._navigate(0)
	app._navigate(0)
	var room := app.menu.wardrobe
	check(room.visible and room.item().id == "mint" and room.step() == WardrobePage.Step.BACK, "the turntable opens at the item in use")
	app._navigate(1)
	check(room.item().id == "chick" and room.stage.avatar.character != null and app.options.worn(WardrobeItem.Kind.LOOK).id == "mint", "turning only tries the item on")
	for frame in 8:
		await process_frame
	check(not room.stage.avatar.grounded and room.stage.avatar.position.y < 0, "selection hops immediately")
	var missing := PackedStringArray()
	for trail in PlayerOptions.WARDROBE.of_kind(WardrobeItem.Kind.TRAIL):
		if trail.random:
			continue
		room.stage.avatar.wear(room.item(), trail)
		room.stage.restart(0.0)
		for frame in 8:
			await process_frame
		if room.stage.avatar.trail.size() < 2:
			missing.append(trail.id)
	check(missing.is_empty(), "every trail follows a jump on the spot %s" % missing)
	app._navigate(1)
	app._navigate(-1)
	for frame in 67:
		await process_frame
	check(room.stage.avatar.grounded and room.stage._hops == 1 and is_zero_approx(room.stage.avatar.character.roll), "one hop settles without a ground spin")
	var window := root.size
	root.size = Vector2i(540, 960)
	await process_frame
	check(room.stage._portrait_owner == null, "a small screen shows the picture of the game")
	root.size = Vector2i(1080, 1920)
	# The picture comes from a thread, and frames without a screen take no time.
	var deadline := Time.get_ticks_msec() + 3000
	while room.stage.avatar.character.portrait == null and Time.get_ticks_msec() < deadline:
		await process_frame
	check(room.stage.avatar.character.portrait != null, "a screen with twice the pixels gets the portrait")
	root.size = window
	app._navigate(0)
	check(room.step() == WardrobePage.Step.CONFIRM and app.progress.coins == 20, "the first press only asks")
	app._navigate(1)
	app._navigate(-1)
	check(room.step() == WardrobePage.Step.BUY, "turning away cancels the question")
	app._navigate(0)
	app._navigate(0)
	check(app.progress.coins == 5 and app.options.worn(WardrobeItem.Kind.LOOK).id == "chick" and PlayerOptions.new(app.options._path).worn(WardrobeItem.Kind.LOOK).id == "chick", "the second press buys, puts on and saves")
	app._navigate(1)
	check(room.item().id == "cat" and room.step() == WardrobePage.Step.BACK and room.status.value == "5/30", "an item that is too expensive shows how much is there")
	app._navigate(0)
	check(not room.visible and app.menu.page == &"CUSTOMIZE" and app.progress.coins == 5, "the round key leads back from it and buys nothing")
	app._navigate(0)
	var closed := room.item().id == "chick"
	var kept := true
	for i in room.items.size():
		closed = closed and room.neighbours.all(func(avatar: SquareAvatar) -> bool: return avatar.visible)
		var before := _sheets(room)
		app._navigate(1)
		var after := _sheets(room)
		kept = kept and after.keys().all(func(path: String) -> bool: return before.get(path, after[path]) == after[path])
	check(closed and room.item().id == "chick", "the ring has no holes and closes on itself")
	check(kept, "a turn never loads a picture again that is on the screen")
	while not room.item().random:
		app._navigate(1)
	var seen := {}
	for i in 900:
		await process_frame
		if room.stage.avatar.character != null:
			seen[room.stage.avatar.character.sheet.resource_path] = true
	check(seen.size() == 2, "a random look shows its own sign first and then the only character that is owned %s" % [seen.keys()])
	app._navigate(1)
	app._navigate(-1)
	check(room.stage.avatar.character.sheet.resource_path == room.item().sheet_path, "it starts with the sign again")
	while room.item().id != "chick":
		app._navigate(1)
	app._navigate(0)
	check(room.neighbours.all(func(avatar: SquareAvatar) -> bool: return avatar.character == null), "the closed ring holds no pictures")
	app.menu.selection = WardrobeItem.Kind.TRAIL
	app._navigate(0)
	var spot := room.stage.position
	app._navigate(1)
	check(room.stage.position == spot and room.stage.avatar.trail_item.id == "ribbon", "another trail does not move the hero")
	var hero := room.stage.avatar
	for frame in 90:
		await process_frame
		if hero.grounded and not hero.trail.is_empty():
			break
	check(hero.grounded and not hero.trail.is_empty() and hero.to_local(hero.trail.back().point).length() < 1.0, "a strip reaches the hero at touchdown")
	app._navigate(-1)
	app._navigate(0)
	check(not room.visible, "the trail in use leads back")
	app._go_back()
	await process_frame
	check(app.menu.page.is_empty() and app.screen == GameEntry.Screen.MENU, "Back closes the list")
	check(not ResourceLoader.has_cached(items.pick(WardrobeItem.Kind.LOOK, "pig").sheet_path), "looks that nobody wears leave the memory")
	app.menu.selection = 0
	app._open_modes()
	while app._transitioning():
		await process_frame
	app._start_run(app.timed)
	check(app.level.player.avatar.character != null, "the hero wears the look in a run")
	for i in 30:
		await physics_frame
	app.level._jump()
	for i in 30:
		await physics_frame
	var coins := app.progress.coins
	app.level.session.elapsed = 61.0
	app.level.session.finish(RunSession.EndReason.FALL)
	var result := app.level.hud.menu
	check(result.earned_coins == 5 and app.progress.coins == coins + 5 and result.coins_view.visible, "a minute of the arcade pays five coins")
	check(result.coins_view._spin == 1.0, "the earned coin spins on entry")
	result.coins_view._process(0.2)
	var spin := result.coins_view._spin
	result.refresh_layout()
	check(result.coins_view._spin == spin, "relayout does not replay the reward")
	check(app.progress.total(&"JUMPS") == 1 and app.progress.total(&"SECONDS") == 61, "jumps and time reach the statistics")
	app.level.restart()
	app.level.session.elapsed = 40.0
	app.level.session.pause()
	app._leave_run(app.level)
	while app._transitioning():
		await process_frame
	check(app.progress.coins == coins + 5 and app.progress.total(&"SECONDS") == 101, "leaving from the pause gives no coins, and the time still counts")
	app.queue_free()
	await process_frame
