extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	print("PASS: " if ok else "FAIL: ", message)
	failures += int(not ok)

func _run() -> void:
	var field := ShadowField.new()
	root.add_child(field)
	field.running = false
	var player := SquarePlayer.new()
	player.shadow_field = field
	root.add_child(player)
	for primitive in ["cylinder", "half_cylinder"]:
		var piece := {"primitive": primitive, "radius": 0.65, "depth": 0.42, "hazard": false, "center": Vector3(0, 1, 0)}
		field.use_installation([piece])
		field.reset(0, 0)
		var hull := field.polygons[0]
		var center := field.rectangles[0].get_center()
		var top := field.rectangles[0].position.y
		for side in [-1, 0, 1]:
			player.reset_to(Vector2(center.x + side * 12.0, top - 17.0))
			for tick in 9:
				await physics_frame
			var normal := Vector2.UP.rotated(player.avatar.ground_angle)
			var visible := player.position + player.avatar.surface_offset
			var gap := INF
			for point in hull:
				gap = minf(gap, normal.dot(visible - point) - SquarePlayer.BODY_SIZE.y * 0.5)
			var tilted: bool = normal.x * side > 0.08 if side else absf(normal.x) < 0.03
			check(player.is_on_floor() and tilted and absf(gap) < 0.15, "%s side %d, angle %.2f deg, contact error %.3f" % [primitive, side, rad_to_deg(player.avatar.ground_angle), gap])
		player.reset_to(Vector2(center.x + 29.0, top - 16.0))
		for tick in 18:
			await physics_frame
		check(player.sliding and player.position.x > center.x + 31.0, primitive + " starts a downhill slide beyond the crown")
	player.free()
	field.free()
	print("RESULT: ", failures, " failures")
	quit(1 if failures else 0)
