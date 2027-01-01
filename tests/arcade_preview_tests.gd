extends SceneTree

var failures := 0
var level: ChickenLevel
var capture := false

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)

func frames(count: int) -> void:
	for i in count:
		await physics_frame
		_send_water_away()

## Half a turn of the beam is the same pose.
func _same_beam(pose: Transform3D, expected: Transform3D) -> bool:
	var basis := expected.basis
	return pose.is_equal_approx(expected) or pose.is_equal_approx(Transform3D(Basis(-basis.x, basis.y, -basis.z), expected.origin))

## The hero of this probe stands idle on the floor. The tide has its own tests.
func _send_water_away() -> void:
	if is_instance_valid(level) and level.arcade != null and level.arcade.tide_time > 0.0:
		level.arcade.tide = null

func wait_for_warning(limit: int) -> void:
	for i in limit:
		if not level.bombs.active.is_empty():
			return
		await physics_frame

func shot(label: String) -> void:
	if capture:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/arcade-%s-%d.png" % [label, root.size.y])

func check_bag(bag: ArcadeOrder.Bag, count: int, last: int) -> int:
	bag.begin(count)
	var first := -1
	for cycle in 3:
		var seen := {}
		for i in count:
			var choice := bag.take()
			if seen.has(choice) or (count > 1 and choice == last) or choice < 0 or choice >= count:
				return -1
			if first < 0:
				first = choice
			seen[choice] = true
			last = choice
	return first

func check_order(rules: ArcadeRules) -> void:
	var order := ArcadeOrder.new(37)
	var previous := [-1, -1, -1, -1]
	var sizes := [rules.openings.size(), rules.waves.size(), rules.formations.size(), rules.hard_formations.size()]
	var bags := [order.openings, order.waves, order.formations, order.hard]
	for attempt in 128:
		for i in bags.size():
			previous[i] = check_bag(bags[i], sizes[i], previous[i])
			if previous[i] < 0:
				check(false, "repeat on attempt %d in bag %d" % [attempt, i])
				return
	check(true, "128 restarts vary openers, exhaust every bag and avoid repeats at boundaries")

func check_lanes(rules: ArcadeRules) -> void:
	var clearance := ArcadeDirector.DODGE_DISTANCE + WallBomb.RADIUS + SquarePlayer.BODY_SIZE.x * 0.5
	var distributed := true
	var safe := true
	for aim in range(0, int(ArcadeVolley.WIDTH) + 1):
		for count in [2, 3]:
			for alternate in [false, true]:
				var paths := ArcadeVolley.lanes(aim, count, rules.lane_spacing, alternate)
				var low := paths[0].x
				var high := low
				for i in range(1, count):
					var path := paths[i]
					low = minf(low, path.x)
					high = maxf(high, path.x)
					var near := minf(path.x, path.y)
					var far := maxf(path.x, path.y)
					safe = safe and (far < aim - clearance or near > aim + clearance)
					safe = safe and near >= ArcadeVolley.EDGE and far <= ArcadeVolley.WIDTH - ArcadeVolley.EDGE
				if count == 3:
					distributed = distributed and low < ArcadeVolley.WIDTH / 3.0 and high > ArcadeVolley.WIDTH * 2.0 / 3.0
				elif aim < ArcadeVolley.WIDTH / 3.0 or aim > ArcadeVolley.WIDTH * 2.0 / 3.0:
					distributed = distributed and low < ArcadeVolley.CENTER and high > ArcadeVolley.CENTER
	check(safe, "flanks never cross the short dodge corridor for any player x")
	check(distributed, "volleys cover both sides when aiming near either edge")

func _run() -> void:
	capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	TranslationServer.set_locale("ru")
	var app := load("res://scenes/arcade_preview.tscn").instantiate() as GameEntry
	app.arcade_order = ArcadeOrder.new(20261213)
	var path := "user://arcade-playtest-%d" % OS.get_process_id()
	app.record = ArcadeRecord.new(path + ".record")
	app.progress = CourseProgress.new(path + ".progress")
	app.options = PlayerOptions.new(path + ".options")
	app.journal = PlayJournal.new(path + ".journal")
	root.add_child(app)
	await frames(105)
	app._show_menu()
	await frames(28)
	app._open_modes()
	await frames(28)
	app._choose_mode(0)
	level = app.level
	var session := level.session
	var rules := level.mode.arcade
	check_order(rules)
	check_lanes(rules)
	check(rules != null and level.arcade != null and rules.formations.size() == 8 and rules.hard_formations.size() == 5, "eight playable formations and five for hard")
	check((load("res://assets/modes/timed.tres") as RunMode).arcade == null, "the standalone classic level stays intact")
	var room := level.diorama
	var wall := room.room_wall.material_override as ShaderMaterial
	var floor_surface := room.room_floor.material_override as ShaderMaterial
	var setup := room.installation
	var active_music := app.music.voice().get_stream_playback() if app.music.playing else null
	await frames(45)
	await shot("start")
	var seen_waves: Array[ArcadeWave] = []
	var opening := session.targets.duplicate()
	for n in rules.waves.size():
		for i in session.targets.size():
			# Wait for a phased star rather than counting a transparent pickup.
			for tick in 240:
				if session.collect(i) or session.collected[i]:
					break
				await frames(1)
		await frames(96)
		var pattern := level.arcade.current_wave
		check(not seen_waves.has(pattern), "no repeated star template before exhausting the bag")
		seen_waves.append(pattern)
		check(session.wave_index == n + 1 and session.targets.size() == pattern.lanes.size(), "target arrangement %d" % n)
		if pattern.moving_star > 0:
			var moving := pattern.moving_star - 1
			var point := session.targets[moving]
			var way := 0.0
			for i in 40:
				await frames(1)
				way = maxf(way, session.targets[moving].distance_to(point))
			check(way > 1.0, "moving goal %d changes its pickup position" % n)
		await shot("wave%d" % n)
	var best := session.total_stars
	level.restart()
	check(session.targets != opening, "the next run opens with a different star route")
	var initial := room.piece_nodes[0].transform
	var bodies := level.field.platform_bodies.duplicate()
	var meshes := room.piece_nodes.duplicate()
	var max_speed := 0.0
	var min_speed := 0.0
	var max_step := 0.0
	var previous := level.field.angular_velocity
	var initial_jump := false
	var seen_shapes: Array[ArcadeFormation] = []
	var ramp := setup.get_node("MintRamp") as PrimitivePiece
	var prism := setup.get_node("GrapePrism") as PrimitivePiece
	var support := setup.get_node("RedSupport") as PrimitivePiece
	var beam := setup.get_node("WoodenStick") as PrimitivePiece
	var beam_rest := level.field.pieces[meshes.find(beam)]
	check(not ramp.visible and not prism.visible, "pop-up pieces start retracted")
	var section := 0
	var began := 0
	var switched := 0
	var settled := 0
	# Every formation once, then the first one of the next shuffle.
	for tick in 4200:
		await physics_frame
		if level.arcade.section != section:
			section = level.arcade.section
			began = tick
			if section == rules.formations.size() + 2:
				break
		var age := tick - began if section > 0 else -1
		var speed := level.field.angular_velocity
		max_speed = maxf(max_speed, speed)
		min_speed = minf(min_speed, speed)
		max_step = maxf(max_step, absf(speed - previous))
		previous = speed
		if tick == 350:
			level.player.request_jump()
		if tick == 369:
			initial_jump = not level.player.is_on_floor() and room.piece_nodes[0].transform.is_equal_approx(initial)
		if tick == 420:
			var pose := room.piece_nodes[0].transform
			var tint: Color = wall.get_shader_parameter("base_color")
			session.pause()
			await frames(36)
			check(room.piece_nodes[0].transform == pose and tint == wall.get_shader_parameter("base_color"), "pause freezes geometry and palette mid-transition")
			session.resume()
		if tick == 1190:
			check(initial_jump and level.arcade.section >= 2, "takeoff holds the morph and new shapes arrive before hard")
		# Extend only this geometry probe. Natural expiry is tested separately.
		if tick >= 1000 and tick % 500 == 0:
			session.remaining = RunSession.DURATION
		_send_water_away()
		if age == 340 and level.arcade.current_shape != null and level.arcade.current_shape.countermove != null:
			var extra := level.arcade.current_shape.countermove
			var expected_pose := extra.pose(beam_rest, support.dimensions.y)
			switched += 1
			check(_same_beam(beam.transform, expected_pose), "beam completes secondary move in section %d" % level.arcade.section)
			await shot("switch%d" % level.arcade.section)
		if age == 110:
			var index := level.arcade.section - 1
			var shape := level.arcade.current_shape
			if seen_shapes.size() < rules.formations.size():
				check(not seen_shapes.has(shape), "formation %d is unique within this cycle" % index)
			else:
				check(shape != seen_shapes.back(), "reshuffle avoids back-to-back duplicates")
			seen_shapes.append(shape)
			check(shape.wall_color.is_equal_approx(wall.get_shader_parameter("base_color")) and shape.floor_color.is_equal_approx(floor_surface.get_shader_parameter("base_color")), "palette follows formation %d without a pickup" % index)
			# A piece next to the idle hero waits longer.
			if level.field.arcade_rig.settled():
				settled += 1
				check(_same_beam(beam.transform, shape.pose(beam_rest, support.dimensions.y)), "new bridge geometry %d is visible" % index)
				check(ramp.visible == (shape.ramp_height > 0) and prism.visible == (shape.prism_height > 0), "retractable pieces follow formation %d" % index)
			# set_pose has applied this physics sample. A frame-pre-draw
			# interpolation between two samples is not the collision pose.
			await level.field.projection_changed
			var aligned := true
			for i in meshes.size():
				if not meshes[i].visible:
					aligned = aligned and level.field.polygons[i].is_empty() and bodies[i].collision_layer == 0
					continue
				var definition := (meshes[i] as PrimitivePiece).definition(setup)
				aligned = aligned and bodies[i].collision_layer == 1 and LevelDesign.projected_polygon(definition, level.field.angle) == level.field.polygons[i]
			check(aligned, "collision follows visible geometry %d" % index)
			await shot("shape%d" % index)
	check(seen_shapes.size() == rules.formations.size() + 1 and switched >= 4 and settled >= 5 and max_speed <= rules.speed_limit + 0.0001, "formation cycle repeats within the speed limit")
	check(max_speed >= 0.8 and min_speed < -0.75 and max_step <= rules.acceleration / 60.0 + 0.0001, "fast sprints with smooth braking and reversal")
	check(meshes == room.piece_nodes and bodies == level.field.platform_bodies, "same meshes and physics bodies through every transition")
	level.restart()
	await frames(5)
	check(initial.is_equal_approx(room.piece_nodes[0].transform) and level.arcade.section == 0, "restart restores the opening pose")
	check(session.total_stars == 0 and level.mode.card.wall_color.is_equal_approx(wall.get_shader_parameter("base_color")), "restart restores initial colors")
	var transitions: Array[int] = []
	session.hard_started.connect(func() -> void: transitions.append(1))
	session.remaining = 0.001
	session.targets[0] = level.player.position
	await frames(1)
	check(session.total_stars == 1 and not session.hard and session.remaining > 1.4, "pickup on the last tick beats the deadline")
	var before := level.player.position
	var angle := level.field.angle
	session.remaining = 0.001
	await frames(2)
	check(transitions.size() == 1 and session.total_stars == 1 and session.hard and session.timed and not session.has_countdown(), "one hard transition without resetting the score")
	check(rules.hard_formations.has(level.arcade.current_shape) and level.arcade.section == 1, "hard immediately starts its own formation")
	check(level.player.position.distance_to(before) < 3 and absf(level.field.angle - angle) < 0.03 and room.installation == setup, "continuous scene, player and support")
	if active_music != null:
		check(app.music.voice().get_stream_playback() == active_music and level.feedback.transition.playing, "the music continues under the hard cue")
	check(level.hud.meter_view.visible and level.hud.stage_hint.visible, "hard starts with a hint and a fading meter")
	await frames(40)
	check(not level.hud.meter_view.visible and level.hud.score_view.visible and not level.hud.menu.visible, "score stays and timer disappears")
	await shot("hard")
	var bank := app.progress.stars
	session.collect(1)
	check(session.total_stars == 2 and session.remaining == 0.0 and app.progress.stars == bank + 1, "hard pickups count once with no bonus time")
	await wait_for_warning(180)
	check(level.bombs.active.size() == 1, "one warning targets the idle player")
	if not level.bombs.active.is_empty():
		var drop := level.bombs.active[0]
		check(drop.drop_delay <= 0.65 and drop.drop_delay >= WallBomb.ARM_TIME, "short warning still covers arming")
		await frames(14)
		await shot("warning")
		var age := drop.age
		var point := drop.wall_point
		session.pause()
		await frames(40)
		check(drop.age == age and not drop.armed and level.hud.menu.visible, "pause freezes the warning")
		session.resume()
		session.collect(2)
		await frames(42)
		check(level.bombs.active.has(drop) and session.wave_index == 1 and not level.hud.meter_view.visible, "a new wave preserves the drop and never restores the timer")
		check(drop.armed and drop.wall_point.y > point.y and drop.wall_point.x == point.x, "warning becomes a vertical fall with fixed aim")
		await shot("drop")
		for i in 100:
			if session.state == RunSession.State.FINISHED:
				break
			await physics_frame
		check(is_instance_valid(drop) and drop.model_meshes[0].get_surface_override_material(0) == null, "hard explosion reuses opaque materials")
		await frames(48)
		check(session.state == RunSession.State.FINISHED and session.end_reason == RunSession.EndReason.BOMB and level.hud.menu.visible, "standing still ends in one explosion and one result")
		check(level.bombs.active.is_empty() and transitions.size() == 1, "the threat retires and hard starts once")
		await shot("result")
	level.restart()
	await frames(6)
	check(not session.hard and session.has_countdown() and session.remaining > 19 and level.hud.meter_view.visible, "restart leaves hard")
	session.remaining = 0.001
	level.player.position = Vector2(-60, 750)
	await frames(2)
	check(session.end_reason == RunSession.EndReason.FALL and transitions.size() == 1, "a lethal fall beats hard on the same tick")
	level.restart()
	# Allow the director to wait for an open lane beside the starting platform.
	await frames(1206)
	check(session.hard and transitions.size() == 2 and session.state == RunSession.State.RUNNING, "natural timeout starts hard at 20 seconds")
	await frames(474)
	check(session.end_reason == RunSession.EndReason.BOMB and session.state == RunSession.State.FINISHED and transitions.size() == 2, "idle play ends after a safe lane opens")
	level.restart()
	await frames(4)
	var impacts: Array[Vector2] = []
	level.bombs.drop_landed.connect(func(point: Vector2) -> void: impacts.append(point))
	session.remaining = 0.001
	await frames(2)
	await wait_for_warning(180)
	if level.bombs.active.size() == 1:
		var incoming := level.bombs.active[0]
		var target := incoming.anchor_point
		await frames(18)
		level.hud.touch_actions[7] = "right"
		await frames(16)
		level.hud.touch_actions.erase(7)
		check(incoming.anchor_point == target and level.player.position.x > target.x + 34, "a short press escapes the locked lane")
		for i in 100:
			if not impacts.is_empty():
				break
			await physics_frame
		check(session.state == RunSession.State.RUNNING and level.bombs.active.is_empty() and impacts.size() == 1, "dodged drop bursts once without ending the run")
		check(impacts == [Vector2(target.x, LevelDesign.WALL_ORIGIN.y - WallBomb.RADIUS)] and not level.hud.bomb_burst.visible, "miss explodes at the visible boundary without blocking controls")
		await frames(4)
		await shot("impact")
		await wait_for_warning(180)
		check(level.bombs.active.size() == 2 and level.bombs.active[0].drop_speed > rules.drop_speed.x, "the second volley accelerates and adds a second bomb")
		if level.bombs.active.size() == 2:
			var flank := level.bombs.active[1]
			var landing := flank.impact_point
			check(flank.anchor_point.x > ArcadeVolley.CENTER and landing.x < ArcadeVolley.CENTER, "a left-edge dodge draws a diagonal drop from the right")
			check(level.bombs.active[0].anchor_point.distance_to(level.bombs.active[1].anchor_point) >= rules.lane_spacing - 0.1, "paired aim leaves a gap for the dodge")
			await frames(12)
			await shot("pair")
			await frames(36)
			check(flank.wall_point.x < flank.anchor_point.x and flank.wall_point.x > landing.x, "the warned diagonal is the physical path")
			await shot("diagonal")
		# Move to the original lane, outside both locked targets.
		level.hud.touch_actions[7] = "left"
		await frames(16)
		level.hud.touch_actions.erase(7)
		await frames(25)
		check(level.arcade.section >= 2 and session.elapsed / level.arcade.section < rules.beat_time * ArcadeDirector.BEATS, "hard changes formations faster than normal play")
		check(impacts.size() == 3 and session.state == RunSession.State.RUNNING, "both missed bombs burst without ending the run")
		await wait_for_warning(120)
		check(level.bombs.active.size() == 3, "the third volley is a staggered gate")
		if level.bombs.active.size() == 3:
			var gate := level.bombs.active
			check(gate[0].drop_delay > gate[1].drop_delay and gate[1].drop_delay == gate[2].drop_delay, "flanks launch before the aimed drop")
			await frames(39)
			await shot("gate")
			level.hud.touch_actions[7] = "right"
			await frames(16)
			level.hud.touch_actions.erase(7)
			await frames(42)
			check(impacts.size() == 6 and session.state == RunSession.State.RUNNING, "one short dodge escapes the gate after both flank launches")
			check(room.projection_canvas.impacts.size() <= 3, "impact nodes are bounded by volley size")
			level.restart()
			check(level.bombs.active.is_empty() and not level.hud.bomb_burst.visible, "restart clears a live volley")
			for burst in room.projection_canvas.impacts:
				check(not burst.visible, "restart clears the missed-drop effect")
			check(level.field.speed_limit == rules.speed_limit and level.field.arcade_rig.duration == rules.morph_time, "restart restores ordinary motion settings")
	else:
		check(false, "first warning is reachable in the dodge test")
	check(best > 9 and app.record.best == best and ArcadeRecord.new(path + ".record").best == best, "previous best survives hard and restart")
	paused = false
	app.music.stop()
	app.queue_free()
	await frames(12)
	for suffix: String in [".record", ".progress", ".options", ".journal"]:
		for copy: String in ["", SaveFile.BACKUP]:
			if FileAccess.file_exists(path + suffix + copy):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix + copy))
	print("RESULT: ", failures, " failures")
	quit(0 if failures == 0 else 1)
