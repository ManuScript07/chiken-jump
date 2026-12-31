class_name RoomRenderTests
extends SceneTree

const DESIGN = preload("res://scripts/level_design.gd")
var failures := 0

func _initialize() -> void:
	# Pixel checks compare a buffer of the size of the window.
	ProjectSettings.set_setting("game/rendering/desktop_density", 1)
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if value:
		print("PASS: ",message)
	else:
		failures += 1
		printerr("FAIL: ",message)

func luminance(color: Color) -> float:
	return color.r*0.2126+color.g*0.7152+color.b*0.0722

func row_max_jump(frame: Image, y: int) -> float:
	var largest := 0.0
	for x in range(31,510):
		largest = maxf(largest,absf(luminance(frame.get_pixel(x,y))-luminance(frame.get_pixel(x-1,y))))
	return largest

func _run() -> void:
	var level: ChickenLevel = load("res://scenes/main.tscn").instantiate()
	root.add_child(level)
	await process_frame
	level.field.running = false
	level.player.enabled = false
	# Inspect the light footprint without legitimate prop shadows crossing the sample rows.
	level.diorama.rotor.visible = false
	for i in 8:
		await RenderingServer.frame_post_draw
	var empty_room := root.get_texture().get_image()
	var floor_is_smooth := true
	for y in range(550,801,20):
		floor_is_smooth = floor_is_smooth and row_max_jump(empty_room,y)<0.04
	check(floor_is_smooth,"unobstructed floor has no exposed spotlight edge")
	level.diorama.rotor.visible = true
	for angle in [0.0,PI/4.0,PI/2.0]:
		level.field.angle = angle
		level.field.update_projection(true)
		for i in 8:
			await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		check(row_max_jump(frame,250)<0.04,"wall has no shadow-acne stripes at phase %.0f" % rad_to_deg(angle))
		check(luminance(frame.get_pixel(70,300))-luminance(frame.get_pixel(70,730))>0.15,"floor and wall retain distinct lighting at phase %.0f" % rad_to_deg(angle))
		# A known interior point of the beige cube's real shadow, away from edges.
		var canvas_point := DESIGN.project_point(DESIGN.pieces()[0].center,angle)
		var on_wall := DESIGN.canvas_to_wall(canvas_point)
		var pixel := Vector2i(level.diorama.camera.unproject_position(on_wall))
		var shade := frame.get_pixelv(pixel)
		check(luminance(shade)<0.5,"3D cube casts a visible physical shadow at phase %.0f" % rad_to_deg(angle))
		check(shade.b > shade.r*1.3 and shade.b > shade.g*1.15,"wall shadow has the requested dark blue tint at phase %.0f" % rad_to_deg(angle))
		var bounce: Light3D = level.diorama.rotor.get_parent().get_node("FloorBounce")
		bounce.shadow_enabled = false
		for i in 4:
			await RenderingServer.frame_post_draw
		var unshadowed := root.get_texture().get_image()
		var shadow_pixels := 0
		for y in range(580,800):
			for x in range(180,460):
				if luminance(unshadowed.get_pixel(x,y))-luminance(frame.get_pixel(x,y))>0.025:
					shadow_pixels += 1
		check(shadow_pixels > 12,"3D installation retains visible contact and self shadows at phase %.0f" % rad_to_deg(angle))
		print("Visible 3D shadow pixels: ",shadow_pixels)
		bounce.shadow_enabled = true
	var disk_travel := preload("res://assets/modes/course.tres").stages[2].disk_travel
	var shadow_follows := true
	for offset in [-disk_travel,disk_travel]:
		level.field.angle = 0.0
		level.field.offset_x = offset
		level.field.update_projection(true)
		for i in 8:
			await RenderingServer.frame_post_draw
		var shifted := root.get_texture().get_image()
		var point := DESIGN.project_point(level.field.pieces[0].center,0.0,offset)
		var pixel := Vector2i(level.diorama.camera.unproject_position(DESIGN.canvas_to_wall(point)))
		var shade := shifted.get_pixelv(pixel)
		shadow_follows = shadow_follows and luminance(empty_room.get_pixelv(pixel))-luminance(shade)>0.25
	check(shadow_follows,"a real shadow covers its predicted position at both disk travel limits")
	var diorama := level.diorama
	diorama.set_simulation_paused(true)
	for i in 4:
		await RenderingServer.frame_post_draw
	root.size = Vector2i(440, 980)
	for i in 4:
		await RenderingServer.frame_post_draw
	var frozen_room := diorama.scene_viewport.get_texture().get_image()
	var wall := frozen_room.get_pixel(int(frozen_room.get_width() * 0.13), int(frozen_room.get_height() * 0.31))
	var floor := frozen_room.get_pixel(int(frozen_room.get_width() * 0.13), int(frozen_room.get_height() * 0.76))
	check(luminance(wall) - luminance(floor) > 0.15, "resizing while paused redraws the room instead of losing the frozen frame")
	diorama.hide()
	diorama.set_simulation_paused(false)
	var hidden_targets: Array[SubViewport] = [diorama.scene_viewport, diorama.wall_viewport, diorama.floor_reflection.viewport, diorama.disk_reflection.viewport]
	for viewport in hidden_targets:
		check(viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "a hidden room suspends its render targets")
	diorama.show()
	check(diorama.scene_viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "showing the room restores live rendering")
	print("RESULT: ",failures," failures")
	quit(0 if failures==0 else 1)
