extends SceneTree
## Run with --fixed-fps 60 --disable-vsync and a real display.
## Compare timings only on the same renderer, hardware and viewport.

const BURSTS := 3
const CHANGES := 40
const FRAMES_PER_CHANGE := 9
const SETTLE_LIMIT := 150
const MIB := 1048576.0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var app := preload("res://scenes/game.tscn").instantiate() as GameEntry
	var tag := "user://carousel-%d" % OS.get_process_id()
	app.progress = CourseProgress.new(tag + "-progress.cfg")
	app.options = PlayerOptions.new(tag + "-options.cfg")
	app.journal = PlayJournal.new(tag + "-journal.cfg")
	root.add_child(app)
	while app.screen != GameEntry.Screen.TITLE:
		await process_frame
	app._show_menu()
	await app.menu_motion.finished
	app._open_modes()
	await app.menu_motion.finished
	for i in app.arcades.size():
		app._navigate(1)
	app._navigate(0)
	for i in 72:
		await process_frame
	if app.screen != GameEntry.Screen.COURSES:
		printerr("FAIL: could not open the first chapter")
		quit(1)
		return
	var times: Array[float] = []
	var slow := 0
	var wrong := 0
	for n in BURSTS:
		var before := Time.get_ticks_usec()
		for i in CHANGES:
			app._navigate(-1 if i % 10 >= 5 else 1)
			for j in FRAMES_PER_CHANGE:
				await process_frame
				var now := Time.get_ticks_usec()
				var ms := (now - before) * 0.001
				times.append(ms)
				slow += int(ms > 50.0)
				before = now
		var frames := 0
		var card := app.courses[app.course_index] if app.course_index < app.courses.size() else null
		while frames < SETTLE_LIMIT and card and not app.preview.ready(app.front, card):
			await process_frame
			frames += 1
		if not card or app.modes.mode != card or not app.preview.ready(app.front, card):
			wrong += 1
		for i in 30:
			await process_frame
		print("BURST %d settle=%d nodes=%d static=%.1f MiB video=%.1f MiB" % [
			n, frames, Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.MEMORY_STATIC) / MIB,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / MIB])
	times.sort()
	print("FRAME n=%d p50=%.3f p95=%.3f p99=%.3f max=%.3f slow=%d wrong=%d" % [
		times.size(), times[times.size() / 2], times[floori(times.size() * 0.95)],
		times[floori(times.size() * 0.99)], times.back(), slow, wrong])
	app.queue_free()
	await process_frame
	quit(1 if wrong else 0)
