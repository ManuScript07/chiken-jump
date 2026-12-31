class_name MobileUiTests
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

func _run() -> void:
	var layouts_ok := true
	var hits_ok := true
	var meters_aligned := true
	var desktop := MobileLayout.calculate(Vector2(540, 960), Rect2(0, 0, 540, 960))
	var samsung := MobileLayout.calculate(Vector2(540, 1170), Rect2(0, 51.5, 540, 1090))
	check(desktop.menu_factor == desktop.factor and samsung.menu_factor > desktop.menu_factor * 1.09, "tall portrait menus gain type size without changing desktop")
	check(samsung.jump.size == desktop.jump.size and samsung.left.size == desktop.left.size, "type scaling does not resize controls")
	for dimensions in [Vector2(540,960),Vector2(540,1200),Vector2(540,1260),Vector2(720,960),Vector2(320,568)]:
		for insets in [Vector2.ZERO,Vector2(12,38)]:
			var usable := Rect2(insets,dimensions-insets-Vector2(12,30))
			var layout := MobileLayout.calculate(dimensions,usable)
			var top: float = layout.pause.get_center().y + SculptedKey.PAUSE_FACE_TOP * layout.factor
			meters_aligned = meters_aligned and is_equal_approx(layout.meter.position.y, top)
			for action in ["left","right","jump","pause","meter"]:
				var rect: Rect2 = layout[action]
				layouts_ok = layouts_ok and usable.encloses(rect)
			layouts_ok = layouts_ok and not layout.left.intersects(layout.right) and not layout.right.intersects(layout.jump)
			layouts_ok = layouts_ok and layout.left.size.x>=48 and layout.pause.size.x>=40
			var hits: Dictionary = layout.hits
			for action in ["left","right","jump"]:
				var hit: Rect2 = hits[action]
				var visual: Rect2 = layout[action]
				hits_ok = hits_ok and usable.encloses(hit) and hit.encloses(visual)
				hits_ok = hits_ok and hit.position.y <= visual.position.y-24.0*layout.factor
				hits_ok = hits_ok and not hit.intersects(hits.pause)
			hits_ok = hits_ok and not hits.left.intersects(hits.right) and not hits.right.intersects(hits.jump)
			hits_ok = hits_ok and hits.jump.size.x >= usable.size.x*0.42 and hits.jump.size.x < usable.size.x*0.5
	check(layouts_ok,"controls fit phone/tablet layouts and simulated cutout/gesture insets without overlap")
	check(meters_aligned, "timer and the visible top of the pause bars align independently of insets")
	check(hits_ok,"expanded touch zones fit safe areas, stay disjoint, and reserve nearly half the width for jump")
	var level: ChickenLevel = load("res://scenes/main.tscn").instantiate()
	root.add_child(level)
	await process_frame
	level.field.running = false
	level.player.enabled = false
	for dimensions in [Vector2i(540,960),Vector2i(540,1200),Vector2i(540,1260),Vector2i(720,960),Vector2i(320,568)]:
		root.size = dimensions
		for i in 6:
			await process_frame
		var view_size := root.get_visible_rect().size
		var view := level.diorama
		var render_size := Vector2(view.scene_viewport.size)
		var reflection_size := Vector2(view.floor_reflection.viewport.size)
		var ratios_ok := absf(render_size.aspect()-view_size.aspect())<0.002 and absf(reflection_size.aspect()-view_size.aspect())<0.004
		var fits := true
		var gameplay_bottom := 0.0
		for point in [Vector2(0,280),Vector2(540,280),Vector2(540,620),Vector2(0,620)]:
			var screen: Vector2 = view.camera.unproject_position(LevelDesign.canvas_to_wall(point))/render_size*view_size
			fits = fits and Rect2(Vector2.ZERO,view_size).grow(1.0).has_point(screen)
			gameplay_bottom = maxf(gameplay_bottom,screen.y)
		var disk_screen := view.camera.unproject_position(LevelDesign.RIG_CENTER)/render_size*view_size
		fits = fits and disk_screen.y<level.hud.layout.controls_top-20
		fits = fits and gameplay_bottom<level.hud.layout.controls_top
		check(ratios_ok and fits and view_size.is_equal_approx(level.hud.size),"scene, reflections and controls preserve composition at "+str(dimensions))
		check(render_size.x*render_size.y<=RoomRenderController.PROFILE.pixel_budgets[0] and reflection_size.x*reflection_size.y<=90500,"offscreen rendering stays bounded at "+str(dimensions))
		if DisplayServer.get_name()!="headless":
			for i in 4:
				await RenderingServer.frame_post_draw
			var path := OS.get_user_data_dir().path_join("ui-%dx%d.png"%[dimensions.x,dimensions.y])
			root.get_texture().get_image().save_png(path)
		_check_star_results(level.hud, dimensions)
	print("RESULT: ",failures," failures")
	quit(0 if failures==0 else 1)

func _check_star_results(hud: GameHud, dimensions: Vector2i) -> void:
	var menu := hud.menu
	var run := RunSession.new()
	run.finish(RunSession.EndReason.TIME)
	var safe := MobileLayout.safe_rect(root)
	var fits := true
	for score in [0, 9, 10, 100, 123456789]:
		run.total_stars = score
		menu.show_state(run, true)
		var digits := menu.earned_view.get_rect()
		var right := menu.star_center.x + menu.star_radius
		fits = fits and digits.position.x >= safe.position.x and right <= safe.end.x
		fits = fits and is_equal_approx((digits.position.x + right) * 0.5, safe.get_center().x)
	check(fits, "timed digits and star stay centered at " + str(dimensions))
	menu.show_state(run, true, true)
	menu.refresh_layout()
	var colors := GameArt.PALETTE
	check(menu.item_views[0].tint == colors.accent and menu.record_label.tint == colors.reward, "timed record keeps the selection distinct at " + str(dimensions))
	run.start(PackedVector2Array([Vector2.ZERO]), false)
	run.collect(0)
	run.finish(RunSession.EndReason.COURSE_COMPLETE)
	var centered := true
	for has_next in [false, true]:
		run.has_next_course = has_next
		run.elapsed = 74.28 if has_next else 23.76
		for best in [false, true]:
			for color in [&"", &"BERRY"]:
				menu.personal_best = best
				menu.unlocked_color = color
				menu.show_state(run, true)
				menu.refresh_layout()
				centered = centered and _centered_result(menu)
				var time_position := menu.score_view.position
				menu.navigate(1)
				centered = centered and menu.score_view.position == time_position
				centered = centered and menu.item_views[1].tint == colors.accent
				centered = centered and menu.cursor.target(0).end.x < menu.item_views[1].position.x + 5.0 and menu.cursor.target(0).position.x > 0.0
		var last := menu.item_views[menu.options.size() - 1]
		var reward := menu.earned_view.get_rect()
		check(reward.position.y > last.get_rect().end.y and reward.end.y < hud.layout.controls_top, "trial reward clears actions and controls at " + str(dimensions))
	check(centered, "time and captions stay centered while navigating every victory layout at " + str(dimensions))
	menu.personal_best = false
	menu.unlocked_color = &""
	run.start(PackedVector2Array([Vector2.ZERO]))
	menu.show_state(run, true)

func _centered_result(menu: RunMenu) -> bool:
	var title_y := menu.heading_view.get_rect().get_center().y
	var first := menu.item_views[0]
	var first_y := first.position.y + first.optical_center_y()
	var top := menu.score_view.get_rect().get_center().y - menu.score_view.ink_height() * 0.5
	var bottom := top + menu.score_view.ink_height()
	for line: SculptedLabel in [menu.record_label, menu.reward]:
		if line.visible:
			var y := line.get_rect().get_center().y
			if y - line.ink_height() * 0.5 <= bottom:
				return false
			bottom = y + line.ink_height() * 0.5
	return (is_equal_approx(top + bottom, title_y + first_y)
		and top > title_y + menu.heading_view.ink_height() * 0.5
		and bottom < first_y - first.point_size * 0.5)
