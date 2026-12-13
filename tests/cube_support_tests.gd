extends SceneTree

var field := ShadowField.new()
var player := SquarePlayer.new()
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	print("PASS: " if ok else "FAIL: ", message)
	failures += int(not ok)

func _run() -> void:
	player.shadow_field = field
	root.add_child(field)
	root.add_child(player)
	await _pinch()
	await _edges()
	await _arcs()
	player.free()
	field.free()
	print("RESULT: ", failures, " failures")
	quit(1 if failures else 0)

func _pinch() -> void:
	var scene := LevelDesign.create_installation()
	root.add_child(scene)
	field.use_installation(LevelDesign.describe_installation(scene))
	# Approach the gap between RedSupport and BlueTower from both disk directions.
	for angle in [0.6, 2.76]:
		var crush := CrushDetector.new()
		field.reset(angle, 0.85 if angle < 1.0 else -0.85)
		field.running = false
		player.reset_to(Vector2(209, 584))
		player.input_axis = 1.0
		await physics_frame
		field.running = true
		var squeezed := false
		var worst := 0.0
		var previous := player.position
		var step := 0.0
		for i in 45:
			await physics_frame
			var offset := player.avatar.surface_offset
			var visible := player.position + offset
			worst = maxf(worst, offset.length())
			step = maxf(step, visible.distance_to(previous))
			previous = visible
			if crush.update(player, 1.0 / Engine.physics_ticks_per_second):
				squeezed = true
				break
		check(squeezed and worst < 0.2 and step < 3.0, "pinch %.2f stays on base until crush, offset %.3f, step %.3f" % [angle, worst, step])
	scene.free()

func _place(parts: Array[Dictionary]) -> void:
	field.use_installation(parts)
	field.reset(0, 0)
	field.running = false

func _edges() -> void:
	var block := {"primitive": "box", "center": Vector3(0, 1.3, 0), "size": Vector3(2, 0.35, 0.6), "hazard": false}
	_place([block])
	var box := field.rectangles[0]
	for side in [-1, 1]:
		var edge := box.end.x if side > 0 else box.position.x
		var start := Vector2(edge - side * 4.0, box.position.y - 17.0)
		player.reset_to(start)
		for tick in 45:
			await physics_frame
		check(player.is_on_floor() and absf(player.position.x - start.x) < 0.2, "stable inside edge %d" % side)
		await _descend(Vector2(edge + side * 3.0, start.y), side, 0.0, "overhang %d" % side)
		check(absf(player.position.x - edge) < SquarePlayer.BODY_SIZE.x * 0.7, "no sideways kick off ledge %d" % side)
		await _flat_release(edge, start.y, side)
	var second := block.duplicate()
	block.center.x = -1.05
	second.center.x = 1.05
	_place([block, second])
	var x := (field.rectangles[0].end.x + field.rectangles[1].position.x) * 0.5
	player.reset_to(Vector2(x, box.position.y - 17.0))
	for tick in 60:
		await physics_frame
	check(player.is_on_floor() and absf(player.position.x - x) < 0.25 and absf(player.avatar.ground_angle) < 0.01, "two ledges bridge a small gap")

func _flat_release(edge: float, y: float, side: int) -> void:
	# A different starting phase changes the last contact before the box clears.
	var max_speed := 0.0
	var max_drift := 0.0
	var lift := 0.0
	var releases := 0
	for phase: float in [0.0, 1.25, 2.5]:
		for release_at: float in [INF, -10.0, 0.0, 9.0, -INF]:
			var passive := release_at == -INF
			var start := 3.0 + phase if passive else -68.0 - phase
			player.reset_to(Vector2(edge + side * start, y))
			player.input_axis = 0.0 if passive else float(side)
			var grounded := false
			var airborne := 0
			var previous_bottom := -INF
			for tick in 65:
				await physics_frame
				var x := (player.position.x - edge) * side
				if x >= release_at:
					player.input_axis = 0.0
				if tick < 2:
					continue
				max_speed = maxf(max_speed, player.velocity.x * side)
				var pose := player.avatar
				max_drift = maxf(max_drift, absf(pose.surface_offset.x))
				var half_height := SquareAvatar.FACE_HALF * (absf(sin(pose.spin)) + absf(cos(pose.spin)))
				var bottom := player.position.y + pose.surface_offset.y + half_height
				if grounded and not player.is_on_floor() and x > 0.0:
					releases += 1
					airborne = 1
				if airborne:
					lift = maxf(lift, previous_bottom - bottom)
					airborne += 1
					if airborne > 10:
						break
				grounded = player.is_on_floor()
				previous_bottom = bottom
	check(releases == 15, "held, braking and passive ledge exits all clear side %d" % side)
	check(max_speed <= SquarePlayer.SPEED + 0.01, "no extra running speed on flat edge %d, peak %.2f" % [side, max_speed])
	check(max_drift < 0.01 and lift < 0.01, "no sprite kick on side %d, drift %.3f, bottom lift %.3f" % [side, max_drift, lift])

func _arcs() -> void:
	for radius in [0.37, 0.65]:
		_place([{"primitive": "half_cylinder", "center": Vector3(0, 1.6, 0), "radius": radius, "depth": 0.74, "hazard": false}])
		var box := field.rectangles[0]
		for side in [-1, 1]:
			var top := Vector2(box.get_center().x, box.position.y - 17.0)
			await _descend(top, side, side, "run %.2f side %d" % [radius, side])
			top.x += side * radius * 36.0
			await _descend(top, side, 0.0, "slide %.2f side %d" % [radius, side])
			await _cross_crown(box, side)
	# Here the last two facets register as a floor and a wall on the same tick.
	_place([{"primitive": "cylinder", "center": Vector3(0, 1.8, 0), "radius": 0.65, "depth": 0.74, "hazard": false}])
	var cylinder := field.rectangles[0]
	var x := cylinder.get_center().x + cylinder.size.x * 0.18
	await _descend(_above_arc(x), 1, 1.0, "steep cylinder exit")

func _above_arc(x: float) -> Vector2:
	var half := SquarePlayer.BODY_SIZE.x * 0.5
	var y := ShadowField.support_height(field.polygons[0], x - half, x + half)
	return Vector2(x, y - half - 2.0)

func _cross_crown(box: Rect2, side: int) -> void:
	var start := _above_arc(box.get_center().x - side * box.size.x * 0.475)
	player.reset_to(start)
	player.input_axis = side
	var contacts := 0
	var grounded := false
	for tick in 75:
		await physics_frame
		if player.is_on_floor() and not grounded:
			contacts += 1
		grounded = player.is_on_floor()
		if player.position.y > start.y + 80.0:
			break
	check(contacts == 1 and not grounded and (player.position.x - box.get_center().x) * side > 0.0, "crosses crown in one contact, direction %d" % side)
	player.reset_to(start)
	player.input_axis = side
	for tick in 8:
		await physics_frame
	var on_arc := player.is_on_floor()
	player.request_jump()
	await physics_frame
	check(on_arc and not player.is_on_floor() and player.velocity.y < -500.0, "jump breaks contact immediately on arc, direction %d" % side)

func _descend(start: Vector2, side: int, axis: float, label: String) -> void:
	player.reset_to(start)
	player.input_axis = axis
	var contacts := 0
	var grounded := false
	var last_y := start.y
	var last_step := 0.0
	var last_angle := 0.0
	var lift := 0.0
	var turn := 0.0
	for tick in 90:
		await physics_frame
		var y := player.position.y + player.avatar.surface_offset.y
		var angle := player.avatar.ground_angle
		if player.is_on_floor() and not grounded:
			contacts += 1
		if grounded:
			turn = maxf(turn, absf(angle - last_angle))
			if not player.is_on_floor():
				# A stall followed by lateral flight can look like a jump
				# even if the body never moves upward.
				var step := y - last_y
				check(step >= last_step * 0.5, "%s descent %.2f -> %.2f px" % [label, last_step, step])
				player.avatar.display_contact(0.5)
				check(absf(player.avatar.position.y + step * 0.5) < 0.01, label + " keeps interpolation on release")
				player.avatar.display_contact(1.0)
		if contacts > 0:
			lift = maxf(lift, last_y - y)
		grounded = player.is_on_floor()
		last_step = y - last_y
		last_y = y
		last_angle = angle
		if y > start.y + 100.0:
			break
	check(contacts == 1 and not grounded and (player.position.x - start.x) * side > 5.0, label + " releases once downhill")
	check(player.avatar.trail.is_empty(), label + " falls without jump effects")
	check(lift < 0.1 and turn < deg_to_rad(15.0), "%s lift %.3f, angle step %.2f" % [label, lift, rad_to_deg(turn)])
