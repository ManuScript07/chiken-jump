extends SceneTree

const STARS := 40
var failures := 0
var card := CourseCard.new()

func _initialize() -> void:
	card.course_id = "light"
	_test_damaged_saves()
	_test_interrupted_write()
	_test_full_disk()
	_test_lost_profile_keeps_saving()
	_test_older_save()
	_test_changed_route()
	_test_options_and_record()
	_test_checkpoints()
	_test_limits()
	print("RESULT: ", failures, " failures")
	quit(0 if failures == 0 else 1)

func check(value: bool, message: String) -> void:
	if value:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)

func new_path(label: String) -> String:
	return "user://save-%s-%d.cfg" % [label, OS.get_process_id()]

func _test_limits() -> void:
	var path := new_path("limit")
	saved_profile(path)
	var oversized := ConfigFile.new()
	oversized.set_value("profile", "id", "x".repeat(SaveFile.PROFILE_LIMIT))
	check(SaveFile.write(path, oversized) == ERR_INVALID_DATA, "oversize write rejected")
	check(CourseProgress.new(path).stars == STARS + 10, "rejected write preserves current profile")
	put(path, oversized.encode_to_text())
	check(CourseProgress.new(path).stars == STARS, "oversize file restores backup")
	clean(path)
	var rules := RewardRules.new()
	check(rules.finish_bonus(10000, 9701) == 0 and rules.finish_bonus(10000, 9700) == 2, "record bonus starts at three percent")
	check(rules.active_reward(0.001, 11999) == Vector2i(1, 0), "carry completes the next coin")
	check(rules.active_reward(0.0, 999999) == Vector2i(0, 11999), "corrupt remainder cannot award a lump sum")

func put(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func clean(path: String) -> void:
	for suffix: String in ["", SaveFile.TEMP, SaveFile.BACKUP, SaveFile.DAMAGED]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))

## Two saves, so that the backup holds the first one.
func saved_profile(path: String) -> CourseProgress:
	var progress := CourseProgress.new(path)
	progress.initialize_stars(STARS)
	progress.register(card, 12.0, 10)
	return progress

func _test_damaged_saves() -> void:
	for label: String in ["empty", "cut", "garbage", "edited"]:
		var path := new_path(label)
		saved_profile(path)
		var text := FileAccess.get_file_as_string(path)
		var broken: String = {
			"empty": "", "cut": text.left(text.length() - 6),
			"garbage": "[_profile\nstars=", "edited": text.replace("stars=50", "stars=5"),
		}[label]
		check(broken != text, "%s save differs from the good one" % label)
		put(path, broken)
		var restored := CourseProgress.new(path)
		check(restored.stars == STARS, "%s save falls back to the previous good copy" % label)
		check(FileAccess.file_exists(path + SaveFile.DAMAGED), "%s save is kept aside" % label)
		restored.register(card, 9.0, 10)
		var next := CourseProgress.new(path)
		check(next.stars == STARS + 10 and next.best_ms(card) == 9000, "progress after a %s save is stored" % label)
		clean(path)

func _test_interrupted_write() -> void:
	var path := new_path("interrupted")
	saved_profile(path)
	put(path + SaveFile.TEMP, "[_prof")
	check(CourseProgress.new(path).stars == STARS + 10, "an unfinished write leaves the current save intact")
	clean(path)

## A full disk takes the text and loses it without a word. On Linux a file that
## belongs to the system behaves like that.
func _test_full_disk() -> void:
	var folder := DirAccess.open("user://")
	var path := new_path("full")
	var progress := saved_profile(path)
	if OS.get_name() != "Linux" or folder.create_link("/proc/self/comm", ProjectSettings.globalize_path(path + SaveFile.TEMP)) != OK:
		clean(path)
		return
	var text := FileAccess.get_file_as_string(path)
	var backup := FileAccess.get_file_as_string(path + SaveFile.BACKUP)
	for i in 2:
		progress.register(card, 9.0, 10)
	check(FileAccess.get_file_as_string(path) == text and FileAccess.get_file_as_string(path + SaveFile.BACKUP) == backup, "a full disk leaves the save and its copy alone")
	folder.remove(path + SaveFile.TEMP)
	progress.flush()
	check(CourseProgress.new(path).stars == progress.stars and progress.stars == STARS + 30, "the game keeps trying and stores everything when there is room again")
	clean(path)

func _test_lost_profile_keeps_saving() -> void:
	var path := new_path("lost")
	put(path, "[_profile\nstars=")
	var progress := CourseProgress.new(path)
	progress.initialize_stars(7)
	progress.register(card, 9.0, 10)
	var next := CourseProgress.new(path)
	check(next.stars == 17 and next.best_ms(card) == 9000, "a new profile starts when no copy can be read")
	clean(path)

func _test_changed_route() -> void:
	var path := new_path("route")
	put(path, "[_profile]\n\nstars=50\ncoins=0\n\n[light]\n\nbest_ms=9000\n")
	var progress := CourseProgress.new(path)
	var changed := card.duplicate() as CourseCard
	changed.revision = 2
	check(progress.record_ms(card) == 9000 and progress.record_ms(changed) == 0 and progress.finished_levels() == 1, "a level with a new route stays finished without a time to beat")
	check(progress.register(changed, 30.0, 10) == 2 and progress.record_ms(changed) == 30000, "the first time on it is a record that pays only for the run")
	check(progress.register(changed, 24.0, 10) == 2 + 2 and CourseProgress.new(path).record_ms(changed) == 24000, "the next ones are compared with it")
	clean(path)

func _test_older_save() -> void:
	var path := new_path("older")
	put(path, "[_profile]\n\nstars=50\n\n[light]\n\nbest_ms=14321\n")
	var progress := CourseProgress.new(path)
	check(progress.stars == 50 and progress.best_ms(card) == 14321, "a 0.3.0 save without a checksum loads")
	progress.register(card, 9.0, 10)
	var older := ConfigFile.new()
	check(older.load(path) == OK and older.get_value("_profile", "stars") == 60, "a new save stays readable as a plain config")
	var chapter := CampaignChapter.new()
	chapter.id = "test"
	chapter.courses = [CourseCard.new(), card]
	put(path, "[_selection]\n\ntest=7\n")
	progress = CourseProgress.new(path)
	check(progress.selected_index(chapter) == 0, "a choice of another type falls back to the first level")
	progress.remember(chapter, 1)
	check(progress.selected_index(chapter) == 1, "and the next choice is remembered")
	clean(path)

func _test_options_and_record() -> void:
	var path := new_path("options")
	var options := PlayerOptions.new(path)
	options.wear(PlayerOptions.WARDROBE.pick(WardrobeItem.Kind.LOOK, "honey"))
	options.save()
	options.enabled[&"MUSIC"] = false
	options.save()
	put(path, "")
	check(PlayerOptions.new(path).worn(WardrobeItem.Kind.LOOK).id == "honey", "damaged settings fall back to the backup")
	clean(path)
	path = new_path("record")
	var record := ArcadeRecord.new(path)
	record.register(5)
	check(not FileAccess.file_exists(path), "a record pickup does not touch the disk")
	record.flush()
	record.register(3)
	record.flush()
	check(ArcadeRecord.new(path).best == 5, "a flushed record persists and never drops")
	clean(path)

## Checkpoints go through a worker. The order and the last value must survive.
func _test_checkpoints() -> void:
	var path := new_path("later")
	var config := ConfigFile.new()
	for i in 40:
		config.set_value("arcade", "best", i)
		SaveFile.write_later(path, config)
	check(SaveFile.read(path).get_value("arcade", "best", -1) == 39, "the last of many checkpoints is stored")
	SaveFile.write_later(path, config)
	config.set_value("arcade", "best", 100)
	SaveFile.write(path, config)
	check(SaveFile.read(path).get_value("arcade", "best", -1) == 100, "a direct save is never overwritten by an older checkpoint")
	clean(path)
	var record := ArcadeRecord.new(path)
	record.register(12)
	record.checkpoint()
	check(ArcadeRecord.new(path).best == 12, "a record survives if the game closes right after a wave")
	record.register(15)
	record.flush()
	check(ArcadeRecord.new(path).best == 15, "the end of a run stores the final record")
	record.register(20)
	record.checkpoint()
	record.retract(15)
	record.flush()
	check(ArcadeRecord.new(path).best == 15, "a record that was taken back leaves the file")
	record.register(20)
	record.checkpoint()
	check(ArcadeRecord.new(path).best == 20, "and can be set again between two waves")
	clean(path)
