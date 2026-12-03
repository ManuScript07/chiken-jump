extends SceneTree

const LEVEL := preload("res://scenes/main.tscn")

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
	root.add_child(level)
	var modifier := level.mode.star_phase_modifiers[0]
	_test_cycle(modifier)
	await _steps(2)
	level.player.enabled = false
	level.field.running = false
	for i in 2:
		for star in level.session.targets.size():
			check(level.session.collect(star), "early waves still allow ordinary star pickup")
		await _steps(39)
	check(level.session.wave_index == 2, "the modifier is reached through normal wave progression")
	var star := modifier.star_numbers[0] - 1
	if level.session.wave_index != 2 or star >= level.session.targets.size():
		await _finish(level)
		return
	check(level.session.star_opacity(star) == 1.0, "the modified star enters in its normal phase")

	var pickups: Array[int] = []
	level.session.star_collected.connect(func(index: int, _point: Vector2) -> void: pickups.append(index))
	await _steps(167)
	level.player.position = level.session.targets[star]
	var score_before := level.session.total_stars
	var time_before := level.session.remaining
	await _steps(4)
	check(is_equal_approx(level.session.star_opacity(star), modifier.translucent_opacity), "the star stays visibly translucent")
	check(level.session.star_opacity(0) == 1.0, "the other stars in this wave stay opaque")
	check(not level.session.collected[star] and level.session.total_stars == score_before and level.session.remaining < time_before and pickups.is_empty(), "contact with a translucent star awards no time, score, or pickup feedback")

	var phase_before_pause := level.session.star_opacity(star)
	var elapsed_before_pause := level.session.elapsed
	level.session.pause()
	await _steps(40)
	check(level.session.star_opacity(star) == phase_before_pause and level.session.elapsed == elapsed_before_pause, "pausing freezes the phase clock")
	level.session.resume()
	await _steps(70)
	check(level.session.collected[star] and level.session.total_stars == score_before + 1 and pickups == [star], "a player waiting on the star collects it once the regular phase returns")
	level.restart()
	check(level.session.wave_index == 0 and level.session.star_opacity(star) == 1.0 and level.session.collect(star), "restart clears the modifier and restores the ordinary first wave")
	await _finish(level)

func _test_cycle(modifier: StarPhaseModifier) -> void:
	var middle_out := modifier.visible_time + modifier.fade_time * 0.5
	var middle_in := modifier.visible_time + modifier.fade_time * 1.5 + modifier.translucent_time
	var next_cycle := modifier.visible_time + modifier.fade_time * 2.0 + modifier.translucent_time + 0.01
	for time in [middle_out, middle_in]:
		var opacity := modifier.opacity_at(time)
		check(opacity > modifier.translucent_opacity and opacity < 1.0 and not modifier.is_collectible(time), "a partially transparent star cannot be collected during either fade")
	check(modifier.opacity_at(next_cycle) == 1.0 and modifier.is_collectible(next_cycle), "full opacity returns together with collectibility")
	check(modifier.applies_to_wave(3) and not modifier.applies_to_wave(4) and modifier.applies_to_wave(5), "the configured modifier recurs in alternating later waves")

func _steps(count: int) -> void:
	for i in count:
		await physics_frame

func _finish(level: ChickenLevel) -> void:
	paused = false
	level.queue_free()
	await create_timer(0.2).timeout
	print("RESULT: ", failures, " failures")
	quit(0 if failures == 0 else 1)
