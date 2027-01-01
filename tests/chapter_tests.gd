extends SceneTree

var app: GameEntry
var failures := 0
var save_path := "user://chapter-%d.cfg" % OS.get_process_id()
var title_y: float

func check_title() -> void:
	var label := app.modes.mode_name
	var aligned := absf(label.position.y + label.optical_center_y() - title_y) < 0.6
	for i in 2:
		aligned = aligned and absf(app.modes.marker.target(i).get_center().y - title_y) < 0.6
	check(aligned, "common optical center and arrows for " + label.value)

func check_rotation() -> void:
	var room := app.front.room
	var top := INF
	for piece in LevelDesign.describe_installation(room.installation):
		var vertices := LevelDesign.vertices(piece)
		for i in 72:
			var rotation := Basis(Vector3.UP, TAU * i / 72.0)
			var polygon := LevelDesign.project_vertices(vertices, rotation, Vector3.ZERO)
			top = minf(top, LevelDesign.polygon_bounds(polygon).position.y)
	var world := LevelDesign.canvas_to_wall(Vector2(LevelDesign.WALL_ORIGIN.x, top))
	var edge := room.camera.unproject_position(world).y * room.scene_container.size.y / room.scene_viewport.size.y
	var title_bottom := title_y + app.modes.mode_name.point_size * 0.65
	if app.modes.locked:
		title_bottom = app.modes.badge_center.y + app.modes.record_digits.point_size * 0.55
	check(edge > title_bottom, "%s clears the rotating shadow by %.1f" % [app.modes.mode_name.value, edge - title_bottom])

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	print("PASS: " if ok else "FAIL: ", message)
	failures += int(not ok)

func frames(count: int) -> void:
	for i in count:
		await process_frame

func settle(launching := false) -> void:
	var deadline := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < deadline:
		OS.delay_msec(1)
		await process_frame
		if app.level or (not launching and not app.front.is_sliding() and not app.preview._pending):
			break
	await frames(2)

func capture(label: String) -> void:
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/chapter-%s-%d.png" % [label, root.size.y])

func _run() -> void:
	TranslationServer.set_locale("ru")
	app = GameEntry.new()
	app.progress = CourseProgress.new(save_path)
	app.progress.initialize_stars(49)
	app.record = ArcadeRecord.new(save_path + ".arcade")
	app.ghost_record = ArcadeRecord.new(save_path + ".ghost")
	app.journal = PlayJournal.new(save_path + ".journal")
	app.ghost_record.register(7)
	root.add_child(app)
	await frames(110)
	var cards := app.campaign.all_courses()
	var workshop := app.campaign.chapters[1]
	var slope := workshop.courses[0]
	check(cards.all(func(c: CourseCard) -> bool: return not ResourceLoader.has_cached(c.run_path) and not ResourceLoader.has_cached(c.preview_path)), "boot keeps every campaign stage out of cache")
	app._show_menu()
	await frames(25)
	app._open_modes()
	await frames(25)
	title_y = app.modes.mode_name.position.y + app.modes.mode_name.optical_center_y()
	for label: MenuText in [app.modes.heading, app.modes.mode_name, app.modes.caption, app.modes.record_digits]:
		check(label.get_child_count() == 0, "picker text does not allocate a viewport per word")
	var header := app.modes.heading
	var name_rect := app.modes.mode_name.get_rect()
	check(is_equal_approx(header.get_rect().get_center().x, name_rect.get_center().x) and header.get_rect().end.y < name_rect.position.y, "mode caption sits above the centered title")
	check(header.tint == GameArt.PALETTE.text and app.modes.mode_name.material == app.modes.title_ink and app.modes.mode_name.point_size > 1.6 * header.point_size, "the mode name leads by size, without a frame")
	check_title()
	check_rotation()
	await capture("timed")
	app._navigate(1)
	await settle()
	check_title()
	check(app.modes.mode_name.value == tr("GHOST") and app.modes.record_digits.value == "7" and app.chapter == null, "the ghost mode stands next to the timed one and has its own record")
	await capture("ghost")
	# Interrupt a real slide. The last choice must own the room, including
	# its two reflection passes, before the next level can launch.
	app._navigate(1)
	for frame in 200:
		await process_frame
		if app.front.is_sliding():
			break
	check(app.front.is_sliding(), "a single request starts a slide")
	var interrupted := app.front.slide
	var original := app.front.room.rotor
	await frames(6)
	var before_reverse := original.position.x
	app._navigate(-1)
	check(is_equal_approx(original.position.x, before_reverse), "reversing preserves the current pose")
	await frames(9)
	check(interrupted != null and not interrupted.is_running(), "the interrupted slide finishes within nine frames at 60 Hz")
	await settle()
	check(is_instance_valid(original) and app.front.room.rotor == original and is_equal_approx(original.position.x, LevelDesign.RIG_CENTER.x), "reversal brings the original rotor home")
	check(app.preview.ready(app.front, app.modes.mode) and app.front.room.floor_reflection.extra_plain_disk == null, "reversing a slide releases the other disk and settles on the selected card")
	app._navigate(1)
	await settle()
	check_title()
	check(app.modes.mode_name.value == tr("CHAPTER_LAMP") and not ResourceLoader.has_cached(cards[0].run_path), "chapter preview does not load the run")
	await capture("lamp")
	app._navigate(1)
	await settle()
	check(app.modes.lock.visible and app.modes.record_digits.value == "49/50" and app.front.room.rotor.visible and app.front.room.installation.scene_file_path == workshop.teaser_path, "49 stars shows the locked chapter's dedicated preview")
	check_title()
	check(not app.modes.caption.visible and app.modes.record_digits.visible, "locked chapter shows the numeric goal without a caption")
	var padlock := app.modes.lock
	check(padlock.position.y - 58.0 * padlock.scale.y > title_y + app.modes.mode_name.point_size * 0.55 and padlock.position.y + 52.0 * padlock.scale.y < app.modes.badge_center.y - app.modes.record_digits.point_size * 0.5, "padlock fits between the title and the star count")
	check_rotation()
	await capture("lock")
	var teaser_id := app.front.room.installation.get_instance_id()
	app._navigate(0)
	await frames(4)
	check(app.screen == GameEntry.Screen.MODES and not ResourceLoader.has_cached(slope.preview_path) and not ResourceLoader.has_cached(slope.run_path), "confirm stays in the picker without loading a playable stage")
	check(not is_zero_approx(app.modes.lock.rotation) and app.modes.mode_name.material == app.modes.locked_ink, "lock reacts, and the name of a closed chapter is muted")
	app._navigate(0)
	await frames(20)
	check(is_zero_approx(app.modes.lock.rotation) and app.front.room.installation.get_instance_id() == teaser_id, "repeated confirm settles without replacing the preview")
	TranslationServer.set_locale("en")
	await frames(4)
	check_title()
	check(app.modes.mode_name.value == "workshop" and app.modes.heading.value == "game mode" and not app.modes.caption.visible, "lock localizes in place without restoring a caption")
	await capture("en")
	TranslationServer.set_locale("ru")
	app._navigate(1)
	await settle()
	check_title()
	for chapter: CampaignChapter in app.campaign.chapters.slice(2):
		check(app.modes.lock.visible and app.modes.record_digits.value == "49/%d" % chapter.required_stars and app.front.room.installation.scene_file_path == chapter.teaser_path, "every next locked chapter has its own goal and preview")
		await capture(chapter.id)
		app._navigate(1)
		await settle()
	check_title()
	check(not app.modes.lock.visible and app.modes.mode == null, "right still reaches Back")
	app._navigate(-1)
	await settle()
	app._go_back()
	await frames(25)
	check(app.screen == GameEntry.Screen.MENU, "system Back goes straight to the lobby")
	app._open_modes()
	await frames(25)
	app._navigate(0)
	await frames(6)
	app.level.session.collect(0)
	app.level.session.pause()
	app._return_to_picker(app.level)
	for i in 3:
		app._navigate(1)
	await settle()
	check(app.progress.stars == 50 and not app.modes.lock.visible and app.front.room.installation.scene_file_path == slope.preview_path, "49 to 50 via timed play immediately shows the unlocked preview")
	check_title()
	await capture("open")
	app._navigate(0)
	await settle()
	await frames(25)
	check_title()
	check_rotation()
	await capture("slope")
	app._navigate(0)
	await settle(true)
	check(app.level != null and app.level.mode.card == slope and app.level.session.has_next_course and app.progress.stars == 50, "workshop starts without spending stars and offers a second course")
	if app.level:
		app._return_to_picker(app.level)
	app._navigate(1)
	await settle()
	check_title()
	check_rotation()
	var spool := app.front.room.installation.get_node("Carrier") as Node3D
	var pose := spool.transform
	await frames(12)
	check(not pose.is_equal_approx(spool.transform), "spool moves independently during preview")
	await capture("spool")
	for i in workshop.courses.size() - 2:
		app._navigate(1)
		await settle()
	app._navigate(0)
	await settle(true)
	check(app.level != null and app.level.mode.card == workshop.courses[-1] and not app.level.session.has_next_course, "last course has no nonexistent Next")
	if app.level:
		app._return_to_picker(app.level)
	app._close_courses()
	app._navigate(-1)
	app._navigate(0)
	await settle()
	check(not app.modes.heading.visible and app.modes.trail.badges.size() == 5, "no level number above the five sockets")
	check_title()
	await capture("trail")
	for i in app.courses.size():
		check_title()
		check_rotation()
		if i + 1 < app.courses.size():
			app._navigate(1)
			await settle()
	app._navigate(1)
	app._navigate(1)
	await settle()
	app._navigate(1)
	app._navigate(0)
	app._navigate(1)
	app._navigate(1)
	await settle()
	check(app.level == null and app.modes.mode == cards[3] and app.front.room.installation.scene_file_path == cards[3].preview_path, "rapid input drops stale launches and previews")
	app._navigate(0)
	app._go_back()
	await settle()
	check(app.screen == GameEntry.Screen.MODES and app.level == null, "Back cancels an outstanding level request")
	app._navigate(0)
	check(app.course_index == 3 and CourseProgress.new(save_path).selected_index(app.chapter) == 3, "selection persists by course id")
	app._navigate(1)
	app._navigate(1)
	app._navigate(0)
	app._navigate(0)
	await settle()
	check(app.course_index == 4 and app.front.room.installation.scene_file_path == cards[4].preview_path, "Back item keeps last real course")
	app._navigate(1)
	app._navigate(1)
	app._navigate(-1)
	app._navigate(0)
	app._navigate(0)
	await settle()
	check(app.course_index == 0, "Back to the left of the first course preserves index zero")
	var path := cards[1].preview_path
	cards[1].preview_path = "res://missing-chapter-test.tscn"
	app._navigate(1)
	await settle()
	check(app.modes.failed and not app.front.room.rotor.visible, "failed preview cannot leave a mismatched model")
	cards[1].preview_path = path
	app._navigate(0)
	await settle()
	check(not app.modes.failed and app.preview.ready(app.front, cards[1]), "confirm retries the correct preview")
	await test_trail(cards)
	var profile := CourseProgress.new(save_path + ".win")
	profile.initialize_stars(37)
	profile.register(cards[3], 18, 16)
	check(profile.stars == 53 and workshop.unlocked(profile.stars), "37 to 53 via a trial opens the same lock")
	app.queue_free()
	await frames(3)
	for path_suffix: String in ["", ".arcade", ".ghost", ".win", ".journal"]:
		for copy: String in ["", SaveFile.BACKUP]:
			if FileAccess.file_exists(save_path + path_suffix + copy):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path + path_suffix + copy))
	print("RESULT: ", failures, " failures")
	quit(int(failures > 0))

func test_trail(cards: Array[CourseCard]) -> void:
	var trail := app.modes.trail
	var window_ok := true
	for count in [1, 5, 8, 9, 20, 40, 50, 100]:
		var data: Array[CourseCard] = []
		for i in count:
			var card := cards[i % cards.size()].duplicate() as CourseCard
			card.course_id = str(i)
			data.append(card)
		trail.open(data, app.progress)
		app.modes.relayout()
		for i in count:
			trail.select(i)
			trail._set_phase(1.0)
			var extent := absf(trail._point(i).x) + GameArt.PALETTE.trail_drop + 4
			window_ok = window_ok and extent * trail.scale.x < app.modes.trail_clip.size.x * 0.5
		if count == 50:
			trail.select(22)
			trail.badges[21] = true
			trail.badges[22] = true
			trail.reset_motion()
			var bounds := app.modes.trail_clip.get_global_rect()
			check(is_zero_approx(bounds.position.x) and is_equal_approx(bounds.end.x, root.get_visible_rect().end.x), "long chains extend to both screen edges")
			await frames(3)
			await capture("long")
	check(window_ok, "the selector stays inside the clipped window at every index, 1 to 100 courses")
