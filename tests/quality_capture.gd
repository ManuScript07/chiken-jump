extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_capture")

# Integrate the alpha coverage along each column near the top edge.
# This measures the contour independently of the face color and glow.
func _edge_error(image: Image, center: Vector2, angle: float) -> float:
	var total := 0.0
	var top := center + Vector2.UP.rotated(angle) * SquarePlayer.BODY_SIZE.y * 0.5
	var first := roundi(top.x) - 7
	for x in range(first, first + 14):
		var expected := top.y + (x + 0.5 - top.x) * tan(angle)
		var start := floori(expected) - 3
		var estimated := float(start + 7)
		for y in range(start, start + 7):
			estimated -= image.get_pixel(x, y).a
		total += pow(expected - estimated, 2)
	return sqrt(total / 14.0)

func _capture() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP: requires the graphics renderer")
		quit()
		return
	var level := preload("res://scenes/main.tscn").instantiate() as ChickenLevel
	root.add_child(level)
	var room := level.diorama
	var player := level.player
	level.set_physics_process(false)
	level.field.running = false
	player.enabled = false
	level.field.angle = deg_to_rad(45)
	level.field.update_projection(true)
	room.projection_canvas.set_process(false)
	player.position = Vector2(158.25, 318.375)
	for i in 35:
		await RenderingServer.frame_post_draw
	for degrees in [0, 7, 23, 45]:
		player.avatar.spin = deg_to_rad(degrees)
		player.avatar.queue_redraw()
		for i in 4:
			await RenderingServer.frame_post_draw
		var layer := room.wall_viewport.get_texture().get_image()
		var error := _edge_error(layer, player.global_position, player.avatar.spin)
		print("Edge at %d degrees, RMS %.4f px" % [degrees,error])
		if error > 0.1:
			printerr("FAIL: unstable edge at ", degrees)
			failures += 1
		if "--capture" in OS.get_cmdline_user_args():
			var output := "res://.godot/cube-after-%s" % degrees
			layer.save_png(output + "-layer.png")
			room.scene_viewport.get_texture().get_image().save_png(output + "-room.png")
	level.queue_free()
	await process_frame
	print("RESULT: ", failures, " failures")
	quit(1 if failures else 0)
