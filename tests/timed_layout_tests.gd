extends SceneTree

const LEVEL := preload("res://scenes/main.tscn")
const TIMED := preload("res://assets/modes/timed.tres")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)

func _run() -> void:
	var level := LEVEL.instantiate() as ChickenLevel
	var mode := TIMED.duplicate() as RunMode
	level.mode = mode
	root.add_child(level)
	await _steps(2)
	check(level.timeline == null and level.session.targets.size() == 3 and level.bombs.active.size() == 1, "the default mode starts the legacy timed wave and bomb pattern")
	level.player.enabled = false
	for i in level.session.targets.size():
		level.session.collect(i)
	await _steps(38)
	check(level.session.wave_index == 1 and level.session.waves_completed == 1 and level.session.targets.size() == 2, "the default mode keeps its full-wave trigger and second star count")

	mode.use_timed_layout = true
	level.restart()
	level.player.enabled = false
	if level.timeline == null:
		check(false, "the enabled authored scene loads")
		_finish(level)
		return
	var timeline := level.timeline
	check(level.session.targets.is_empty() and timeline.stars.size() == 2 and is_equal_approx(level.session.remaining, RunSession.DURATION), "the authored run starts from its two time-zero markers with the usual timer")
	if timeline.stars.size() != 2:
		_finish(level)
		return
	var first := timeline.stars[0]
	var first_position := first.position
	await _steps(35)
	check(first.position.x > first_position.x + 5.0 and first.position.y == first_position.y, "the initial star follows its horizontal editor path")
	var paused_position := first.position
	var paused_elapsed := level.session.elapsed
	level.session.pause()
	await _steps(21)
	check(first.position == paused_position and level.session.elapsed == paused_elapsed, "pause freezes the authored schedule and paths")
	level.session.resume()
	await _steps(120)
	check(timeline.stars.size() == 3 and timeline.stars.has(first) and level.session.total_stars == 0, "a third star appears while both earlier stars remain")
	if timeline.stars.size() != 3:
		_finish(level)
		return
	var rising := timeline.stars[2]
	var rising_position := rising.position
	await _steps(26)
	check(rising.position.y < rising_position.y - 5.0 and rising.position.x == rising_position.x, "the scheduled star follows an independent vertical path")
	var before_pickup := level.session.remaining
	level.player.position = rising.position
	await _steps(2)
	check(level.session.total_stars == 1 and level.session.remaining > before_pickup + 1.4 and not timeline.stars.has(rising) and timeline.stars.has(first), "collecting a moving star uses its current position and the original time bonus")
	check(level.session.wave_index == 0 and not level.session.awaiting_wave, "independent spawns leave the wave trigger untouched")
	level.player.position = LevelDesign.PLAYER_START

	await _steps(94)
	var previous_offset := level.field.offset
	await _steps(1)
	var offset := level.field.offset
	var diagonal_marker := level.timed_layout.get_node("StarDiagonal") as TimedSpawn
	var diagonal: TimedLayoutPlayback.Star = timeline.stars.back()
	check(diagonal.position.x > diagonal_marker.position.x + 5.0 and diagonal.position.y < diagonal_marker.position.y - 5.0, "the next star follows a diagonal curve from its marker")
	check(offset.x > 0.0 and offset.y > 0.0 and offset.z > 0.0 and level.field.angular_velocity > deg_to_rad(27.0), "platform keys animate all axes and increase actual angular speed")
	# The renderer interpolates between physics samples. In headless mode
	# set_pose is the last writer and the current sample is displayed directly.
	var shown := level.diorama.rotor.position - LevelDesign.RIG_CENTER
	var expected := offset
	if DisplayServer.get_name() != "headless":
		expected = Geometry3D.get_closest_point_to_segment(shown, previous_offset, offset)
	check(shown.is_equal_approx(expected), "visible installation stays on the latest authored motion segment")
	check(is_equal_approx(level.diorama.disk_reflection.plane_height, level.diorama.rotor.position.y), "disk reflection follows the exact displayed height")
	check(level.field.polygons[0] == LevelDesign.projected_polygon_at(level.field.pieces[0], level.field.angle, offset), "the shadow collision uses the same authored pose")
	check(LevelDesign.polygon_bounds(level.field.base_polygon).size.x > LevelDesign.polygon_bounds(LevelDesign.projected_disk_at(level.field.angle, Vector3.ZERO)).size.x, "moving toward the lamp enlarges the physical shadow")
	check(level.bombs.active.size() == 1 and level.bombs.active[0].trajectory != null, "the late bomb spawns on an authored path")
	if level.bombs.active.size() != 1:
		_finish(level)
		return
	var bomb := level.bombs.active[0]
	var bomb_point := bomb.wall_point
	await _steps(37)
	check(bomb.wall_point.distance_to(bomb_point) > 5.0 and bomb.wall_point.distance_to(bomb.trajectory.point_at(bomb.age)) < 0.01, "the bomb and its hit center follow the same curve")
	await _steps(145)
	check(level.field.angular_velocity < deg_to_rad(-20.0) and level.field.offset.x < 0.0 and level.field.offset.z < 0.0, "later keys reverse the disk and move it away from the lamp")
	check(LevelDesign.polygon_bounds(level.field.base_polygon).size.x < LevelDesign.polygon_bounds(LevelDesign.projected_disk_at(level.field.angle, Vector3.ZERO)).size.x, "moving away from the lamp shrinks the physical shadow")
	level.player.position = bomb.wall_point
	await _steps(2)
	check(level.session.state == RunSession.State.FINISHED and level.session.end_reason == RunSession.EndReason.BOMB, "touching a moving authored bomb ends the run")
	level.restart()
	check(level.timeline != timeline and level.timeline.stars.size() == 2 and level.field.offset == Vector3.ZERO, "restart resets the time, active markers and installation pose")
	level.player.enabled = false
	var restarted := level.timeline
	var opening_star := restarted.stars[0]
	level.player.position = opening_star.position
	await _steps(2)
	level.player.position = LevelDesign.PLAYER_START
	await _steps(725)
	check(level.session.state == RunSession.State.RUNNING and restarted.stars.size() == 8 and not restarted.stars.has(opening_star), "a repeated schedule reuses empty slots and keeps live stars without duplicates")
	check(level.field.offset.length() < 0.02 and is_equal_approx(level.field.angular_velocity, deg_to_rad(14.0)), "the platform returns smoothly to the first key before its next cycle")
	mode.use_timed_layout = false
	level.restart()
	check(level.timeline == null and level.session.targets.size() == 3, "turning off the authored layout restores the normal waves")
	_finish(level)

func _steps(count: int) -> void:
	for i in count:
		await physics_frame

func _finish(level: ChickenLevel) -> void:
	paused = false
	level.queue_free()
	print("RESULT: ", failures, " failures")
	quit(0 if failures == 0 else 1)
