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
## A character stays upright. It leans in a jump and turns once in the second one.
const LEAN := 0.15
const LEAN_SPEED := 3.0
const FLIP_SPEED := 13.0
const FLIP_LANDING_SPEED := 34.0
const FRAME_BOX := Rect2(-24, -24, 48, 48)
const FLAP_TIME := 0.09
const EGG := preload("res://assets/goals/egg.svg")
const EGG_HEAD_Y := -28.0
const BLINK_EVERY := 2.7
const BLINK_TIME := 0.13
enum Frame { IDLE, BLINK, JUMP }
const FACE_QUAD := [Vector2(-1,-1) * FACE_HALF, Vector2(1,-1) * FACE_HALF, Vector2(1,1) * FACE_HALF, Vector2(-1,1) * FACE_HALF]
var _quad := PackedVector2Array(FACE_QUAD)
var face := Color("49dba1")
## Frames of a character. The plain cube has none.
var sheet: Texture2D
var flaps := false
var trail_item: WardrobeItem
var _facing := 1
var _flip := 0.0
var _life := 0.0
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
		modulate.a = value
## An unseen hero leaves no trail and no marks, whatever it wears.
var concealed := false:
	set(value):
		if value and not concealed:
			trail.clear()
			marks.clear()
		concealed = value
var entrance_progress := 1.0:
	set(value):
		entrance_progress = value
		self_modulate.a = smoothstep(0.0, ENTRANCE_FADE_END, value)
		queue_redraw()

func _ready() -> void:
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/cube_face.gdshader")
	material = ink
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(marks)
	marks.show_behind_parent = true

## Only the picture changes. The body, the jump and the contact stay the same.
func wear(look: WardrobeItem, tail: WardrobeItem = null, landing: WardrobeItem = null) -> void:
	face = look.tint
	sheet = load(look.sheet_path) if not look.sheet_path.is_empty() else null
	flaps = look.flaps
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
		egg.texture = EGG
		egg.scale = Vector2.ONE * GoalView.EGG_SIZE.y / EGG.get_height()
		add_child(egg)
	egg.visible = carrying

func on_jump(in_air: bool) -> void:
	_jumping = true
	if in_air and sheet != null:
		_flip = -TAU * _facing
	if entrance_progress < 1.0:
		_animate_entrance(minf(ENTRANCE_JUMP_BLEND, (1.0 - entrance_progress) * ENTRANCE_DURATION))
	if concealed:
		return
	var angle := 0.0 if in_air else ground_angle
	var contact := global_position + surface_offset + Vector2.DOWN.rotated(angle) * 15.0 * global_scale.y
	marks.play(contact, angle, CubeContactMarks.Kind.AIR_JUMP if in_air else CubeContactMarks.Kind.TAKEOFF, 1.0, global_scale)

func on_land(impact_speed: float) -> void:
	landing_pulse = smoothstep(90.0, 760.0, impact_speed)
	if landing_pulse > 0.15 and not concealed:
		var contact := global_position + surface_offset + Vector2.DOWN.rotated(ground_angle) * 15.0 * global_scale.y
		marks.play(contact, ground_angle, CubeContactMarks.Kind.LANDING, landing_pulse, global_scale)

func flash_pickup(offset: Vector2) -> void:
	var toward_star := (offset - surface_offset).rotated(-spin)
	glint_angle = snappedf(toward_star.angle() + PI * 0.5, QUARTER_TURN)
	glint = 1.0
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
	_flip = 0.0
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
	var interpolate := not _jumping
	_life += delta
	if direction != 0:
		_facing = direction
	_flip = move_toward(_flip, 0.0, (FLIP_LANDING_SPEED if on_ground else FLIP_SPEED) * delta)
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
		if _jumping and sheet != null:
			var rising := global_position.y + surface_offset.y < _last_center.y
			spin = move_toward(spin, (-LEAN if rising else LEAN) * _facing, LEAN_SPEED * delta)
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
	if _jumping and moving and not concealed and trail_clock <= 0.0 and entrance_progress >= ENTRANCE_FADE_END:
		trail_clock = TRAIL_INTERVAL
		_trail_count += 1
		trail.append({"point": global_position + surface_offset + _entrance_offset(), "angle": spin, "life": AvatarTrail.lifetime(trail_item), "id": _trail_count})
	queue_redraw()

func _frame() -> Frame:
	if _jumping and not grounded:
		return Frame.IDLE if flaps and fmod(_life, 2.0 * FLAP_TIME) > FLAP_TIME else Frame.JUMP
	return Frame.BLINK if fmod(_life, BLINK_EVERY) > BLINK_EVERY - BLINK_TIME else Frame.IDLE

func display_contact(weight: float) -> void:
	# A transform takes effect in frame_pre_draw. A queued redraw would
	# miss the current frame and trail the interpolated shadow by a tick.
	position = _render_step * (weight - 1.0)

func _draw() -> void:
	AvatarTrail.draw(self)
	# Compress along the support normal, keeping the bottom face on the slope.
	var squash := landing_pulse * 0.16 if grounded else 0.0
	var center := surface_offset + _entrance_offset() + Vector2.DOWN.rotated(ground_angle) * 15.0 * squash
	var growth := lerpf(ENTRANCE_START_SCALE, 1.0, ease(entrance_progress, 0.65))
	var body := Transform2D(ground_angle, Vector2(1.0 + squash * 0.65, 1.0 - squash) * growth, 0.0, center)
	body = body.rotated_local(spin + _flip - ground_angle)
	if sheet == null:
		draw_set_transform_matrix(body)
		draw_colored_polygon(_quad, face, _quad)
	else:
		draw_set_transform_matrix(body.scaled_local(Vector2(_facing, 1)))
		var side := sheet.get_height()
		draw_texture_rect_region(sheet, FRAME_BOX, Rect2(_frame() * side, 0, side, side))
	if glint > 0.0:
		draw_set_transform_matrix(body.rotated_local(glint_angle))
		var highlight_x := lerpf(-7.0, 7.0, 1.0 - glint)
		var gold := Color("ffe6a3")
		gold.a = glint
		draw_line(Vector2(highlight_x - 4.0,-12), Vector2(highlight_x + 4.0,-12), gold, 3.5, true)
	draw_set_transform(Vector2.ZERO)
