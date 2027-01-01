class_name SquarePlayer
extends CharacterBody2D

signal jumped(in_air: bool)
signal landed(impact_speed: float)
signal thrown

const SPEED := 230.0
const ACCELERATION := 1900.0
const GRAVITY := 1900.0
const JUMP_SPEED := 685.0
const BODY_SIZE := Vector2(30.0,30.0)
const STATIC_FRICTION := 0.32492 # tan(18 degrees): rest on a gentle surface.
const KINETIC_FRICTION := 0.21256 # tan(12 degrees): a moving cube keeps sliding.
const SLIDE_MAX_SPEED := 500.0
const LEDGE_SLIP_SPEED := 60.0
const TIP_SPEED := 42.0
const STOP_SPEED := 8.0
const COYOTE_TIME := 0.08
## A support that rises faster and stops throws the hero up.
const THROW_SPEED := 460.0
const THROW_LIMIT := 880.0

var avatar: SquareAvatar
var input_axis := 0.0
var read_axis: Callable
var facing := 1
var jump_pending := false
var jump_buffer := 0.0
var coyote_time := 0.0
var enabled := true
var _contact := CubeSupport.new()
var support: Object:
	get: return _contact.body
var shadow_field: ShadowField
var surface_normal: Vector2:
	get: return _contact.normal
var sliding := false
var reset_pending := true
var surface_speed := 0.0
## The speed that the wind gives to a flying hero.
var wind := 0.0
var _lift := 0.0
var allow_air_jump := false
var air_jump_available := false

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 6.0
	floor_max_angle = deg_to_rad(75.0)
	floor_stop_on_slope = false
	var shape_node := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = BODY_SIZE
	shape_node.shape = shape
	add_child(shape_node)
	avatar = SquareAvatar.new()
	add_child(avatar)
	jumped.connect(avatar.on_jump)
	landed.connect(avatar.on_land)
	thrown.connect(avatar.on_jump.bind(false))

func request_jump() -> void:
	if enabled:
		jump_pending = true
		jump_buffer = 0.12

func reset_to(start: Vector2) -> void:
	# Let the physics server register the new course before testing contacts.
	set_physics_process(false)
	set_physics_process.call_deferred(true)
	position = start
	velocity = Vector2.ZERO
	_contact.clear()
	sliding = false
	reset_pending = true
	surface_speed = 0.0
	jump_pending = false
	jump_buffer = 0.0
	coyote_time = 0.0
	air_jump_available = false
	_lift = 0.0
	input_axis = 0.0
	facing = 1
	enabled = true
	if avatar != null:
		avatar.reset_pose()

func bounds() -> Rect2:
	return Rect2(position-BODY_SIZE*0.5,BODY_SIZE)

## Two steep sides that are closer at the bottom hold the hero between them.
func _hangs_in_a_notch() -> bool:
	var left := false
	var right := false
	for i in get_slide_collision_count():
		var side := get_slide_collision(i).get_normal()
		if CrushDetector.carries(side):
			left = left or side.x > 0.0
			right = right or side.x < 0.0
	return left and right

func _surface_velocity(delta: float, normal: Vector2) -> Vector2:
	var tangent := Vector2(-normal.y,normal.x)
	var speed := surface_speed
	var gravity_along := Vector2.DOWN.dot(tangent)*GRAVITY
	var normal_force := maxf(0.0,normal.dot(Vector2.UP))*GRAVITY
	if absf(input_axis)>0.1:
		sliding = false
		speed = move_toward(speed,input_axis*SPEED,ACCELERATION*delta)
		# Tipping over a corner changes the pose, not the floor gradient.
		if not _contact.flat_edge:
			speed += gravity_along*delta
	elif _contact.flat_edge:
		# Brake normally. Only help a stranded box clear its last half-width
		# while the center of mass is actually beyond a supporting edge.
		sliding = _contact.overhanging and support != null
		var drift := signf(gravity_along) * TIP_SPEED if sliding else 0.0
		var rate := absf(gravity_along) if sliding and absf(speed) < TIP_SPEED else ACCELERATION
		speed = move_toward(speed, drift, rate * delta)
	elif _contact.overhanging:
		sliding = true
		if _contact.floor_axis.is_equal_approx(Vector2.UP):
			# A curved support can briefly report a horizontal facet.
			speed = move_toward(speed, signf(gravity_along) * LEDGE_SLIP_SPEED, absf(gravity_along) * delta)
		else:
			speed += gravity_along * delta
	else:
		# A tread catches the feet again when a new tooth rolls underneath.
		# Only brake relative motion. Carry, tipping and takeoff stay separate.
		var grip := shadow_field.grip_for(support) if shadow_field != null else 1.0
		var can_rest := absf(gravity_along) <= STATIC_FRICTION * normal_force * grip
		if can_rest and (not sliding or grip > 1.0):
			sliding = false
			speed = move_toward(speed,0.0,ACCELERATION*delta)
		elif can_rest and absf(speed)<STOP_SPEED:
			speed = 0.0
			sliding = false
		else:
			sliding = true
			speed += gravity_along*delta
			speed = move_toward(speed,0.0,KINETIC_FRICTION * grip * normal_force * delta)
	speed = clampf(speed,-SLIDE_MAX_SPEED,SLIDE_MAX_SPEED)
	surface_speed = speed
	if sliding and absf(speed)>STOP_SPEED:
		facing = 1 if speed>0.0 else -1
	# The fixed box and the tilted face can touch different facets on an arc.
	# Press into the physical floor so the contact force cannot push us uphill.
	var axis := _contact.floor_axis
	return Vector2(-axis.y, axis.x) * speed + axis * Vector2.DOWN.dot(axis) * GRAVITY * delta

func _physics_process(delta: float) -> void:
	if not enabled:
		return
	# The display interpolation must not affect takeoff or landing marks.
	avatar.position = Vector2.ZERO
	# Sample the held direction on the same physics tick as the jump edge.
	if read_axis.is_valid():
		input_axis = read_axis.call()
	var grounded_before := is_on_floor() and not reset_pending
	var lift := 0.0
	if grounded_before and is_instance_valid(support) and shadow_field!=null:
		var carried := shadow_field.motion_for(support, bounds())
		position += carried
		lift = -carried.y / delta
	var flung := _lift > THROW_SPEED and lift < _lift * 0.4
	if absf(input_axis)>0.1:
		facing = 1 if input_axis>0 else -1
	if grounded_before:
		velocity = _surface_velocity(delta,surface_normal)
	else:
		sliding = false
		velocity.x = move_toward(velocity.x,input_axis*SPEED+wind,ACCELERATION*delta)
		velocity.y += GRAVITY*delta
	jump_buffer = maxf(0.0,jump_buffer-delta)
	coyote_time = COYOTE_TIME if grounded_before else maxf(0.0,coyote_time-delta)
	if allow_air_jump and not grounded_before:
		coyote_time = 0.0
	var taking_off := jump_buffer > 0.0 and (coyote_time > 0.0 or air_jump_available)
	if taking_off:
		if coyote_time<=0.0:
			air_jump_available = false
		jumped.emit(coyote_time <= 0.0)
		velocity.y = -JUMP_SPEED
		jump_buffer = 0.0
		coyote_time = 0.0
		sliding = false
	elif flung:
		velocity.y = -minf(_lift, THROW_LIMIT)
		coyote_time = 0.0
		sliding = false
		thrown.emit()
	# A hero that jumps from a fast piston keeps the speed of its own jump.
	_lift = 0.0 if flung or taking_off else lift
	jump_pending = false
	var incoming_velocity := velocity
	move_and_slide()
	# Uphill motion disables automatic floor snapping. Follow the next
	# facet within the existing snap distance unless the player jumped.
	if grounded_before and not taking_off and not flung and not is_on_floor() and velocity.y < 0.0:
		apply_floor_snap()
		if not is_on_floor():
			velocity.y = 0.0
	if not is_on_floor() and velocity.y > 0.0 and _hangs_in_a_notch():
		# No side is a floor, but the hero stands. It may jump out of there.
		velocity.y = 0.0
		coyote_time = COYOTE_TIME
		air_jump_available = allow_air_jump
	var touched_down := is_on_floor() and not grounded_before and not reset_pending
	reset_pending = false
	_contact.resolve(self, shadow_field, bounds())
	if is_on_floor():
		air_jump_available = allow_air_jump
	if is_on_floor() and not grounded_before:
		var tangent := Vector2(-_contact.floor_axis.y, _contact.floor_axis.x)
		surface_speed = velocity.dot(tangent)
	# A steep arc can count as both floor and wall. A contact behind
	# the player must not cancel speed while sliding away from it.
	elif is_on_wall() and get_wall_normal().x * surface_speed < 0.0:
		surface_speed = 0.0
	avatar.update_pose(delta, is_on_floor(), facing, velocity.length_squared() > 100.0, _contact)
	if touched_down:
		landed.emit(maxf(0.0, -incoming_velocity.dot(surface_normal)))
