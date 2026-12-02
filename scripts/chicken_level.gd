class_name ChickenLevel
extends Node2D

const DESIGN = preload("res://scripts/level_design.gd")
const WAVE_DELAY := 0.6
const ASSEMBLY_DURATION := 1.0
const COURSE_STAGES: Array[CourseStage] = [
	preload("res://scenes/levels/steps.tres"),
	preload("res://scenes/levels/bridge.tres"),
	preload("res://scenes/levels/tower.tres"),
]
enum Mode { ARCADE, COURSE }
var start_in_lobby := false
var mode := Mode.ARCADE
var selected_mode := Mode.ARCADE
var record: ArcadeRecord
var active_stage: CourseStage
@onready var field: ShadowField = $ShadowField
@onready var player: SquarePlayer = $Player
@onready var diorama: DiskDiorama = $Diorama
@onready var hud: GameHud = $HUD
var session := RunSession.new()
var director := WaveDirector.new()
var crush := CrushDetector.new()
var wave_delay := 0.0
var rotation_phase := -1
var feedback: GameFeedback

func _ready() -> void:
	# Observe the result of this tick's movement and collider updates.
	process_physics_priority = 100
	feedback = GameFeedback.new()
	add_child(feedback)
	player.shadow_field = field
	diorama.mount_gameplay(field,player,session)
	field.projection_changed.connect(diorama.set_pose)
	hud.has_lobby = start_in_lobby
	hud.bind(session)
	hud.action_pressed.connect(feedback.button_pressed)
	player.landed.connect(feedback.on_land)
	session.star_collected.connect(feedback.star_collected)
	session.star_collected.connect(_fly_to_score)
	hud.jump_pressed.connect(_jump)
	hud.pause_pressed.connect(session.pause)
	hud.resume_pressed.connect(session.resume)
	hud.restart_pressed.connect(restart)
	session.state_changed.connect(_on_state_changed)
	session.star_collected.connect(diorama.projection_canvas.add_pickup)
	session.wave_completed.connect(_on_wave_completed)
	if start_in_lobby:
		record = ArcadeRecord.new()
		hud.mode_changed.connect(_select_mode)
		hud.play_pressed.connect(_launch_mode)
		hud.lobby_pressed.connect(open_lobby)
		session.star_collected.connect(_register_score)
		open_lobby()
	else:
		restart()

func open_lobby() -> void:
	selected_mode = mode
	_show_course(null)
	_reset_attempt(DESIGN.PLAYER_START,0.0,deg_to_rad(11.0))
	player.hide()
	session.open_lobby()
	_refresh_lobby()

func _select_mode(direction: int) -> void:
	selected_mode = posmod(selected_mode+direction,Mode.size()) as Mode
	_refresh_lobby()

func _refresh_lobby() -> void:
	hud.menu.show_lobby(selected_mode==Mode.COURSE,record.best)

func _launch_mode() -> void:
	mode = selected_mode
	restart()

func _fly_to_score(_index: int, point: Vector2) -> void:
	player.avatar.flash_pickup(point - player.position)
	var pixel := diorama.camera.unproject_position(DESIGN.canvas_to_wall(point))
	var local := pixel / Vector2(diorama.scene_viewport.size) * diorama.scene_container.size
	hud.launch_star(hud.get_global_transform().affine_inverse() * (diorama.scene_container.get_global_transform() * local))

func _register_score(_index: int, _point: Vector2) -> void:
	if mode==Mode.ARCADE:
		record.register(session.total_stars)

func restart() -> void:
	get_tree().paused = false
	if mode==Mode.COURSE:
		_show_course(COURSE_STAGES[0],true)
		_reset_course_attempt()
		session.start(active_stage.stars,false)
		session.start_stage_clock(active_stage.time_limit)
		return
	_show_course(null)
	rotation_phase = 0
	_reset_attempt(DESIGN.PLAYER_START,0.0,director.rotation_target(0))
	session.start(director.build_wave(0,field.polygons,player.position,PackedVector2Array()))

func _show_course(stage: CourseStage, force: bool = false) -> void:
	if stage==active_stage and not force:
		return
	active_stage = stage
	diorama.show_installation(stage.installation if stage!=null else DESIGN.INSTALLATION_SCENE)
	field.use_installation(DESIGN.describe_installation(diorama.installation))

func _reset_attempt(start: Vector2, angle: float, speed: float) -> void:
	wave_delay = 0.0
	crush.reset()
	field.course = active_stage
	field.reset(angle,speed)
	player.allow_air_jump = active_stage!=null
	player.reset_to(start)
	player.show()
	diorama.projection_canvas.clear_effects()
	hud.clear_star_flights()

func _reset_course_attempt() -> void:
	_reset_attempt(active_stage.start,deg_to_rad(active_stage.start_angle_degrees),deg_to_rad(active_stage.rotation_degrees_per_second))

func _jump() -> void:
	if session.state==RunSession.State.RUNNING and (session.timed or not session.awaiting_wave):
		player.request_jump()

func _on_state_changed(state: int) -> void:
	player.input_axis = 0.0
	player.jump_buffer = 0.0
	player.jump_pending = false
	var stopped := state!=RunSession.State.RUNNING
	diorama.projection_canvas.queue_redraw()
	var lobby := state == RunSession.State.LOBBY
	field.process_mode = Node.PROCESS_MODE_ALWAYS if lobby else Node.PROCESS_MODE_INHERIT
	diorama.floor_reflection.process_mode = field.process_mode
	diorama.disk_reflection.process_mode = field.process_mode
	if lobby:
		diorama.camera.position.y = DiskDiorama.CAMERA_REST_Y
	diorama.set_simulation_paused(stopped and not lobby)
	get_tree().paused = stopped

func _on_wave_completed(_index: int) -> void:
	if not session.timed:
		_complete_stage()
		return
	wave_delay = WAVE_DELAY

func _complete_stage() -> void:
	var next := session.wave_index+1
	player.enabled = false
	player.hide()
	field.running = false
	if next==COURSE_STAGES.size():
		session.finish(RunSession.EndReason.COURSE_COMPLETE)
		return
	var stage := COURSE_STAGES[next]
	diorama.rebuild_installation(stage.installation,deg_to_rad(stage.start_angle_degrees),ASSEMBLY_DURATION,_start_next_stage.bind(stage))

func _start_next_stage(stage: CourseStage) -> void:
	active_stage = stage
	field.use_installation(DESIGN.describe_installation(diorama.installation))
	_reset_course_attempt()
	session.next_wave(stage.stars)
	session.start_stage_clock(stage.time_limit)

func _fail_attempt(reason: RunSession.EndReason) -> void:
	if session.timed:
		session.finish(reason)
	else:
		_reset_course_attempt()
		session.retry_stage(active_stage.stars)
		session.start_stage_clock(active_stage.time_limit)

func _physics_process(delta: float) -> void:
	if session.state!=RunSession.State.RUNNING:
		return
	if not session.timed and session.awaiting_wave:
		return
	session.tick(delta)
	if session.state!=RunSession.State.RUNNING:
		return
	if not session.timed and session.has_countdown() and session.remaining<=0.0:
		_fail_attempt(RunSession.EndReason.TIME)
		return
	if session.timed:
		var next_phase := director.rotation_phase(session.elapsed)
		if next_phase!=rotation_phase:
			rotation_phase = next_phase
			field.set_rotation_target(director.rotation_target(rotation_phase))
	var keyboard_axis := int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	player.input_axis = clampf(keyboard_axis+hud.horizontal_input(),-1.0,1.0)
	if player.position.y>DESIGN.WALL_CROP_Y+DESIGN.WALL_TEXTURE_SIZE.y+60.0:
		_fail_attempt(RunSession.EndReason.FALL)
		return
	if field.touches_hazard(player.bounds()):
		_fail_attempt(RunSession.EndReason.HAZARD)
		return
	if crush.update(player,delta):
		_fail_attempt(RunSession.EndReason.CRUSH)
		return
	if session.awaiting_wave:
		wave_delay -= delta
		if wave_delay<=0.0:
			var points := director.build_wave(session.wave_index+1,field.polygons,player.position,session.targets)
			session.next_wave(points)
			diorama.projection_canvas.queue_redraw()
	else:
		if active_stage!=null and not active_stage.star_travel.is_empty():
			for i in mini(active_stage.star_travel.size(),session.targets.size()):
				session.targets[i] = active_stage.star_position(i,field.motion_time)
			diorama.projection_canvas.queue_redraw()
		for i in session.targets.size():
			if player.position.distance_to(session.targets[i])<26.0:
				if session.collect(i):
					diorama.projection_canvas.queue_redraw()

func _draw() -> void:
	draw_rect(get_viewport_rect(),Color("141824"))
