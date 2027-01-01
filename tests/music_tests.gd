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
	var journal := "user://music-journal-%d.cfg" % OS.get_process_id()
	app.journal = PlayJournal.new(journal)
	root.add_child(app)
	var music := app.music
	check(AudioServer.get_driver_name() != "Dummy", "music is tested through a real audio output driver")
	check(not music.playing, "music waits until the splash is gone")
	await (app.get_child(-1) as YapSplash).finished
	await wait_audio(0.06)
	check(music.playing and app.screen == GameEntry.Screen.TITLE, "the track starts at the title")
	var before := music.voice().get_playback_position()
	check(music.theme == MusicPlayer.MAIN and music.enabled, "the title opens with the main theme")
	var heard := music.heard_time()
	var began := Time.get_ticks_usec()
	Engine.time_scale = 0.5
	await create_timer(4.0, true, false, true).timeout
	Engine.time_scale = 1.0
	var share := (music.heard_time() - heard) * 1_000_000.0 / (Time.get_ticks_usec() - began)
	check(absf(share - 1.0) < 0.12, "the music keeps its own time in a slowed game: %.2f" % share)
	app._show_menu()
	await app.menu_motion.finished
	app._open_modes()
	await app.menu_motion.finished
	check(music.voice().get_playback_position() > before, "menus retain the intro playhead")
	app._choose_mode(0)
	while app.screen != GameEntry.Screen.RUN:
		await process_frame
	await wait_audio(0.10)
	var level := app.level
	var track := music.voice().stream as AudioStreamOggVorbis
	check(track != null and track.loop and music.voice().get_playback_position() > before, "a level goes on with the same loop")
	var beat := music.theme.position(music.voice().get_playback_position())
	level.session.hard_started.emit()
	var tense := music.theme.position(music.voice().get_playback_position())
	check(music.theme == MusicPlayer.HARD and music.playing, "hard mode has a tense version")
	check(absf(fposmod(tense - beat + 16.0, 32.0) - 16.0) < 0.3, "it takes over on the same beat and chord (%.2f, %.2f)" % [beat, tense])
	await wait_audio(MusicPlayer.BLEND_TIME + 0.15)
	check(music._voices.filter(func(voice: AudioStreamPlayer) -> bool: return voice.playing).size() == 1, "the previous version stops after the blend")
	level.restart()
	check(music.theme == MusicPlayer.MAIN, "a restart calms the music down")
	await wait_audio(MusicPlayer.BLEND_TIME + 0.15)
	var playback_id := music.voice().get_stream_playback().get_instance_id()
	var main_voice := music.voice()
	music.set_hard(true)
	await wait_audio(0.10)
	var amplitude := main_voice.volume_linear
	music.set_hard(false)
	check(music.voice() == main_voice and is_equal_approx(main_voice.volume_linear, amplitude), "a reversed crossfade keeps the current gain")
	check(main_voice.get_stream_playback().get_instance_id() == playback_id, "a rapid restart reuses the playing stream")
	await wait_audio(MusicPlayer.BLEND_TIME + 0.1)
	check(music._voices.filter(func(v: AudioStreamPlayer) -> bool: return v.playing).size() == 1, "the reversed fade stops only the outgoing voice")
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
	before = music.voice().get_playback_position()
	app.level.hud._activate("left")
	app.level.hud._activate("jump")
	await wait_audio(0.12)
	check(app.screen == GameEntry.Screen.MENU and music.voice().get_playback_position() > before, "the main menu goes on with the music")
	music.stop()
	app.queue_free()
	await wait_audio(0.15)
	for file: String in [path, journal]:
		for copy: String in ["", SaveFile.BACKUP]:
			if FileAccess.file_exists(file + copy):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(file + copy))
	print("RESULT: ",failures," failures")
	quit(0 if failures==0 else 1)
