extends SceneTree

# The last step quits through the game itself, so the result is printed on exit.
var failures := 0
var leaving := false
var app: GameEntry
var save_path := "user://back-%d.cfg" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("_run")

func _finalize() -> void:
	if not leaving:
		failures += 1
		printerr("FAIL: the game quit too early")
	for suffix: String in ["", ".record", ".options", ".journal"]:
		for copy: String in ["", SaveFile.BACKUP]:
			if FileAccess.file_exists(save_path + suffix + copy):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path + suffix + copy))
	print("RESULT: ", failures, " failures")

func check(value: bool, message: String) -> void:
	if value:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)

func frames(count: int) -> void:
	for i in count:
		await process_frame

func _run() -> void:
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
	app.menu.selection = 2
	app.menu.navigate(0)
	check(app.menu.page == &"STATS", "a menu page is open")
	# Android can deliver two notifications for one press.
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(3)
	check(app.menu.page.is_empty(), "Back closes the page and stays in the game")
	app._go_back()
	await frames(3)
	check(app.screen == GameEntry.Screen.MENU, "Escape stays in the main menu")
	leaving = true
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(10)
	check(false, "Back leaves the game from the main menu")
	quit(1)
