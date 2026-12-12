extends SceneTree

var failures := 0
var level: ChickenLevel

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ",message)
	else:
		failures += 1
		printerr("FAIL: ",message)

func steps(count: int) -> void:
	for i in count:
		await physics_frame

func tap(action: String) -> void:
	var hit := level.hud.touch_rect(action)
	var point := hit.get_center() if action == "pause" else Vector2(hit.get_center().x, hit.end.y - 2)
	touch_at(point)

func touch_at(point: Vector2) -> void:
	send_touch(point, true)
	send_touch(point, false)

func send_touch(point: Vector2, pressed: bool, index: int = 1) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)

func _run() -> void:
	root.size = Vector2i(540,960)
	var entry := load("res://scenes/game.tscn").instantiate() as GameEntry
	var record_path := "user://arcade-test-%d.cfg" % OS.get_process_id()
	entry.record = ArcadeRecord.new(record_path)
	root.add_child(entry)
	check(entry.screen == GameEntry.Screen.SPLASH and not entry.music.playing, "splash opens silently")
	await steps(100)
	check(entry.screen == GameEntry.Screen.TITLE and not entry.menu.visible, "intro is displayed without menu controls")
	touch_at(Vector2(root.size) * 0.55)
	var key_rect := entry.navigation.keys[0].get_global_rect()
	await steps(10)
	check(entry.menu_reveal > 0.0 and entry.menu_reveal < 1.0 and entry.navigation.keys[0].get_global_rect() == key_rect, "the menu drops behind stationary controls")
	await steps(13)
	check(entry.screen == GameEntry.Screen.MENU and entry.menu.visible, "a touch on the title drops in the main menu")
	var haptic_pulses: Array[int] = []
	entry.ui_feedback.pulse_requested.connect(func(duration: int, _strength: float) -> void: haptic_pulses.append(duration))
	var next_button := entry.navigation.buttons[1].get_global_rect().get_center()
	var next_key := entry.navigation.keys[1]
	send_touch(next_button, true)
	check(entry.menu.selection == 1 and next_key.pressure == 1.0, "touch-down selects the next item and fully depresses the key")
	check(entry.ui_feedback.button.playing and entry.ui_feedback.button.stream == GameFeedback.SELECT_SOUND and haptic_pulses == [22], "touch-down plays the selection sound and requests one tactile click")
	var outside_button := Vector2(12, 80)
	send_touch(outside_button, true, 2)
	send_touch(outside_button, false, 2)
	await steps(12)
	check(next_key.pressure == 1.0 and entry.menu.selection == 1 and haptic_pulses == [22], "holding a menu key leaves it down without repeating the action")
	send_touch(outside_button, false)
	await steps(6)
	check(next_key.pressure == 0.0 and entry.menu.selection == 1 and haptic_pulses == [22], "releasing outside the key raises it without activating it again")
	var play_row := entry.menu.hit_rows[0].get_global_rect().get_center()
	send_touch(play_row, true)
	check(entry.menu.selection == 0, "touch-down on a menu row selects it")
	send_touch(play_row, false)
	check(entry.screen == GameEntry.Screen.MENU, "releasing the selected row does not also open it")
	send_touch(play_row, true)
	check(entry.screen == GameEntry.Screen.MODES and entry.ui_feedback.button.stream == GameFeedback.PRESS_SOUND, "touch-down on the selected play row opens the mode picker and plays the press sound")
	send_touch(play_row, false)
	await steps(10)
	check(entry.navigation.keys[0].get_global_rect() == key_rect, "the same controls stay fixed as the menu slides away")
	await steps(14)
	check(entry.screen == GameEntry.Screen.MODES, "play opens the mode picker")
	var old_installation := entry.front.room.installation
	var mode_click := InputEventMouseButton.new()
	mode_click.button_index = MOUSE_BUTTON_LEFT
	mode_click.position = entry.navigation.buttons[1].get_global_rect().get_center()
	mode_click.pressed = true
	root.push_input(mode_click, true)
	check(entry.mode_index == 1 and entry.front.is_sliding() and next_key.pressure == 1.0, "mouse-down selects the next mode and depresses the key")
	await steps(12)
	check(entry.front.is_sliding() and entry.front.room.floor_reflection.extra_plain_disk != null, "carousel slides both turntables with the reflection capture")
	check(next_key.pressure == 1.0, "the key stays down while the mouse is held")
	var mode_release := mode_click.duplicate() as InputEventMouseButton
	mode_release.pressed = false
	root.push_input(mode_release, true)
	await steps(18)
	check(next_key.pressure == 0.0, "releasing the mouse raises the key")
	check(not entry.mode_catalog[entry.mode_index].is_timed() and entry.front.room.installation != old_installation, "right selects the course preview")
	touch_at(entry.navigation.buttons[1].get_global_rect().get_center())
	await steps(30)
	check(entry.modes.mode == null and not entry.front.room.rotor.visible, "back is a carousel item with an empty room")
	touch_at(entry.navigation.buttons[2].get_global_rect().get_center())
	await steps(24)
	check(entry.screen == GameEntry.Screen.MENU, "confirming the back item returns to the list")
	touch_at(entry.menu.hit_rows[0].get_global_rect().get_center())
	await steps(24)
	var start_button := entry.navigation.buttons[2].get_global_rect().get_center()
	send_touch(start_button, true)
	level = entry.level
	var confirm_key := entry.navigation.keys[2]
	check(entry.screen == GameEntry.Screen.RUN and confirm_key.pressure == 1.0 and level.hud.touch_actions.is_empty(), "touch-down on confirm starts the run without carrying the touch into gameplay")
	check(level.hud.keys["left"] == entry.navigation.keys[0], "the level uses the same navigation key instance")
	check(level.session.timed and level.session.remaining == 20.0 and not paused, "confirm starts the timed run")
	await steps(12)
	check(confirm_key.pressure == 1.0, "holding confirm through the transition keeps the key down")
	send_touch(start_button, false)
	await steps(6)
	check(confirm_key.pressure == 0.0, "confirm rises when released in the level")
	level.session.collect(0)
	check(ArcadeRecord.new(record_path).best == 1, "arcade record persists across reloads")
	level.session.finish(RunSession.EndReason.TIME)
	check(level.hud.menu.new_record and level.hud.menu.score_view.position.y < level.hud.menu.heading_view.position.y, "record result places the score above its heading")
	level.hud.menu.pulse_heading(1.0)
	check(level.hud.menu.heading_view.tint == GameArt.PALETTE.accent and level.hud.menu.heading_view.scale.x > 1.0, "a new record uses the orange celebration heading and pulse")
	tap("jump")
	level.session.collect(0)
	level.session.finish(RunSession.EndReason.TIME)
	check(not level.hud.menu.new_record, "equaling the record after restart shows the normal result")
	level.hud.menu.pulse_heading(1.0)
	check(level.hud.menu.heading_view.scale == Vector2.ONE, "an ordinary result heading does not pulse")
	tap("right")
	tap("jump")
	await steps(10)
	check(is_instance_valid(level) and entry.menu.get_index() > level.get_index() and entry.menu_reveal > 0.0 and entry.menu_reveal < 1.0, "return animates above the still visible level")
	await steps(16)
	check(not paused and entry.screen == GameEntry.Screen.MENU and entry.menu.visible, "result menu returns directly to the main list")
	touch_at(entry.menu.hit_rows[0].get_global_rect().get_center())
	await steps(24)
	check(entry.modes.best == 1, "mode selector shows the record")
	touch_at(entry.navigation.buttons[1].get_global_rect().get_center())
	await steps(30)
	touch_at(entry.navigation.buttons[2].get_global_rect().get_center())
	level = entry.level
	check(not level.session.timed and level.session.targets.size() == 3 and level.player.allow_air_jump, "course uses fixed goals, no deadline, and two jumps")
	check(is_equal_approx((level.hud.stage_view.model.mesh as TextMesh).depth, (level.hud.score_view.model.mesh as TextMesh).depth),"stage lettering has the same extrusion as the score")
	_test_course_data()
	await _test_air_jump()
	await _test_retry_and_transition()
	level.restart()
	await _walk_course()
	check(ArcadeRecord.new(record_path).best==1,"course pickups do not change the arcade record")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(record_path))
	entry.queue_free()
	await create_timer(0.15, true).timeout
	print("RESULT: ",failures," failures")
	quit(0 if failures==0 else 1)

func _test_air_jump() -> void:
	await steps(8)
	check(level.player.is_on_floor(),"first stage spawns on a safe support")
	level.player.request_jump()
	await steps(6)
	var first_y := level.player.position.y
	level.player.request_jump()
	await steps(3)
	check(level.player.position.y<first_y and not level.player.air_jump_available,"airborne press spends the additional jump")
	var previous_speed := level.player.velocity.y
	level.player.request_jump()
	await steps(3)
	check(level.player.velocity.y>previous_speed,"third press cannot reset upward speed")
	await steps(80)
	check(level.player.is_on_floor() and level.player.air_jump_available,"landing restores the air jump")

func _test_course_data() -> void:
	var room := Rect2(Vector2.ZERO,Vector2(level.diorama.scene_viewport.size))
	var texture := Rect2(Vector2.ZERO,Vector2(level.diorama.wall_viewport.size))
	var jump_height := SquarePlayer.JUMP_SPEED*SquarePlayer.JUMP_SPEED/SquarePlayer.GRAVITY
	var starts_clear := true
	var top_visible := true
	for stage in preload("res://assets/modes/course.tres").stages:
		var scene := stage.installation.instantiate()
		var half := SquarePlayer.BODY_SIZE*0.5
		var p := stage.start
		var bounds := PackedVector2Array([p-half,p+Vector2(half.x,-half.y),p+half,p+Vector2(-half.x,half.y)])
		for piece in LevelDesign.describe_installation(scene):
			var shape := LevelDesign.projected_polygon(piece,deg_to_rad(stage.start_angle_degrees))
			starts_clear = starts_clear and Geometry2D.intersect_polygons(bounds,shape).is_empty()
			for tick in 36:
				for offset in [-stage.disk_travel,stage.disk_travel]:
					var span := LevelDesign.polygon_bounds(LevelDesign.projected_polygon(piece,tick*TAU/36,offset))
					var apex := span.position.y-half.y-jump_height
					level.diorama.camera.position.y = level.diorama.camera_height_for(apex)
					for x in [span.position.x-22.0,span.end.x+22.0]:
						var point := Vector2(x,apex-22.0)
						var screen := level.diorama.camera.unproject_position(LevelDesign.canvas_to_wall(point))
						top_visible = top_visible and room.has_point(screen) and texture.has_point(point+level.diorama.projection_canvas.position)
		scene.free()
	level.diorama.camera.position.y = DiskDiorama.CAMERA_REST_Y
	check(starts_clear,"all stage start positions are clear of projected pieces")
	check(top_visible,"double jumps above tall silhouettes fit the wall texture and camera")

func _test_retry_and_transition() -> void:
	level.session.collect(0)
	level.player.position = Vector2(-100,700)
	await steps(2)
	check(level.session.wave_index==0 and level.session.total_stars==0 and not level.session.collected.has(true),"fall restores all stars on the current stage")
	check(level.player.position.distance_to(level.active_stage.start)<3.0 and absf(level.field.angle)<0.04,"retry restores the player and the disc phase")
	for i in level.session.targets.size():
		level.session.collect(i)
	var installation := level.diorama.installation
	check(level.session.awaiting_wave and not level.player.enabled and not level.field.running,"transition locks movement, rotation and pickups")
	tap("pause")
	await steps(70)
	check(level.diorama.installation==installation and level.session.wave_index==0,"pausing freezes the rebuild animation")
	tap("jump")
	await steps(65)
	check(level.session.wave_index==1 and level.session.total_stars==0 and level.diorama.installation!=installation,"finishing the rebuild installs the next stage and its starting state")
	level.session.collect(0)
	level.player.position = Vector2(-100,700)
	await steps(2)
	check(level.session.wave_index==1 and level.session.waves_completed==1 and level.session.total_stars==0,"retry preserves already completed stages")
	await steps(50)
	var moving := level.session.targets[1]
	check(moving!=level.active_stage.stars[1] and moving.is_equal_approx(level.active_stage.star_position(1,level.field.motion_time)),"bridge star advances along its authored path")
	tap("pause")
	await steps(30)
	check(level.session.targets[1]==moving,"pausing freezes the moving star")
	tap("jump")
	for i in level.session.targets.size():
		level.session.collect(i)
	await steps(65)
	check(level.session.wave_index==2 and level.session.has_countdown() and level.hud.meter_view.visible,"the tower starts its own countdown after assembly")
	var time_before := level.session.remaining
	level.session.collect(0)
	check(level.session.remaining==time_before,"course pickups award no time")
	await steps(54)
	var previous_offset := level.field.offset_x
	await steps(1)
	var offset := level.field.offset_x
	var visual_offset := level.diorama.rotor.position.x - LevelDesign.RIG_CENTER.x
	var first := level.diorama.piece_nodes[0] as PrimitivePiece
	var visual_tracks_motion := is_equal_approx(visual_offset, clampf(visual_offset, minf(previous_offset, offset), maxf(previous_offset, offset)))
	var projection_matches := level.field.polygons[0]==LevelDesign.projected_polygon(first.definition(level.diorama.installation),level.field.angle,offset)
	var base_matches := level.field.base_polygon==LevelDesign.projected_disk_polygon(level.field.angle,offset)
	check(absf(offset)>0.02 and projection_matches and base_matches,"tower colliders use the current physics pose")
	check(visual_tracks_motion,"the visible tower follows the latest two disk positions")
	level.session.remaining = 0.001
	await steps(2)
	check(level.session.wave_index==2 and level.session.remaining>69.0 and level.session.total_stars==0 and absf(level.field.offset_x)<0.01,"timeout retries the tower and resets its clock, stars and disk")

func _walk_course() -> void:
	# Drive normal player inputs and let the live controller award every pickup.
	for frame in 4000:
		await physics_frame
		if level.session.state==RunSession.State.FINISHED:
			check(level.session.end_reason==RunSession.EndReason.COURSE_COMPLETE and level.session.waves_completed==3,"all three courses are reachable through normal physics")
			var menu := level.hud.menu
			menu.pulse_heading(1.0)
			check(menu.heading_key == &"COURSE_COMPLETE" and menu.heading_view.tint == GameArt.PALETTE.accent and menu.heading_view.scale.x > 1.0, "course completion uses the same orange celebration heading and pulse")
			return
		if level.session.awaiting_wave:
			continue
		var index := level.session.collected.find(false)
		var goal := level.session.targets[index]
		var offset := goal-level.player.position
		level.hud.touch_actions.erase(21)
		if absf(offset.x)>8.0:
			level.hud.touch_actions[21] = "right" if offset.x>0.0 else "left"
		if level.player.is_on_floor() and (absf(offset.x)<105.0 or level.player.is_on_wall()) and frame%52<40:
			level.player.request_jump()
		elif level.player.air_jump_available and not level.player.is_on_floor() and level.player.velocity.y>=-70.0 and offset.y<-16.0 and absf(offset.x)<110.0:
			level.player.request_jump()
	check(false,"normal movement collects every star and completes the course")
