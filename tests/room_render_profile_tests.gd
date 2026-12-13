extends SceneTree

const PROFILE := RoomRenderController.PROFILE

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var aa := Viewport.MSAA_2X
	check(PROFILE.shadow_quality(0) == RenderingServer.SHADOW_QUALITY_SOFT_HIGH, "top tier smooths shadow edges without a bigger atlas")
	for tier in range(1, PROFILE.mobile_pixel_budgets.size() + 1):
		check(PROFILE.shadow_quality(tier) == RenderingServer.SHADOW_QUALITY_SOFT_LOW, "tier %d uses the lighter filter" % tier)
	check(PROFILE.room_msaa(aa, 0, 0x040702) == Viewport.MSAA_DISABLED, "legacy mobile OpenGL avoids the framebuffer leak")
	check(PROFILE.room_msaa(aa, 0, 0x040800) == aa and PROFILE.room_msaa(aa, 1, 0x040800) == aa, "4.8 keeps mobile 2x MSAA through the first resolution reduction")
	check(PROFILE.room_msaa(aa, 2, 0x040800) == Viewport.MSAA_DISABLED, "continued overload releases the multisample buffer")
	check(PROFILE.initial_tier(3 * 1024 ** 3) == 2 and PROFILE.initial_tier(8 * 1024 ** 3) == 0, "limited RAM starts with a smaller buffer")
	var desktop := PROFILE.render_size(Vector2(540, 960), Vector2i(1080, 1920))
	check(desktop == Vector2i(540, 960), "the desktop keeps its reference rendering size")
	check(PROFILE.wall_scale(desktop) == 1.0, "base tier keeps the original wall texture budget")
	check(PROFILE.wall_scale(Vector2i(744, 1612)) > 1.35 and PROFILE.wall_scale(Vector2i(1440, 3200)) <= 1.4, "wall detail follows room resolution up to the configured cap")
	var small := PROFILE.render_size(Vector2(540, 1200), Vector2i(720, 1600), 0)
	check(small == Vector2i(720, 1600), "a 720p phone can render at native resolution")
	var samsung := PROFILE.render_size(Vector2(540, 1170), Vector2i(1080, 2340), 0)
	check(samsung.x >= 740 and samsung.x * samsung.y <= PROFILE.mobile_pixel_budgets[0], "1080p portrait gets a larger, bounded room buffer")
	var high_dpi := PROFILE.render_size(Vector2(540, 1170), Vector2i(1440, 3120), 0)
	check(high_dpi == samsung, "higher display density respects the same GPU pixel budget")
	var tablet := PROFILE.render_size(Vector2(540, 720), Vector2i(1536, 2048), 0)
	check(absf(float(tablet.x) / tablet.y - 0.75) < 0.002, "a wider mobile viewport preserves its aspect ratio")
	var low_res := PROFILE.render_size(Vector2(540, 1170), Vector2i(480, 1040), 4)
	check(low_res.x <= 480 and low_res.y <= 1040, "even the fallback fits the device surface")

	var controller := RoomRenderController.new()
	_stats(controller, 11, 4.0, 1.0 / 60.0)
	controller.observe_frame(11, 0.26)
	_stats(controller, 11, 3.0, 1.0 / 60.0)
	check(controller.render_size(Vector2(540, 1170), Vector2i(1080, 2340), true) == samsung, "stable play and one stall keep the higher resolution")
	var changes := _stats(controller, 11, 2.5, 1.0 / 30.0)
	var balanced := controller.render_size(Vector2(540, 1170), Vector2i(1080, 2340), true)
	check(changes == 1 and balanced.x < samsung.x, "sustained slow frames lower the budget by one tier")
	controller.stop_observing(11)
	check(_stats(controller, 11, 1.0, 1.0 / 30.0) == 0, "resuming starts a new settling period")
	check(_stats(controller, 12, 4.0, 1.0 / 60.0) == 0 and controller.render_size(Vector2(540, 1170), Vector2i(1080, 2340), true) == balanced, "a new room inherits the chosen budget")
	_stats(controller, 12, 15.0, 1.0 / 30.0)
	check(controller.render_size(Vector2(540, 1170), Vector2i(1080, 2340), true) == Vector2i(540, 1170), "prolonged overload falls back to the original mobile resolution")
	controller.free()
	var limited := RoomRenderController.new()
	var changes_on_warning: Array[int] = []
	limited.memory_budget_reduced.connect(func(): changes_on_warning.append(1))
	limited.reduce_memory()
	limited.reduce_memory()
	check(changes_on_warning.size() == 1 and limited.room_msaa(true) == Viewport.MSAA_DISABLED and limited.room_msaa(false) == aa, "memory warnings release mobile MSAA once and leave desktop unchanged")
	check(limited.render_size(Vector2(540, 1170), Vector2i(1080, 2340), true) == Vector2i(540, 1170), "a memory warning selects the minimum budget immediately")
	limited.free()
	print("RESULT: ", failures, " failures")
	quit(0 if failures == 0 else 1)

func _stats(controller: RoomRenderController, source: int, elapsed: float, delta: float) -> int:
	var changes := 0
	for i in roundi(elapsed / delta):
		changes += int(controller.observe_frame(source, delta))
	return changes

func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)
