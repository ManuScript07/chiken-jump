extends SceneTree

const LEVEL := preload("res://scenes/main.tscn")
const BOMB_FIELD := preload("res://scenes/bomb_field.tscn")
const TIMED := preload("res://assets/modes/timed.tres")
const COURSE := preload("res://assets/modes/course.tres")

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
	await _test_spawns()
	await _test_memory()
	await _test_contact(TIMED)
	await _test_contact(COURSE)
	print("RESULT: ", failures, " failures")
	quit(0 if failures == 0 else 1)

func _test_spawns() -> void:
	var field := BOMB_FIELD.instantiate() as BombField
	root.add_child(field)
	var pattern := BombPattern.new()
	pattern.opening_lanes = PackedFloat32Array([40, 175, 300])
	pattern.surprise_lanes = PackedFloat32Array([466])
	pattern.surprise_delay = Vector2.ONE
	var player := Rect2(Vector2(25, 527), Vector2(30, 30))
	var goals := PackedVector2Array([Vector2(175, 542)])
	var platforms: Array[PackedVector2Array] = []
	field.begin_wave(pattern)
	field.advance(0.10, player, goals, platforms)
	check(field.active.size() == 1 and field.active[0].anchor_point == Vector2(300, 542), "the opening bomb rejects the player's space and nearby stars")
	if field.active.size() != 1:
		field.queue_free()
		return
	var bomb := field.active[0]
	check(bomb.model.find_children("*", "MeshInstance3D", true, false).size() >= 3, "a placed bomb instantiates its authored model and wick")
	check(bomb.model_size.is_equal_approx(Vector3.ONE * bomb.model_size.x), "the bomb has the same scale along all three axes")
	var first_position := bomb.wall_point
	var first_yaw := bomb.model.rotation.y
	var overlapping := Rect2(bomb.wall_point - Vector2(15, 15), Vector2(30, 30))
	check(field.advance(0.40, overlapping, goals, platforms) == null and not bomb.armed, "a bomb waits for the player to leave its spawn before it arms")
	check(not bomb.wall_point.is_equal_approx(first_position) and not is_equal_approx(bomb.model.rotation.y, first_yaw), "the bomb drifts and turns while it is visible")
	field.advance(0.49, player, goals, platforms)
	check(bomb.armed and field.active.size() == 1, "the bomb arms before the surprise spawn is due")
	check(field.advance(0.02, overlapping, goals, platforms) == bomb and field.active.size() == 2, "the delayed bomb appears and an armed body makes contact")
	field.begin_wave(null)
	check(field.active.is_empty() and bomb.visible and not bomb.armed, "a new wave leaves the retiring model visible without a collision")
	var initial_scale := bomb.model.scale.x
	await _steps(6)
	check(bomb.model.scale.x > 0.0 and bomb.model.scale.x < initial_scale, "a live retry shrinks the old bomb smoothly")
	check(bomb.model_meshes[0].get_surface_override_material(0) == null, "live retirement keeps the original material pass")
	await _steps(10)
	check(not is_instance_valid(bomb), "a retired bomb is freed after its animation")
	field.queue_free()

## A tween that knows its own callback would stay in memory for good.
func _test_memory() -> void:
	var field := BombField.new()
	root.add_child(field)
	field.wall_camera = Camera3D.new()
	field.add_child(field.wall_camera)
	var counts: Array[int] = []
	for i in 4:
		for n in 5:
			field.spawn_drop(Vector2(100 + n * 60, 224), 200.0, 0.5, 400.0)
		field.fade_out_wave()
		await field.fades_finished
		for n in 3:
			await process_frame
		counts.append(int(Performance.get_monitor(Performance.OBJECT_COUNT)))
	check(counts[3] <= counts[1], "retired bombs leave nothing in memory %s" % [counts])
	field.queue_free()
	await process_frame

func _test_contact(mode: RunMode) -> void:
	var label := "timed" if mode.is_timed() else "course"
	var level := LEVEL.instantiate() as ChickenLevel
	level.mode = mode.duplicate() as RunMode
	if not mode.is_timed():
		level.mode.stages = [mode.stages[0], mode.stages[1]]
	root.add_child(level)
	if not mode.is_timed():
		for i in level.session.targets.size():
			level.session.collect(i)
		await _steps(75)
	var pulses: Array[Vector2] = []
	level.feedback.pulse_requested.connect(func(duration: int, strength: float) -> void: pulses.append(Vector2(duration, strength)))
	await _steps(2)
	check(level.bombs.active.size() == 1, "%s begins with a 3D bomb alongside the stars" % label)
	if level.bombs.active.size() != 1:
		level.queue_free()
		await process_frame
		return
	var bomb := level.bombs.active[0]
	await _steps(30)
	var motion_before_pause := bomb.wall_point
	var camera := level.diorama.camera
	var drawn_center := camera.unproject_position(bomb.global_position)
	var collision_center := camera.unproject_position(LevelDesign.canvas_to_wall(motion_before_pause))
	check(drawn_center.distance_to(collision_center) < 1.0, "the sphere and its moving collision center stay aligned on screen")
	level.session.pause()
	await _steps(6)
	check(bomb.wall_point.is_equal_approx(motion_before_pause), "pause holds the bomb in its current position")
	level.session.resume()
	level.player.enabled = false
	level.player.position = bomb.wall_point
	await _steps(2)
	if not mode.is_timed():
		check(level.session.state == RunSession.State.FINISHED and level.hud.bomb_burst.visible, "course shows explosion before results")
		check(level.bombs.active.is_empty() and not bomb.armed, "trial contact immediately removes the bomb from play")
		level.hud.go_back()
		check(paused and level.hud.bomb_burst.visible, "system Back cannot interrupt a burst and skip its result")
		var room := level.diorama.scene_viewport
		var sample := Rect2i(Vector2i(drawn_center) - Vector2i(12, 12), Vector2i(24, 24))
		var rendered := DisplayServer.get_name() != "headless"
		var before := room.get_texture().get_image().get_region(sample) if rendered else null
		check(level.diorama.scene_viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "the bursting trial keeps drawing the disappearing bomb")
		var opened: Array[bool] = []
		level.hud.menu.visibility_changed.connect(func() -> void: opened.append(level.hud.menu.visible))
		await _steps(6)
		check(is_instance_valid(bomb) and bomb.model.scale.x < bomb.model_size.x and bomb.model_meshes[0].get_surface_override_material(0) == null, "trial retires its bomb without switching materials")
		await _steps(10)
		check(not is_instance_valid(bomb) and level.hud.bomb_burst.visible and paused, "the exploded model is gone before the burst ends")
		if rendered:
			var after := room.get_texture().get_image().get_region(sample)
			check(before.get_data() != after.get_data(), "the frozen viewport no longer shows the original bomb pixels")
		check(level.diorama.scene_viewport.render_target_update_mode != SubViewport.UPDATE_ALWAYS, "the frozen room stops drawing after the bomb disappears")
		await _steps(32)
		check(level.bombs.active.is_empty() and opened == [true], "burst shows one result without auto-respawn")
		check(paused and level.session.wave_index == 1 and level.hud.menu.failed_stage == 2, "failure preserves reached stage")
		for retry in 5:
			level.hud._activate("jump")
			await _steps(2)
			check(not paused and level.player.enabled and level.player.visible and level.session.wave_index == 0, "restart returns to first stage")
			for i in level.session.targets.size():
				level.session.collect(i)
			await _steps(88)
			if level.bombs.active.size() != 1:
				check(false, "second stage contains exactly one active bomb")
				break
			var next_bomb := level.bombs.active[0]
			check(next_bomb.armed, "the second stage bomb is armed before contact")
			level.player.enabled = false
			level.player.position = next_bomb.wall_point
			await _steps(48)
			var models := level.bombs.get_children().filter(func(node: Node) -> bool: return node is WallBomb)
			check(not is_instance_valid(next_bomb) and models.is_empty(), "explosion leaves no stale bomb")
			check(paused and level.hud.menu.visible and opened.count(true) == retry + 2, "each explosion triggers exactly one result")
		paused = false
		level.queue_free()
		await process_frame
		return
	check(level.session.state == RunSession.State.FINISHED and level.session.end_reason == RunSession.EndReason.BOMB, "%s contact ends the run" % label)
	check(paused and level.bombs.active.is_empty() and not level.player.visible, "%s contact freezes the run and clears its bombs" % label)
	check(level.hud.bomb_burst.visible and not level.hud.menu.visible, "the burst plays before the result menu")
	check(pulses == [Vector2(75, 1.0)] and level.feedback.explosion.stream is AudioStreamWAV, "one explosion requests its sound and tactile cue")
	check(bomb.visible and level.diorama.scene_viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "the 3D room keeps drawing the bomb's fade after the run freezes")
	var mesh := bomb.model_meshes[0] as MeshInstance3D
	var material := mesh.get_surface_override_material(0) as StandardMaterial3D
	await _steps(6)
	check(is_instance_valid(bomb) and material.albedo_color.a > 0.0 and material.albedo_color.a < 1.0, "the bomb becomes translucent during its fade")
	for detail: MeshInstance3D in [bomb.shell, bomb.ember]:
		var finish := detail.get_active_material(0) as ShaderMaterial
		var opacity: float = finish.get_shader_parameter("opacity")
		check(opacity > 0.0 and opacity < 1.0, detail.name + " fades with the rest of the model")
	await _steps(28)
	check(not is_instance_valid(bomb) and level.diorama.scene_viewport.render_target_update_mode != SubViewport.UPDATE_ALWAYS, "the faded bomb is freed and the room stops drawing continuously")
	check(level.hud.menu.visible and level.hud.menu.heading_key == &"BOMB_HIT", "the burst leads to the localized explosion result")
	level.hud._activate("jump")
	await _steps(2)
	check(not paused and level.session.state == RunSession.State.RUNNING and level.bombs.active.size() == 1, "restart begins a fresh run and bomb layout")
	paused = false
	level.queue_free()
	await process_frame

func _steps(count: int) -> void:
	for i in count:
		await physics_frame
