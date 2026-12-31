class_name MusicTests
extends SceneTree
var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func check(value: bool, message: String) -> void:
	if value:
		print("PASS: ",message)
	else:
		failures += 1
		printerr("FAIL: ",message)
func wait_audio(seconds: float) -> void:
	await create_timer(seconds,true).timeout
func _run() -> void:
	var app := load("res://scenes/game.tscn").instantiate() as GameEntry
	var path := "user://music-progress-%d.cfg" % OS.get_process_id()
	app.progress = CourseProgress.new(path)
	app.record = ArcadeRecord.new("user://music-test-%d.cfg" % OS.get_process_id())
	app.options = PlayerOptions.new("user://music-options-test-%d.cfg" % OS.get_process_id())
	root.add_child(app)
	var music := app.music
	check(AudioServer.get_driver_name() != "Dummy", "music is tested through a real audio output driver")
	check(not music.playing, "music waits until the splash is gone")
	await (app.get_child(-1) as YapSplash).finished
	await wait_audio(0.06)
	check(music.playing and app.screen == GameEntry.Screen.TITLE, "the track starts at the title")
	var before := music.voice().get_playback_position()
	check(music.theme == MusicPlayer.MENU and music.enabled, "the title opens with the theme of the menu")
	app._show_menu()
	await app.menu_motion.finished
	app._open_modes()
	await app.menu_motion.finished
	check(music.voice().get_playback_position() > before, "menus retain the intro playhead")
	app._choose_mode(0)
	while app.screen != GameEntry.Screen.RUN:
		await process_frame
	var entered := Time.get_ticks_msec()
	await wait_audio(0.10)
	var level := app.level
	var track := music.voice().stream as AudioStreamOggVorbis
	check(music.theme == MusicPlayer.ARCADE and track != null and track.loop, "the arcade has its own loop")
	# The first frames of a room can be slow without a video card.
	var since := (Time.get_ticks_msec() - entered) / 1000.0
	check(music.voice().get_playback_position() < since + 0.35, "entering a level starts its music from the first beat")
	await wait_audio(MusicPlayer.BLEND_TIME + 0.1)
	check(music._voices.filter(func(voice: AudioStreamPlayer) -> bool: return voice.playing).size() == 1, "the previous theme stops after the blend")
	var playback_id := music.voice().get_stream_playback().get_instance_id()
	level.session.collect(0)
	check(level.feedback.pickup.playing and level.feedback.pickup.stream.get_length() < 0.5, "collecting a star starts the short pickup cue")
	level.hud._activate("pause")
	check(level.feedback.button.playing and level.feedback.button.stream == GameFeedback.PRESS_SOUND,"pause plays the button cue")
	level.hud._activate("right")
	check(level.feedback.button.playing and level.feedback.button.stream == GameFeedback.SELECT_SOUND,"navigating the paused menu plays the selection cue")
	before = music.voice().get_playback_position()
	await wait_audio(0.35)
	check(music.playing and not music.voice().stream_paused and music.voice().get_playback_position()>before+0.1,"music advances while gameplay is paused")
	before = music.voice().get_playback_position()
	level.restart()
	await wait_audio(0.2)
	check(music.voice().get_stream_playback().get_instance_id()==playback_id and music.voice().get_playback_position()>before,"restart preserves the same playback and does not restart the song")
	level.session.finish(RunSession.EndReason.FALL)
	before = music.voice().get_playback_position()
	await wait_audio(0.2)
	check(music.playing and music.voice().get_playback_position()>before,"music also continues on game over")
	music.voice().seek(track.get_length()-0.12)
	await wait_audio(0.5)
	check(music.playing and music.voice().get_playback_position()<1.0,"track wraps to the beginning at its actual end")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(app.record.file_path))
	app.level.hud._activate("left")
	app.level.hud._activate("jump")
	await wait_audio(0.12)
	check(app.screen == GameEntry.Screen.MENU and music.voice().get_playback_position() < 0.25, "return to the main menu restarts the theme")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	music.stop()
	app.queue_free()
	await wait_audio(0.15)
	print("RESULT: ",failures," failures")
	quit(0 if failures==0 else 1)
