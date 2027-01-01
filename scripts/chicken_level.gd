class_name ChickenLevel
extends Node2D

signal exit_requested
signal back_requested
signal course_cleared(course: RunMode, elapsed: float, stars: int)
signal next_requested

const DESIGN = preload("res://scripts/level_design.gd")
const BOMB_FIELD := preload("res://scenes/bomb_field.tscn")
const WAVE_DELAY := 0.6
const ASSEMBLY_DURATION := 1.0
const GOAL_HINTS := {
	CourseStage.Goal.EGGS: &"EGGS_HINT", CourseStage.Goal.LANTERNS: &"LANTERNS_HINT", CourseStage.Goal.BEAM: &"BEAM_HINT",
}
## Wet feet are fine.
const TIDE_TOLERANCE := 9.0
## A target this deep in a shadow cannot be touched from its edge.
const SHADE_MARGIN := 10.0
## The first stage whose disk travels this far explains why the shadows grow.
const LONG_WAY := 0.8
## The hero stays visible for a while after the rules change.
const HARD_GRACE := 1.5
var mode: RunMode = preload("res://assets/modes/timed.tres")
var record: ArcadeRecord
var has_exit := false
var navigation: NavigationKeys
## Hints that stayed on the screen to the end. They do not come again during this visit.
var hints_read: Dictionary[StringName, bool] = {}
var active_stage: CourseStage
@onready var field: ShadowField = $ShadowField
@onready var player: SquarePlayer = $Player
@onready var diorama: DiskDiorama = $Diorama
@onready var hud: GameHud = $HUD
var session := RunSession.new()
var director := WaveDirector.new()
var arcade: ArcadeDirector
var arcade_order: ArcadeOrder
var crush := CrushDetector.new()
var veil: GhostVeil
var bombs: BombField
var wave_delay := 0.0
var rotation_phase := -1
var feedback: GameFeedback
var timed_layout: TimedLayout
var timeline: TimedLayoutPlayback

func _ready() -> void:
	# Observe the result of this tick's movement and collider updates.
	process_physics_priority = 100
	if feedback == null:
		feedback = GameFeedback.new()
		add_child(feedback)
	player.shadow_field = field
	player.read_axis = hud.horizontal_input
	field.run_session = session
	diorama.mount_gameplay(field,player,session)
	bombs = BOMB_FIELD.instantiate() as BombField
	bombs.wall_camera = diorama.camera
	diorama.scene_viewport.add_child(bombs)
	diorama.projection_canvas.incoming = bombs.active
	bombs.drop_landed.connect(diorama.projection_canvas.play_impact)
	bombs.drop_landed.connect(feedback.drop_landed.unbind(1))
	bombs.fades_finished.connect(diorama.set_room_effect_active.bind(false))
	field.projection_changed.connect(diorama.set_pose)
	hud.has_lobby = has_exit
	hud.menu.stage_count = mode.stages.size()
	hud.bind(session, navigation)
	hud.final_pickup_shown.connect(_show_course_result)
	hud.hint_read.connect(func(key: StringName) -> void: hints_read[key] = true)
	hud.action_pressed.connect(feedback.button_pressed)
	player.landed.connect(feedback.on_land)
	player.landed.connect(_on_landing)
	player.jumped.connect(feedback.on_jump)
	session.star_collected.connect(_fly_to_score)
	session.star_collected.connect(_glimpse.unbind(2))
	session.egg_taken.connect(feedback.egg_taken.unbind(2))
	session.changed.connect(_carry_egg)
	hud.jump_pressed.connect(_jump)
	hud.pause_pressed.connect(session.pause)
	hud.resume_pressed.connect(session.resume)
	hud.restart_pressed.connect(restart)
	hud.next_pressed.connect(next_requested.emit)
	session.state_changed.connect(_on_state_changed)
	session.star_collected.connect(diorama.projection_canvas.add_pickup)
	session.wave_completed.connect(_on_wave_completed)
	session.hard_started.connect(_on_hard_started)
	session.targets_replaced.connect(_refresh_wave_objects)
	hud.lobby_pressed.connect(exit_requested.emit)
	hud.back_pressed.connect(back_requested.emit)
	if record != null:
		session.star_collected.connect(_register_score)
		session.state_changed.connect(_settle_record)
		session.wave_completed.connect(record.checkpoint.unbind(1), CONNECT_DEFERRED)
		session.state_changed.connect(record.flush.unbind(1))
	if mode.is_timed() and mode.installation != DESIGN.INSTALLATION_SCENE:
		diorama.show_installation(mode.installation)
		field.use_installation(DESIGN.describe_installation(diorama.installation))
	restart()

func _fly_to_score(_index: int, point: Vector2) -> void:
	feedback.star_collected(_index, point, session.goal)
	player.avatar.flash_pickup(point - player.position)
	hud.launch_star(_wall_to_hud(point))

func _wall_to_hud(point: Vector2) -> Vector2:
	var pixel := diorama.camera.unproject_position(DESIGN.canvas_to_wall(point))
	var local := pixel / Vector2(diorama.scene_viewport.size) * diorama.scene_container.size
	return hud.get_global_transform().affine_inverse() * (diorama.scene_container.get_global_transform() * local)

func _refresh_wave_objects() -> void:
	var pattern := mode.bombs if active_stage == null else active_stage.bombs
	if not session.hard:
		if arcade != null and pattern != null:
			pattern = arcade.protect_route(pattern) if arcade.tide == null else null
		bombs.begin_wave(pattern if timeline == null else null)
	if active_stage != null:
		session.goal = active_stage.goal
		session.ordered = active_stage.ordered or active_stage.goal != CourseStage.Goal.STARS
		if active_stage.phase != null:
			session.apply_star_phase(active_stage.phase)
	diorama.projection_canvas.show_stage(active_stage)
	diorama.tide.open(current_tide())
	if session.timed and timeline == null:
		for modifier in mode.star_phase_modifiers:
			if modifier != null and modifier.applies_to_wave(session.wave_index + 1):
				session.apply_star_phase(modifier)

func _detonate(bomb: WallBomb) -> void:
	var center := _wall_to_hud(bomb.wall_point)
	player.hide()
	hud.play_bomb_burst(center)
	feedback.bomb_exploded()
	session.finish(RunSession.EndReason.BOMB)

func _register_score(_index: int, _point: Vector2) -> void:
	if mode.is_timed() and not session.slowed:
		record.register(session.total_stars)

## The speed of a run is judged at its end. The record follows the same verdict as the result.
func _settle_record(state: int) -> void:
	if not mode.is_timed() or state != RunSession.State.FINISHED:
		return
	if session.slowed:
		record.retract(hud.record_at_start)
	else:
		record.register(session.total_stars)

func restart() -> void:
	get_tree().paused = false
	diorama.set_palette(mode.card)
	_configure_timed_layout()
	if not mode.is_timed():
		_show_course(mode.stages[0],true)
		diorama.paint_stage(mode.card, active_stage, 0.0)
		_reset_course_attempt()
		session.start(active_stage.route(),false)
		_settle_seats()
		session.start_stage_clock(active_stage.clock())
		_hint_stage()
		return
	hud.record_at_start = record.best if record != null else -1
	veil = GhostVeil.new(mode.vanishing) if mode.vanishing != null else null
	if veil != null:
		veil.fading.connect(_warn_vanishing)
	if mode.arcade != null and timeline == null and mode.installation == DESIGN.INSTALLATION_SCENE and mode.arcade.is_playable():
		if arcade == null:
			diorama.show_installation(ArcadeRig.INSTALLATION)
			field.use_installation(DESIGN.describe_installation(diorama.installation))
		if arcade_order == null:
			arcade_order = ArcadeOrder.new()
		arcade = ArcadeDirector.new(mode.arcade, arcade_order)
		arcade.mood = mode.card if mode.vanishing != null else null
		director = arcade
		field.arcade_rig = ArcadeRig.new(field.pieces, player, mode.arcade.morph_time)
		diorama.arcade_rig = field.arcade_rig
		field.speed_limit = mode.arcade.speed_limit
		field.acceleration = mode.arcade.acceleration
	elif arcade != null:
		arcade = null
		director = WaveDirector.new()
		field.arcade_rig = null
		diorama.arcade_rig = null
		field.speed_limit = WaveDirector.MAX_ROTATION_SPEED
		field.acceleration = ShadowField.ANGULAR_ACCELERATION
		diorama.show_installation(mode.installation)
		field.use_installation(DESIGN.describe_installation(diorama.installation))
	_show_course(null)
	rotation_phase = 0
	var angle := deg_to_rad(mode.arcade.start_angle) if arcade != null else 0.0
	_reset_attempt(DESIGN.PLAYER_START, angle, director.rotation_target(0))
	if timeline == null:
		session.start(director.build_wave(0,field.polygons,player.position,PackedVector2Array()))
	else:
		session.start(PackedVector2Array(), true, true)
		timeline.advance(0.0, bombs)

func _configure_timed_layout() -> void:
	if timed_layout != null:
		timed_layout.queue_free()
		timed_layout = null
	timeline = null
	if mode.is_timed() and mode.use_timed_layout and mode.timed_layout != null:
		var authored_scene := mode.timed_layout.instantiate()
		if authored_scene is TimedLayout:
			timed_layout = authored_scene
			timed_layout.hide()
			add_child(timed_layout)
			timeline = TimedLayoutPlayback.new(timed_layout)
		else:
			push_warning("Timed layout scene must have a TimedLayout root. Using waves.")
			authored_scene.free()
	field.motion_layout = timeline if timeline != null and timeline.has_platform_keys() else null
	diorama.projection_canvas.timeline = timeline

func _show_course(stage: CourseStage, force: bool = false) -> void:
	if stage==active_stage and not force:
		return
	active_stage = stage
	diorama.show_installation(stage.installation if stage!=null else mode.installation)
	field.use_installation(DESIGN.describe_installation(diorama.installation))

func _reset_attempt(start: Vector2, angle: float, speed: float) -> void:
	hud.clear_stage_hint()
	wave_delay = 0.0
	crush.reset()
	field.course = active_stage
	field.part_motion = diorama.part_motion
	if field.part_motion != null:
		field.part_motion.stage = active_stage
	player.wind = 0.0
	field.reset(angle,speed)
	player.allow_air_jump = active_stage!=null
	player.reset_to(start)
	player.avatar.play_entrance()
	player.show()
	diorama.projection_canvas.clear_effects()
	hud.clear_star_flights()

func _reset_course_attempt() -> void:
	_reset_attempt(active_stage.start,deg_to_rad(active_stage.start_angle_degrees),active_stage.rotation_at(0.0))

func _jump() -> void:
	if session.state==RunSession.State.RUNNING and (session.timed or not session.awaiting_wave):
		player.request_jump()

func _on_state_changed(state: int) -> void:
	player.input_axis = 0.0
	player.jump_buffer = 0.0
	player.jump_pending = false
	var stopped := state!=RunSession.State.RUNNING
	diorama.projection_canvas.refresh()
	if state == RunSession.State.FINISHED:
		# The result must explain itself: show where the ghost was. The hero of
		# a finished course has already left the wall to the result time.
		if veil != null:
			player.avatar.concealed = false
			player.avatar.presence = 1.0
		var classic := session.timed and arcade == null
		var retirement := BombField.Retirement.FADE_ON_RESULT if classic else BombField.Retirement.SHRINK_ON_RESULT
		diorama.set_room_effect_active(bombs.fade_out_wave(retirement))
	diorama.set_simulation_paused(stopped)
	get_tree().paused = stopped

func _glimpse() -> void:
	if veil != null:
		veil.glimpse()

func _on_landing(impact: float) -> void:
	if veil != null:
		veil.landed(impact)

func _warn_vanishing() -> void:
	feedback.hero_fading()
	_hint_once(&"GHOST_HINT")

func _show_hero() -> void:
	player.avatar.presence = veil.opacity()
	player.avatar.concealed = veil.phase == GhostVeil.Phase.GONE

func _on_wave_completed(_index: int) -> void:
	if not session.timed:
		_complete_stage()
		return
	wave_delay = WAVE_DELAY

func _on_hard_started() -> void:
	bombs.fade_out_wave()
	rotation_phase = 0
	arcade.enter_hard(field)
	arcade.color_room(diorama)
	hud.show_stage_hint(&"HARD", {}, true)
	if veil != null:
		veil.postpone(HARD_GRACE)
	feedback.hard_started()

func _complete_stage() -> void:
	hud.clear_stage_hint()
	var next := session.wave_index+1
	player.enabled = false
	field.running = false
	bombs.fade_out_wave()
	diorama.tide.leave()
	diorama.projection_canvas.goals.leave()
	diorama.projection_canvas.wind.leave()
	if next == mode.stages.size():
		# awaiting_wave already freezes physics and the clock. Save immediately,
		# but keep the room and HUD drawing until the last flight really lands.
		course_cleared.emit(mode, session.elapsed, session.attempt_stars)
		hud.celebrate_last_pickup()
		player.avatar.celebrate()
		return
	player.hide()
	var stage := mode.stages[next]
	diorama.paint_stage(mode.card, stage, ASSEMBLY_DURATION)
	diorama.rebuild_installation(stage.installation,deg_to_rad(stage.start_angle_degrees),ASSEMBLY_DURATION,_start_next_stage.bind(stage),stage)

func _show_course_result() -> void:
	if session.awaiting_wave and not session.timed:
		session.finish(RunSession.EndReason.COURSE_COMPLETE)

func _start_next_stage(stage: CourseStage) -> void:
	active_stage = stage
	field.use_installation(DESIGN.describe_installation(diorama.installation))
	_reset_course_attempt()
	session.next_wave(stage.route())
	_settle_seats()
	session.start_stage_clock(stage.clock(), stage.keeps_clock)
	_hint_stage()

## The egg is heavy. There is no second jump until it lies in the nest.
func _carry_egg() -> void:
	if active_stage == null:
		return
	player.allow_air_jump = not session.carrying
	if session.carrying:
		player.air_jump_available = false
	player.avatar.carry_egg(session.carrying)

func _hint_once(key: StringName) -> void:
	if not hints_read.has(key):
		hud.show_stage_hint(key)

## The goal comes first, then the clock, then the disk.
func _hint_stage() -> void:
	if active_stage.goal != CourseStage.Goal.STARS:
		_hint_once(GOAL_HINTS[active_stage.goal])
	elif active_stage.ordered:
		_hint_once(&"ROUTE_HINT")
	var span := mode.clock_span(session.wave_index)
	if active_stage.keeps_clock and active_stage.time_limit > 0.0:
		hud.show_stage_hint(&"CLOCK_MORE", {"seconds": roundi(active_stage.time_limit)})
	elif not active_stage.keeps_clock and span > 1:
		_hint_once(&"CLOCK_LEVEL" if span == mode.stages.size() else &"CLOCK_STAGES")
	if active_stage.disk_depth >= LONG_WAY:
		_hint_once(&"DEPTH_HINT")

func _hint_direction_change() -> void:
	# Rotation eases through zero after the target direction changes. Warn
	# once, during actual braking, even when the stage speed is pulsing.
	if session.hard:
		return
	if arcade == null and (active_stage == null or active_stage.reverse_interval <= 0.0):
		return
	if field.angular_velocity * field.target_angular_velocity >= 0.0:
		return
	if absf(field.angular_velocity) <= field.acceleration * 0.95:
		_hint_once(&"TURN_HINT")

func current_tide() -> TidePattern:
	if arcade != null:
		return arcade.tide
	return active_stage.tide if active_stage != null else null

func tide_clock() -> float:
	return arcade.tide_time if arcade != null else field.motion_time

func _advance_tide(delta: float) -> bool:
	var view := diorama.tide
	if arcade != null:
		arcade.advance_tide(delta, field.arcade_rig.settled())
		if view.pattern != arcade.tide:
			view.open(arcade.tide)
			# One danger at a time.
			if arcade.tide != null:
				bombs.fade_out_wave()
	var tide := current_tide()
	if tide == null:
		return false
	var time := tide_clock()
	view.advance(time)
	if tide.warning_at(time) > 0.0:
		_hint_once(&"TIDE_HINT")
	return tide.depth_at(time) > 0.0 and player.bounds().end.y > tide.surface_at(time) + TIDE_TOLERANCE

func _physics_process(delta: float) -> void:
	if session.state!=RunSession.State.RUNNING:
		return
	if not session.timed and session.awaiting_wave:
		return
	session.keep_targets()
	_hint_direction_change()
	if timeline != null:
		timeline.advance(session.elapsed + delta, bombs)
	if arcade != null:
		arcade.move_goals(session, field.polygons, delta)
	var bomb := bombs.advance(delta, player.bounds(), session.targets, field.polygons)
	if bomb != null:
		_detonate(bomb)
		return
	if arcade == null:
		session.tick(delta)
	if session.state!=RunSession.State.RUNNING:
		return
	if not session.timed and session.has_countdown() and session.remaining<=0.0:
		session.finish(RunSession.EndReason.TIME)
		return
	if session.timed and field.motion_layout == null:
		var next_phase := director.rotation_phase(session.elapsed)
		if next_phase!=rotation_phase:
			rotation_phase = next_phase
			if arcade != null and arcade.advance_formation(rotation_phase, field.arcade_rig):
				arcade.color_room(diorama)
			field.set_rotation_target(director.rotation_target(rotation_phase))
	if player.position.y>DESIGN.WALL_CROP_Y+DESIGN.WALL_TEXTURE_SIZE.y+60.0:
		session.finish(RunSession.EndReason.FALL)
		return
	if field.touches_hazard(player.bounds()):
		session.finish(RunSession.EndReason.HAZARD)
		return
	if _advance_tide(delta):
		session.finish(RunSession.EndReason.FLOOD)
		return
	_advance_machines(delta)
	if crush.update(player,delta):
		session.finish(RunSession.EndReason.CRUSH)
		return
	_advance_targets(delta)
	if arcade != null:
		# Resolve lethal contact and final-tick pickups before crossing zero.
		session.tick(delta, true)
		if session.hard:
			arcade.advance_hard(delta, player, bombs)
	if veil != null:
		veil.advance(delta, session.hard)
		_show_hero()

## The toys that answer to the hero, and the wind.
func _advance_machines(delta: float) -> void:
	field.press(player.support if player.is_on_floor() else null, Vector2(player.position.x, player.bounds().end.y))
	if active_stage != null and active_stage.wind != null:
		player.wind = active_stage.wind.drift(field.motion_time)
		diorama.projection_canvas.wind.blow(player.wind, delta)

func _settle_seats() -> void:
	_move_seats()
	session.keep_targets()

## Stars that sit on a toy follow its shadow. Seat zero carries the nest.
func _move_seats() -> void:
	var stride := 2 if session.goal == CourseStage.Goal.EGGS else 1
	for number in field.seats:
		if number > 0:
			var index: int = (number - 1) * stride
			if index < session.targets.size():
				session.targets[index] = field.seats[number]
			continue
		if number == StarSeat.LAMP:
			diorama.projection_canvas.goals.lamp = field.seats[number]
			continue
		if number == 0 and session.goal == CourseStage.Goal.EGGS:
			for i in range(1, session.targets.size(), 2):
				session.targets[i] = field.seats[0]

func _advance_targets(delta: float) -> void:
	if timeline != null:
		timeline.collect_near(player.position, CourseStage.STAR_REACH, session)
		return
	if session.awaiting_wave:
		wave_delay -= delta
		if wave_delay<=0.0:
			var points := director.build_wave(session.wave_index+1,field.polygons,player.position,session.targets)
			session.next_wave(points)
			diorama.projection_canvas.queue_redraw()
	elif session.goal == CourseStage.Goal.BEAM:
		_move_seats()
		session.targets.fill(active_stage.beam_position(field.motion_time))
		session.stay_in_beam(delta, player.position.distance_to(session.targets[0]) < CourseStage.BEAM_RADIUS)
	else:
		if active_stage!=null and not active_stage.star_travel.is_empty():
			var stride := 2 if session.goal == CourseStage.Goal.EGGS else 1
			for i in mini(active_stage.star_travel.size(),active_stage.stars.size()):
				session.targets[i * stride] = active_stage.star_position(i,field.motion_time)
			diorama.projection_canvas.queue_redraw()
		_move_seats()
		var reach := CourseStage.reach(session.goal)
		for i in session.targets.size():
			if player.position.distance_to(session.targets[i]) < reach:
				if session.collect(i):
					diorama.projection_canvas.queue_redraw()
		_shade_targets(delta)

## Looks at one target per tick: they are few and toys are slow.
func _shade_targets(delta: float) -> void:
	if session.targets.is_empty():
		return
	var index := Engine.get_physics_frames() % session.targets.size()
	session.set_shaded(index, field.covers(session.targets[index], SHADE_MARGIN))
	session.fade_shades(delta)

func _draw() -> void:
	draw_rect(get_viewport_rect(),Color("141824"))
