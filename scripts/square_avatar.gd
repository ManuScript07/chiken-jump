class_name SquareAvatar
extends Node2D

const QUARTER_TURN := PI / 2.0
const SPIN_SPEED := 8.0
const GROUND_TURN_SPEED := deg_to_rad(720.0)
const CONTACT_SPEED := 120.0
const TRAIL_INTERVAL := 0.035
const ENTRANCE_DURATION := 0.28
const ENTRANCE_DROP := 48.0
const ENTRANCE_START_SCALE := 0.48
const ENTRANCE_FADE_END := 0.52
const ENTRANCE_JUMP_BLEND := 0.08
const FACE_HALF := 16.0
const UPRIGHT_SPEED := 9.0
const EGG_HEAD_Y := -29.0
const EGG_RADIUS := 14.0
const FACE_QUAD := [Vector2(-1,-1) * FACE_HALF, Vector2(1,-1) * FACE_HALF, Vector2(1,1) * FACE_HALF, Vector2(-1,1) * FACE_HALF]
var _quad := PackedVector2Array(FACE_QUAD)
var face := Color("49dba1")
## The plain cube has none.
var character: CharacterMotion
var preview := false
var trail_item: WardrobeItem
var _facing := 1
var _moving := false
var _trail_count := 0
var spin := 0.0
var grounded := true
var _jumping := false
var _tipping := false
var landing_pulse := 0.0
var glint := 0.0
var glint_angle := 0.0
var marks := CubeContactMarks.new()
var egg: Sprite2D
var trail_clock := 0.0
var trail: Array[Dictionary] = []
var surface_offset := Vector2.ZERO
var _last_center := Vector2.ZERO
var _render_step := Vector2.ZERO
var ground_angle := 0.0
var resting_turns := 0
var finish_motion: Tween
var entrance_tween: Tween
## The ghost mode fades the hero with the trail and the marks.
var presence := 1.0:
	set(value):
		presence = value
		self_modulate.a = _opacity()
		if egg != null:
			egg.modulate.a = value
## An unseen hero leaves no trail. The marks of its feet stay, they are what
## the player follows.
var concealed := false:
	set(value):
		if value and not concealed:
			trail.clear()
		concealed = value
var entrance_progress := 1.0:
	set(value):
		entrance_progress = value
		self_modulate.a = _opacity()
		queue_redraw()

func _ready() -> void:
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/cube_face.gdshader")
	material = ink
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(marks)
	# The marks do not move with the hero, but they stay behind it.
	z_index = 1

## Only the picture changes. The body, the jump and the contact stay the same.
func wear(look: WardrobeItem, tail: WardrobeItem = null, landing: WardrobeItem = null) -> void:
	face = look.tint
	if look.sheet_path.is_empty():
		character = null
	elif character == null or character.sheet.resource_path != look.sheet_path:
		character = CharacterMotion.new(load(look.sheet_path), look.flaps)
	if trail_item != tail:
		trail.clear()
	trail_item = tail
	marks.landing_item = landing
	queue_redraw()

func carry_egg(carrying: bool) -> void:
	if not carrying and egg == null:
		return
	if egg == null:
		egg = Sprite2D.new()
		egg.texture = GameArt.EGG
		egg.region_enabled = true
		egg.region_rect = Rect2(0, 0, GameArt.TOKEN_CELL, GameArt.TOKEN_CELL)
		egg.scale = Vector2.ONE * EGG_RADIUS * GameArt.TOKEN_BOX / GameArt.TOKEN_CELL
		add_child(egg)
	egg.visible = carrying

func on_jump(in_air: bool) -> void:
	_jumping = true
	if character != null:
		character.jump(_facing, in_air, not preview)
	if entrance_progress < 1.0:
		_animate_entrance(minf(ENTRANCE_JUMP_BLEND, (1.0 - entrance_progress) * ENTRANCE_DURATION))
	var angle := 0.0 if in_air else ground_angle
	var contact := global_position + surface_offset + Vector2.DOWN.rotated(angle) * 15.0 * global_scale.y
	marks.play(contact, angle, CubeContactMarks.Kind.AIR_JUMP if in_air else CubeContactMarks.Kind.TAKEOFF, 1.0, global_scale)

func on_land(impact_speed: float) -> void:
	landing_pulse = smoothstep(90.0, 760.0, impact_speed)
	if character != null:
		character.land(landing_pulse)
	if landing_pulse > 0.15:
		var contact := global_position + surface_offset + Vector2.DOWN.rotated(ground_angle) * 15.0 * global_scale.y
		marks.play(contact, ground_angle, CubeContactMarks.Kind.LANDING, landing_pulse, global_scale)

func flash_pickup(offset: Vector2) -> void:
	var toward_star := (offset - surface_offset).rotated(-spin)
	glint_angle = snappedf(toward_star.angle() + PI * 0.5, QUARTER_TURN)
	glint = 1.0
	if character != null:
		character.cheer()
	queue_redraw()

func celebrate() -> void:
	if entrance_tween:
		entrance_tween.kill()
	entrance_progress = 1.0
	trail.clear()
	marks.clear()
	landing_pulse = 0.0
	finish_motion = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	finish_motion.tween_method(_finish_glint, 1.0, 0.0, 0.28)
	finish_motion.tween_property(self, "scale", Vector2.ONE * 1.12, 0.12)
	finish_motion.chain().tween_property(self, "scale", Vector2.ONE, 0.19)
	# A high final jump can put the cube directly behind the result time.
	finish_motion.chain().tween_property(self, "self_modulate:a", 0.0, 0.18)

func _finish_glint(value: float) -> void:
	glint = value
	if character != null:
		character.roll = -TAU * _facing * value
	queue_redraw()

func reset_pose() -> void:
	if finish_motion:
		finish_motion.kill()
	scale = Vector2.ONE
	if entrance_tween != null:
		entrance_tween.kill()
		entrance_tween = null
	entrance_progress = 1.0
	presence = 1.0
	concealed = false
	spin = 0.0
	if character != null:
		character.reset()
	surface_offset = Vector2.ZERO
	_render_step = Vector2.ZERO
	position = Vector2.ZERO
	_last_center = global_position
	ground_angle = 0.0
	resting_turns = 0
	grounded = true
	_tipping = false
	_jumping = false
	landing_pulse = 0.0
	trail_clock = 0.0
	_moving = false
	trail.clear()
	marks.clear()
	glint = 0.0
	queue_redraw()

func play_entrance() -> void:
	entrance_progress = 0.0
	_animate_entrance(ENTRANCE_DURATION)

func _animate_entrance(duration: float) -> void:
	if entrance_tween != null:
		entrance_tween.kill()
	entrance_tween = create_tween()
	entrance_tween.tween_property(self, "entrance_progress", 1.0, duration)

func _entrance_offset() -> Vector2:
	var fall := smoothstep(0.0, 1.0, entrance_progress)
	return Vector2.UP * ENTRANCE_DROP * (1.0 - fall)

func update_pose(delta: float, on_ground: bool, direction: int, moving: bool, contact: CubeSupport) -> void:
	var was_trailing := leaves_trail()
	var interpolate := not _jumping
	if direction != 0:
		_facing = direction
	if on_ground:
		_jumping = false
		_tipping = contact.flat_edge
		var target := Vector2(-contact.normal.y, contact.normal.x).angle()
		if grounded:
			# Crossing a seam can swap two different contact planes in one tick.
			ground_angle = move_toward(ground_angle, target, GROUND_TURN_SPEED * delta)
			surface_offset = surface_offset.move_toward(contact.offset, CONTACT_SPEED * delta)
		else:
			ground_angle = target
			surface_offset = contact.offset
			resting_turns = roundi((spin-ground_angle)/QUARTER_TURN)
		spin = ground_angle+float(resting_turns)*QUARTER_TURN
	else:
		# On release, unwinding a tilted pose faster than the body falls
		# would lift the sprite for a frame even though there was no jump.
		var travel_y := absf(global_position.y + surface_offset.y - _last_center.y)
		var recovery_speed := CONTACT_SPEED if _jumping else CONTACT_SPEED * 0.5
		surface_offset = surface_offset.move_toward(Vector2.ZERO, minf(recovery_speed * delta, travel_y * 0.5))
		if _jumping and (character != null or preview):
			spin = move_toward(spin, 0.0, UPRIGHT_SPEED * delta)
		elif _jumping:
			spin = wrapf(spin + SPIN_SPEED * direction * delta, -TAU, TAU)
		else:
			var turn := SPIN_SPEED * delta
			if _tipping:
				# Limit rotation by the actual drop so the bottom corner
				# cannot rise as the square settles onto its nearest face.
				var drop := global_position.y + surface_offset.y - _last_center.y
				turn = minf(turn, maxf(0.0, drop) / FACE_HALF)
			spin = move_toward(spin, snappedf(spin, QUARTER_TURN), turn)
	if egg != null and egg.visible:
		# It rides on the head and leans back against the motion.
		egg.position = surface_offset + Vector2(0, EGG_HEAD_Y)
		egg.rotation = lerp_angle(egg.rotation, clampf((_last_center.x - global_position.x) * 0.07, -0.32, 0.32), 0.2)
	var center := global_position + surface_offset
	if character != null:
		character.update(delta, on_ground, _facing, (center - _last_center) / (delta * global_scale.y))
	# Keep the same interpolation phase across a ledge. An intentional
	# jump still displays its first movement immediately.
	_render_step = center - _last_center if interpolate else Vector2.ZERO
	_last_center = center
	grounded = on_ground
	glint = move_toward(glint, 0.0, delta * 4.5)
	landing_pulse = move_toward(landing_pulse, 0.0, delta * 6.5)
	for ghost in trail:
		ghost.life -= delta
	while not trail.is_empty() and trail[0].life <= 0.0:
		trail.pop_front()
	trail_clock -= delta
	_moving = moving or (_jumping and not AvatarTrail.follows_steps(trail_item))
	var tracing := leaves_trail()
	# At touchdown the last sampled point can be more than a body width away.
	var close_strip := was_trailing and not tracing and not trail.is_empty() and AvatarTrail.is_strip(trail_item)
	if close_strip or (tracing and trail_clock <= 0.0):
		trail_clock = TRAIL_INTERVAL
		_trail_count += 1
		trail.append({"point": to_global(surface_offset + _entrance_offset()), "angle": _angle(), "life": AvatarTrail.lifetime(trail_item), "id": _trail_count})
	queue_redraw()

func _opacity() -> float:
	return presence * smoothstep(0.0, ENTRANCE_FADE_END, entrance_progress)

func leaves_trail() -> bool:
	return _moving and not concealed and entrance_progress >= ENTRANCE_FADE_END and (_jumping or AvatarTrail.follows_steps(trail_item))

func _angle() -> float:
	return spin if character == null else spin + character.tilt()

func display_contact(weight: float) -> void:
	# A transform takes effect in frame_pre_draw. A queued redraw would
	# miss the current frame and trail the interpolated shadow by a tick.
	position = _render_step * (weight - 1.0)

func _draw() -> void:
	AvatarTrail.draw(self)
	var growth := lerpf(ENTRANCE_START_SCALE, 1.0, ease(entrance_progress, 0.65))
	var center := surface_offset + _entrance_offset()
	if character != null:
		var foot := center + Vector2.UP.rotated(ground_angle) * character.lift()
		character.draw(self, Transform2D(ground_angle, character.shape() * growth, 0.0, foot).rotated_local(spin - ground_angle))
	else:
		_draw_cube(center, growth)
	draw_set_transform(Vector2.ZERO)

func _draw_cube(center: Vector2, growth: float) -> void:
	# Compress along the support normal, keeping the bottom face on the slope.
	var squash := landing_pulse * 0.16 if grounded else 0.0
	center += Vector2.DOWN.rotated(ground_angle) * 15.0 * squash
	var body := Transform2D(ground_angle, Vector2(1.0 + squash * 0.65, 1.0 - squash) * growth, 0.0, center)
	body = body.rotated_local(spin - ground_angle)
	draw_set_transform_matrix(body)
	draw_colored_polygon(_quad, face, _quad)
	if glint > 0.0:
		draw_set_transform_matrix(body.rotated_local(glint_angle))
		var highlight_x := lerpf(-7.0, 7.0, 1.0 - glint)
		var gold := Color("ffe6a3")
		gold.a = glint
		draw_line(Vector2(highlight_x - 4.0, -12), Vector2(highlight_x + 4.0, -12), gold, 3.5, true)
