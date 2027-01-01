class_name GhostTests
extends SceneTree
## The endless mode with a hero who fades away.

const TICK := 1.0 / 60.0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if value:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)

func wait(ticks: int) -> void:
	for i in ticks:
		await physics_frame

func run_veil(veil: GhostVeil, seconds: float, hard := false) -> void:
	for i in roundi(seconds / TICK):
		veil.advance(TICK, hard)

func _run() -> void:
	_test_rhythm()
	await _test_level()
	await create_timer(0.3).timeout
	print("RESULT: ", failures, " failures")
	quit(1 if failures else 0)

func _test_rhythm() -> void:
	var rhythm := GhostRhythm.new()
	var veil := GhostVeil.new(rhythm)
	var warnings: Array[int] = [0]
	veil.fading.connect(func() -> void: warnings[0] += 1)
	run_veil(veil, rhythm.first_seen - 0.1)
	check(veil.phase == GhostVeil.Phase.SEEN and veil.opacity() == 1.0, "the hero is visible while the player looks around")
	run_veil(veil, 0.2)
	check(veil.phase == GhostVeil.Phase.WARNING and warnings[0] == 1 and veil.opacity() > 0.5, "a warning comes before the hero fades")
	run_veil(veil, rhythm.warning)
	check(veil.phase == GhostVeil.Phase.GONE and veil.opacity() == 0.0, "the hero is out of sight")
	veil.glimpse()
	check(veil.opacity() > 0.5, "a star shows the silhouette")
	run_veil(veil, rhythm.glimpse + 0.05)
	check(veil.opacity() == 0.0, "the silhouette goes out again")
	run_veil(veil, rhythm.gone - rhythm.glimpse + rhythm.back)
	check(veil.phase == GhostVeil.Phase.SEEN, "the hero comes back")
	run_veil(veil, rhythm.seen + rhythm.warning)
	veil.postpone(3.0)
	check(veil.phase == GhostVeil.Phase.BACK, "hard mode begins with a visible hero")
	for hard: bool in [false, true]:
		var share := _visible_share(rhythm, hard)
		check(share > 0.08 and share < 0.3, "the hero is a ghost most of the time (%d%% visible)" % roundi(share * 100.0))

## The part of a long run in which the picture of the hero can be seen.
func _visible_share(rhythm: GhostRhythm, hard: bool) -> float:
	var veil := GhostVeil.new(rhythm)
	run_veil(veil, rhythm.first_seen, hard)
	var seen := 0.0
	var ticks := roundi(60.0 / TICK)
	for i in ticks:
		veil.advance(TICK, hard)
		seen += veil.opacity()
	return seen / ticks

func _test_level() -> void:
	var app := preload("res://scenes/game.tscn").instantiate() as GameEntry
	var path := "user://ghost-test-%d" % OS.get_process_id()
	app.record = ArcadeRecord.new(path + ".record")
	app.ghost_record = ArcadeRecord.new(path + ".ghost")
	app.progress = CourseProgress.new(path + ".progress")
	app.options = PlayerOptions.new(path + ".options")
	app.journal = PlayJournal.new(path + ".journal")
	root.add_child(app)
	while app.screen != GameEntry.Screen.TITLE:
		await process_frame
	app._start_run(app.arcades[1])
	await wait(30)
	var level := app.level
	var avatar := level.player.avatar
	check(level.veil != null and level.arcade != null and level.arcade.rules == app.arcade_profile, "the ghost mode plays by the rules of the arcade")
	check(avatar.presence == 1.0, "a new run starts with a visible hero")
	var toy := level.diorama.piece_nodes[0] as PrimitivePiece
	check(toy.veil == app.ghost_card.toy_veil and toy.veil.a > 0.0, "the toys of the run wear the paint of the picker")
	level.veil._enter(GhostVeil.Phase.WARNING, 0.05)
	await wait(12)
	check(level.veil.phase == GhostVeil.Phase.GONE and avatar.self_modulate.a == 0.0 and avatar.concealed, "the picture follows the veil")
	level.player.landed.emit(30.0)
	check(level.veil.opacity() == 0.0, "tiny contacts do not betray the ghost")
	level.player.landed.emit(400.0)
	await wait(2)
	check(avatar.self_modulate.a > 0.3 and avatar.concealed, "a landing briefly reveals the silhouette only")
	await wait(15)
	check(avatar.self_modulate.a == 0.0, "the landing fades within a quarter second")
	var height := level.player.position.y
	level.player.request_jump()
	await wait(8)
	check(level.player.position.y < height - 20.0 and avatar.trail.is_empty(), "an unseen hero jumps as usual and leaves no trail")
	check(avatar.marks.modulate.a == 1.0 and avatar.marks.is_processing(), "the dust of the jump shows where it was")
	level.session.pause()
	var left := level.veil._left
	await create_timer(0.2).timeout
	check(level.veil._left == left and avatar.self_modulate.a == 0.0, "a pause neither shows the hero nor moves the rhythm")
	level.session.resume()
	level.session.collect(0)
	await wait(2)
	check(avatar.self_modulate.a > 0.4, "a star shows the hero for a moment")
	level.veil._glimpse = 0.0
	level.session.finish(RunSession.EndReason.CRUSH)
	check(avatar.presence == 1.0 and not avatar.concealed, "the result shows where the hero was")
	check(app.ghost_record.best == 1 and app.record.best == 0, "the ghost mode keeps its own record")
	level.restart()
	check(avatar.presence == 1.0 and level.veil.phase == GhostVeil.Phase.SEEN, "a restart begins visibly")
	level.session.finish(RunSession.EndReason.CRUSH)
	app._return_to_picker(level)
	check(app.front.room.installation.scene_file_path == app.ghost_card.preview_path and app.preview.ready(app.front, app.ghost_card), "leaving a run shows the toy of the same mode")
	await wait(5)
	app._start_run(app.arcades[0])
	await wait(5)
	check(app.level.veil == null, "the timed mode has no veil")
	paused = false
	app.queue_free()
	await process_frame
	for suffix: String in [".record", ".ghost", ".progress", ".options", ".journal"]:
		for copy: String in ["", SaveFile.BACKUP]:
			if FileAccess.file_exists(path + suffix + copy):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix + copy))
