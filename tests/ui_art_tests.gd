class_name UiArtTests
extends SceneTree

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

func surface(dimensions: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = dimensions
	viewport.world_2d = World2D.new()
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	return viewport

func settle() -> void:
	for i in 4:
		await RenderingServer.frame_post_draw

func face_top(image: Image) -> int:
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x,y)
			if pixel.a>0.95 and pixel.r>0.75 and pixel.g>0.7:
				return y
	return -1

func _check_home_menu() -> void:
	var menu := FrontMenu.new()
	var path := "user://ui-art-none.cfg"
	menu.bind_profile(PlayerOptions.new(path), CourseProgress.new(path), [], ArcadeRecord.new(path), ArcadeRecord.new(path))
	root.add_child(menu)
	menu.size = root.get_visible_rect().size
	var locale := TranslationServer.get_locale()
	for language in ["ru", "en"]:
		TranslationServer.set_locale(language)
		menu.reset_selection()
		await settle()
		var padding := true
		for label in menu.words.filter(func(word: SculptedLabel) -> bool: return word.visible):
			var image: Image = label.texture.get_image()
			var bounds := image.get_used_rect()
			padding = padding and bounds.has_area() and Rect2i(Vector2i.ZERO, image.get_size()).encloses(bounds.grow(2))
		check(padding, "home relief keeps transparent margins for the bevel and outline in " + language)
		var reused := true
		for step in FrontMenu.ROWS.size():
			menu.navigate(1)
			for word in menu.words:
				if not word.visible:
					continue
				# The node retains UPDATE_ONCE after the renderer consumes it.
				var updates := RenderingServer.viewport_get_update_mode(word.viewport.get_viewport_rid())
				reused = reused and not word.render_dirty and updates == RenderingServer.VIEWPORT_UPDATE_DISABLED
			var selected := menu.words[menu.selection]
			reused = reused and selected.material == menu.selected_ink and selected.tint == GameArt.PALETTE.accent
		check(reused, "the selection switches immediately without rendering new 3D text in " + language)
	menu.selection = FrontMenu.ROWS.find(&"SETTINGS")
	menu.navigate(0)
	check(menu.words[1].material == menu.row_ink and menu.words[menu.selection].material == menu.selected_ink, "inner pages use the same lettering")
	menu.close_page()
	check(menu.words[menu.selection].material == menu.selected_ink, "return keeps the selection")
	menu.queue_free()
	await process_frame
	TranslationServer.set_locale(locale)

func _check_avatar_effects() -> void:
	var panel := surface(Vector2i(244, 154))
	var actor := SquareAvatar.new()
	panel.add_child(actor)
	actor.position = Vector2(206, 80)
	for item in PlayerOptions.WARDROBE.of_kind(WardrobeItem.Kind.TRAIL):
		if item.random:
			continue
		actor.trail_item = item
		actor.trail.clear()
		for i in 16:
			var point := Vector2(32 + 10 * i, 75.0 - 20.0 * sin(i * 0.21))
			actor.trail.append({"point": point, "angle": 0.2, "life": AvatarTrail.lifetime(item) * (i + 1) / 17.0, "id": i})
		actor.queue_redraw()
		await settle()
		var bounds := panel.get_texture().get_image().get_used_rect()
		check(bounds.position.x < 130 and bounds.end.x >= 220, "visible trail and cube for " + item.id)
	actor.trail.clear()
	actor.hide()
	var marks := CubeContactMarks.new()
	panel.add_child(marks)
	for item in PlayerOptions.WARDROBE.of_kind(WardrobeItem.Kind.LANDING):
		if item.random:
			continue
		marks.play(Vector2(122, 104), 0.05, CubeContactMarks.Kind.LANDING, 1.0, Vector2.ONE, item)
		marks.set_process(false)
		marks._process(marks.marks[0].time * 0.35)
		await settle()
		check(panel.get_texture().get_image().get_used_rect().size.x > 12, "visible contact for " + item.id)
		marks._process(2.0)
		check(marks.marks.is_empty() and not marks.visible and not marks.is_processing(), "idle after " + item.id)
	panel.queue_free()

## The middle of everything visible, finer than a pixel.
func ink_center(image: Image) -> Vector2:
	var sum := Vector2.ZERO
	var weight := 0.0
	for y in image.get_height():
		for x in image.get_width():
			var ink := image.get_pixel(x, y).a
			sum += Vector2(x, y) * ink
			weight += ink
	return sum / weight

## One letter: in a long word the smoothing of its strokes shifts the middle too.
func _check_swelling_word() -> void:
	var panel := surface(Vector2i(128, 130))
	var word := MenuLettering.label(panel, MenuLettering.material())
	MenuLettering.place(word, "о", Vector2(64.3, 65.4), 70.0, GameArt.PALETTE.title)
	var centers: Array[Vector2] = []
	for i in 20:
		word.scale = Vector2.ONE * (1.0 + 0.003 * i)
		await settle()
		centers.append(ink_center(panel.get_texture().get_image()))
	var jolt := 0.0
	for i in range(1, centers.size() - 1):
		jolt = maxf(jolt, (centers[i + 1] - 2.0 * centers[i] + centers[i - 1]).length())
	check(jolt < 0.06, "a swelling word does not tremble (%.3f px)" % jolt)
	panel.queue_free()

## The ray of a lighthouse and the spot around the star are one light.
func _check_lamp_light() -> void:
	var panel := surface(Vector2i(540, 640))
	var stage := CourseStage.new()
	stage.goal = CourseStage.Goal.BEAM
	var session := RunSession.new()
	var view := GoalView.new()
	panel.add_child(view)
	var lamp := Vector2(120, 90)
	for point: Vector2 in [Vector2(380, 470), Vector2(190, 130)]:
		session.start(PackedVector2Array([point]), false)
		view.open(stage, session)
		view.lamp = lamp
		await settle()
		var image := panel.get_texture().get_image()
		# The star covers the middle. A border across the way would be a step
		# of 0.3, the glow of the lamp alone falls by 0.13 in three pixels.
		var way := lamp.direction_to(point)
		var reach := lamp.distance_to(point) - 18.0
		var steps := PackedFloat32Array()
		for i in int(reach):
			steps.append(image.get_pixelv(Vector2i(lamp + way * i)).a)
		var leap := 0.0
		var dimmest := 1.0
		for i in range(3, steps.size()):
			leap = maxf(leap, absf(steps[i] - steps[i - 3]))
			dimmest = minf(dimmest, steps[i])
		check(leap < 0.16 and dimmest > 0.22, "the light flows from the lamp into the star over %d px (step %.3f, dimmest %.2f)" % [reach, leap, dimmest])
	panel.queue_free()

func _run() -> void:
	await _check_avatar_effects()
	await _check_swelling_word()
	await _check_lamp_light()
	var captures: Array[SubViewport] = []
	var keys: Array[SculptedKey] = []
	for kind in ["left","right","jump"]:
		var viewport := surface(Vector2i(128,140))
		var key := SculptedKey.new()
		key.kind = kind
		key.position = Vector2(10,11)
		key.size = Vector2(108,118)
		viewport.add_child(key)
		captures.append(viewport)
		keys.append(key)
	await settle()
	var left := captures[0].get_texture().get_image()
	var right := captures[1].get_texture().get_image()
	var difference := 0.0
	var maximum := 0.0
	for y in left.get_height():
		for x in left.get_width():
			var a := left.get_pixel(x,y)
			var b := right.get_pixel(left.get_width()-1-x,y)
			var error := absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)+absf(a.a-b.a)
			difference += error
			maximum = maxf(maximum,error)
	difference /= float(left.get_width()*left.get_height()*4)
	check(difference<0.002,"left/right keys, bevels and cast shadows are pixel-mirrored; mean error="+str(difference))
	var jump := captures[2].get_texture().get_image()
	var jump_height := jump.get_used_rect().size.y
	check(left.get_used_rect().size.y<=jump_height and right.get_used_rect().size.y<=jump_height,"direction keys including extrusion and shadow are no taller than jump: "+str(left.get_used_rect().size.y)+" / "+str(right.get_used_rect().size.y)+" <= "+str(jump_height))
	var top := face_top(left)
	for key in keys:
		key.held = true
	await create_timer(0.16).timeout
	await settle()
	var pressed := captures[0].get_texture().get_image()
	var pressed_jump_height := captures[2].get_texture().get_image().get_used_rect().size.y
	check(pressed.get_used_rect().size.y<=pressed_jump_height,"pressed direction key also stays within jump key height")
	check(face_top(pressed)>top+3,"pressing translates the face downward without tilting it")
	var viewport := surface(Vector2i(440,80))
	var meter := SculptedMeter.new()
	meter.position = Vector2(20,15)
	meter.size = Vector2(400,24)
	meter.ratio = 0.5
	viewport.add_child(meter)
	await settle()
	var image := viewport.get_texture().get_image()
	var gold := image.get_pixel(100,27)
	var slot := image.get_pixel(300,27)
	var side := image.get_pixel(100,43)
	check(gold.r>slot.r+0.2 and gold.g>slot.g+0.2 and side.a>0.95 and side.r<gold.r-0.2,"meter visibly separates its fill, recessed slot and solid lower wall")
	var medallion := StarMedallion.new()
	root.add_child(medallion)
	await settle()
	var star_image := medallion.texture.get_image()
	var arrays := medallion.model.mesh.surface_get_arrays(0)
	var triangles := (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()/3
	check(medallion.model.mesh.get_aabb().size.z>0.4 and triangles<=100,"HUD star is a closed bevelled 3D mesh with visible thickness and a small triangle budget")
	check(RenderingServer.viewport_get_update_mode(medallion.viewport.get_viewport_rid())==RenderingServer.VIEWPORT_UPDATE_DISABLED and medallion.viewport.positional_shadow_atlas_size==0,"static star renders once and allocates no shadow map")
	check(star_image.get_pixel(0,0).a==0 and star_image.get_used_rect().has_area(),"star render has a transparent background without a cast shadow")
	var axis_top := medallion.model.to_global(Vector3(0,0.7,0.16))
	var axis_bottom := medallion.model.to_global(Vector3(0,-0.7,0.16))
	var badge_camera := medallion.viewport.get_camera_3d()
	check(absf(badge_camera.unproject_position(axis_top).x-badge_camera.unproject_position(axis_bottom).x)<0.05,"star vertical axis stays upright in its render")
	medallion.model.rotation_degrees.y += 40
	axis_top = medallion.model.to_global(Vector3(0,0.7,0.16))
	axis_bottom = medallion.model.to_global(Vector3(0,-0.7,0.16))
	check(absf(badge_camera.unproject_position(axis_top).x-badge_camera.unproject_position(axis_bottom).x)<0.05,"star stays upright when turned to the side")
	medallion.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await settle()
	check(star_image.get_data()!=medallion.texture.get_image().get_data(),"rotating the real star changes visible geometry and lighting")
	var atlas := GameArt.STAR_ATLAS.get_image()
	check(atlas.get_data_size() <= 3 * 1024 * 1024, "both star sizes share at most 3 MiB")
	for small in [false, true]:
		var atlas_ok := true
		var first_frame := atlas.get_region(StarMedallion.atlas_region(0, small))
		for frame in StarMedallion.ATLAS_FRAMES:
			var sprite := atlas.get_region(StarMedallion.atlas_region(frame, small))
			atlas_ok = atlas_ok and sprite.get_used_rect().has_area()
			if frame > 0:
				atlas_ok = atlas_ok and sprite.get_data() != first_frame.get_data()
		check(atlas_ok, "every star angle is visible at %d px" % first_frame.get_width())
		var coverage := {}
		for y in first_frame.get_height():
			for x in first_frame.get_width():
				coverage[first_frame.get_pixel(x, y).a8] = true
		check(coverage.size() >= 10, "star edges have subpixel coverage at %d px" % first_frame.get_width())
	var label := SculptedLabel.new()
	root.add_child(label)
	label.configure("Заново",31,Color("e9e4db"))
	await settle()
	var front := label.camera.unproject_position(label.model.to_global(Vector3(0,0,0.11)))
	var back := label.camera.unproject_position(label.model.to_global(Vector3(0,0,-0.11)))
	check(label.model.mesh is TextMesh and back.y>front.y+4,"real text extrusion is visibly below the letter faces")
	var mesh_id := label.model.mesh.get_instance_id()
	label.configure("Заново",31,Color("e9e4db"))
	check(label.model.mesh.get_instance_id()==mesh_id and RenderingServer.viewport_get_update_mode(label.viewport.get_viewport_rid())==RenderingServer.VIEWPORT_UPDATE_DISABLED,"unchanged lettering reuses its mesh and cached render")
	check(label.texture_filter==CanvasItem.TEXTURE_FILTER_LINEAR and label.raster_scale>=2.0 and label.viewport.size.y>=label.size.y*2.0,"cached lettering uses linear sampling and at least double-resolution rasterization")
	var render_size := label.viewport.size
	var cached_pixels := label.texture.get_image().get_data()
	label.viewport.size += Vector2i(31, 0)
	await settle()
	check(label.texture is ImageTexture and label.texture.get_image().get_data() == cached_pixels, "lettering retains its pixels when the inactive 3D render target is recreated")
	label.viewport.size = render_size
	label.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(RenderingServer.viewport_get_update_mode(label.viewport.get_viewport_rid())==RenderingServer.VIEWPORT_UPDATE_ONCE,"letter textures refresh after the app returns to the foreground")
	await settle()
	check(RenderingServer.viewport_get_update_mode(label.viewport.get_viewport_rid())==RenderingServer.VIEWPORT_UPDATE_DISABLED and label.texture.get_image().get_used_rect().has_area(),"refreshed lettering returns to its cached render mode with visible pixels")
	label.hide()
	label.configure("назад", 31, Color("e9e4db"))
	check(RenderingServer.viewport_get_update_mode(label.viewport.get_viewport_rid()) == SubViewport.UPDATE_DISABLED, "editing a hidden label leaves its render target idle")
	label.show()
	check(RenderingServer.viewport_get_update_mode(label.viewport.get_viewport_rid()) == SubViewport.UPDATE_ONCE, "showing a changed label schedules a fresh render")
	await settle()
	check(label.texture.get_image().get_used_rect().has_area() and label.texture.get_image().get_data() != cached_pixels, "menu text renders the new word when shown again")
	label.configure("",20,Color("f1d393"),1)
	await settle()
	check(label.model.mesh is ArrayMesh and label.model.mesh.get_aabb().size.z>0.2 and label.texture is ImageTexture, "menu arrows keep their solid depth in a cached image")
	var picker := surface(Vector2i(320, 96))
	var word := PickerLabel.new()
	picker.add_child(word)
	word.place("режим игры", Vector2(160, 48), 27, 300)
	await settle()
	var initial := picker.get_texture().get_image()
	word.place("game mode", Vector2(160, 48), 27, 300)
	await RenderingServer.frame_post_draw
	var changed := picker.get_texture().get_image()
	check(initial.get_used_rect().has_area() and changed.get_used_rect().has_area() and changed.get_data() != initial.get_data(), "picker captions switch languages on the first frame")
	await settle()
	check(changed.get_data() == picker.get_texture().get_image().get_data() and word.get_child_count() == 0, "picker captions stay stable without a render target")

	var panel := surface(Vector2i(198, 72))
	var digits := ScoreDigits.new()
	panel.add_child(digits)
	digits.configure("0/4", 36.0)
	await settle()
	var before := panel.get_texture().get_image()
	var fixed_width := digits.size.x
	digits.configure("1/4", 36.0)
	await settle()
	var after := panel.get_texture().get_image()
	check(before.get_used_rect().has_area() and before.get_data() != after.get_data(), "a pickup immediately changes the number")
	check(digits.size.x == fixed_width and digits.get_child_count() == 0, "fixed advances and no per-score render target")
	digits.configure("10", 36.0)
	check(digits.size.x < fixed_width and digits.size.x > 36, "the counter handles two-digit totals")
	await _check_home_menu()
	print("RESULT: ",failures," failures")
	quit(0 if failures==0 else 1)
