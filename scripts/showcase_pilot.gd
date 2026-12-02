class_name ShowcasePilot
extends Node

const ROUTE := [&"BeigeCube", &"RedCrossbar", &"RoundedRoof", &"RedCrossbar"]
const SPIN_SPEED := 0.17

var field := ShadowField.new()
var player := SquarePlayer.new()
var beats := 0.0
var next_jump := 0.3
var route_index := 0
var platforms: Dictionary = {}
var next_route_advance := 0.0
var beats_per_phrase := 8

func mount(room: DiskDiorama) -> void:
	add_child(field)
	add_child(player)
	room.mount_gameplay(field, player, null)
	field.projection_changed.connect(room.set_pose)
	player.shadow_field = field
	player.allow_air_jump = true
	player.reset_to(LevelDesign.PLAYER_START)
	field.reset(room.rotor.rotation.y, 0.0)
	for i in field.pieces.size():
		platforms[StringName(field.pieces[i].id)] = i

func detach() -> void:
	field.running = false
	player.enabled = false
	player.hide()
	player.queue_free()
	field.queue_free()
	queue_free()

func _physics_process(_delta: float) -> void:
	var direction := 1.0 if floori(beats / beats_per_phrase) % 2 == 0 else -1.0
	field.set_rotation_target(SPIN_SPEED * direction)
	var target_index: int = platforms[ROUTE[route_index]]
	var goal := _landing_point(target_index)
	var dx := goal.x - player.position.x
	var player_foot := player.position.y + SquarePlayer.BODY_SIZE.y * 0.5
	var airborne := not player.is_on_floor()
	var on_target := player.support == field.platform_bodies[target_index]
	var resting_near := absf(dx) < 17.0 and absf(player_foot - goal.y) < 30.0
	if not airborne and (on_target or resting_near) and beats >= next_route_advance:
		route_index = (route_index + 1) % ROUTE.size()
		next_jump = maxf(next_jump, beats + 0.38)
		next_route_advance = beats + 0.65
		return

	var desired_x := dx - player.velocity.x * 0.13
	player.input_axis = clampf(desired_x / 27.0, -1.0, 1.0)
	if airborne:
		if player.air_jump_available and player.velocity.y > -225.0 and (goal.y < player_foot - 12.0 or absf(dx) > 82.0):
			player.request_jump()
	elif beats >= next_jump and not on_target:
		player.request_jump()
		next_jump = floorf(beats) + 1.3

func _landing_point(index: int) -> Vector2:
	var bounds := field.rectangles[index]
	var polygon := field.polygons[index]
	var best := Vector2(bounds.get_center().x, bounds.position.y)
	var best_cost := INF
	for fraction: float in [0.30, 0.50, 0.70]:
		var x := lerpf(bounds.position.x, bounds.end.x, fraction)
		var y := _top_at(polygon, x)
		if not is_finite(y):
			continue
		var occluded := false
		for i in field.polygons.size():
			if i != index:
				var top := _top_at(field.polygons[i], x)
				if top < y - 2.0:
					occluded = true
					break
		var cost := absf(x - player.position.x) + 140.0 * float(occluded)
		if cost < best_cost:
			best = Vector2(x, y)
			best_cost = cost
	return best

func _top_at(polygon: PackedVector2Array, x: float) -> float:
	var limit := INF
	for i in polygon.size() - 1:
		var start := polygon[i]
		var finish := polygon[i + 1]
		if x >= minf(start.x, finish.x) and x <= maxf(start.x, finish.x) and not is_equal_approx(start.x, finish.x):
			limit = minf(limit, lerpf(start.y, finish.y, inverse_lerp(start.x, finish.x, x)))
	return limit
