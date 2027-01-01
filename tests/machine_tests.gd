extends SceneTree
## Parts that work as machines: programs, gears, conveyors, seesaws and wind.

const TICK := 1.0 / 60.0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if value:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)

func wait(ticks: int) -> void:
	for i in ticks:
		await physics_frame

func _run() -> void:
	_test_programs()
	_test_routes()
	_test_wind_rhythm()
	_test_wind_parts()
	_test_prism()
	_test_sway()
	await _test_belt()
	await _test_gear()
	await _test_seesaw()
	_test_steep_seesaws()
	_test_hen()
	await _test_buckets()
	await _test_small_boat()
	await _test_seat()
	await _test_restart_of_route()
	await _test_throw()
	await _test_wind()
	await _test_raft()
	await _test_trimming()
	await _test_scenery()
	await create_timer(0.3).timeout
	print("RESULT: ", failures, " failures")
	quit(1 if failures else 0)

func box(size: Vector3, center: Vector3) -> PrimitivePiece:
	var piece := PrimitivePiece.new()
	piece.dimensions = size
	piece.position = center
	return piece

func ramp_curve(points: Array[Vector2]) -> Curve:
	var curve := Curve.new()
	for point in points:
		curve.add_point(point, 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	return curve

## Opens a level with these toys. The hero stands still and the disk does not turn.
func open(toys: Array[Node3D], start: Vector2, prepare := Callable()) -> ChickenLevel:
	var installation := Node3D.new()
	for toy in toys:
		installation.add_child(toy)
		toy.owner = installation
		for child in toy.get_children():
			child.owner = installation
	var scene := PackedScene.new()
	scene.pack(installation)
	installation.free()
	var stage := CourseStage.new()
	stage.installation = scene
	stage.start = start
	stage.stars = PackedVector2Array([Vector2(500, 60), Vector2(520, 60)])
	stage.rotation_degrees_per_second = 0.0
	if prepare.is_valid():
		prepare.call(stage)
	var level := preload("res://scenes/main.tscn").instantiate() as ChickenLevel
	level.mode = RunMode.new()
	level.mode.card = preload("res://assets/catalog/spool.tres")
	level.mode.stages = [stage]
	root.add_child(level)
	return level

func close(level: ChickenLevel) -> void:
	paused = false
	level.queue_free()
	await process_frame

func _test_programs() -> void:
	var part := MovingPart.new()
	part.period = 4.0
	part.travel = Vector3(0, 2, 0)
	part.program = ramp_curve([Vector2(0, 0), Vector2(0.25, 1), Vector2(0.5, 1), Vector2(0.75, 0), Vector2(1, 0)])
	var rest := Transform3D.IDENTITY
	check(part.pose_at(rest, 0.0).origin.y == 0.0 and part.pose_at(rest, 1.5).origin.y == 2.0 and part.pose_at(rest, 1.9).origin.y == 2.0 and part.pose_at(rest, 3.5).origin.y == 0.0, "a program moves, holds and returns")
	part.travel = Vector3.ZERO
	part.axis = Vector3.BACK
	part.program = null
	part.turn_degrees = 60.0
	var before := part.pose_at(rest, 3.999).basis.get_rotation_quaternion()
	var after := part.pose_at(rest, 4.001).basis.get_rotation_quaternion()
	check(before.angle_to(after) < 0.01 and absf(before.get_angle() - deg_to_rad(60.0)) < 0.01, "a gear goes on from tooth to tooth without a jump")
	check(part.turns(), "a gear carries the feet along")
	part.axis = Vector3.UP
	check(not part.turns(), "a carousel turns away from the wall and moves its shadow as a whole")
	part.axis = Vector3.BACK
	part.arm = Vector3(0, 1, 0)
	check(part.pose_at(rest, 6.0).basis.is_equal_approx(Basis.IDENTITY) and part.pose_at(rest, 6.0).origin.is_equal_approx(Vector3(-1, 0, 0)), "a part on an arm stays upright")
	part.free()

func _test_routes() -> void:
	var part := MovingPart.new()
	part.period = 2.0
	part.route = PackedVector3Array([Vector3.ZERO, Vector3(4, 0, 0)])
	part.route_closed = false
	var rest := Transform3D.IDENTITY
	check(is_equal_approx(part.pose_at(rest, 0.5).origin.x, 1.0) and is_equal_approx(part.pose_at(rest, 1.5).origin.x, 3.0), "a crate goes at a constant speed")
	check(part.starts_over(1.99, 2.01) and not part.starts_over(1.0, 1.1), "an open route starts over at its end")
	part.route_closed = true
	check(is_equal_approx(part.pose_at(rest, 1.5).origin.x, 2.0) and not part.starts_over(1.99, 2.01), "a closed route comes back")
	part.route_stop = 0.5
	check(part.pose_at(rest, 0.4).origin.x == 0.0 and part.pose_at(rest, 0.99).origin.x > 3.9, "a stop holds the part before each leg")
	part.free()

func _test_wind_rhythm() -> void:
	var wind := WindPattern.new()
	wind.gust = 3.0
	wind.calm = 1.5
	check(wind.drift(1.0) == 0.0 and wind.drift(3.0) == wind.strength and wind.drift(7.5) == -wind.strength, "gusts take turns after a calm")
	var sum := 0.0
	var worst := 0.0
	for tick in 700:
		sum += wind.drift((tick + 0.5) * TICK) / wind.strength * TICK
		worst = maxf(worst, absf(sum - wind.blown((tick + 1) * TICK)))
	check(worst < 0.01, "the wings of a mill turn exactly with the wind (%.4f)" % worst)
	check(wind.heading(0.0) == 1.0 and wind.heading(5.4) == -1.0 and wind.drift(5.4) == 0.0, "the vane turns before the next gust")
	wind.alternates = false
	var loose := INF
	for tick in 90:
		loose = minf(loose, wind.heading(4.5 + tick * TICK))
	check(loose < 0.3 and wind.heading(4.5 + 1.45) == 1.0 and wind.heading(7.0) == 1.0, "a steady wind lets the vane go in the calm and takes it back before the gust (%.2f)" % loose)

func _test_wind_parts() -> void:
	var stage := CourseStage.new()
	stage.wind = WindPattern.new()
	stage.wind.calm = 1.0
	stage.wind.gust = 3.0
	stage.wind.alternates = false
	var wing := WindPart.new()
	wing.axis = Vector3.BACK
	wing.degrees_per_second = 40.0
	var rest := Transform3D(Basis.IDENTITY, Vector3(0, 2, 0))
	check(wing.pose_at(rest, 0.9, stage).is_equal_approx(rest), "wings rest in a calm")
	var before := wing.pose_at(rest, 2.0, stage).basis.get_euler().z
	var after := wing.pose_at(rest, 2.5, stage).basis.get_euler().z
	check(is_equal_approx(after - before, deg_to_rad(20.0)), "a full gust turns the wings evenly")
	wing.arm = Vector3(1, 0, 0)
	var basket := wing.pose_at(rest, 3.0, stage)
	check(basket.basis.is_equal_approx(Basis.IDENTITY) and basket.origin.y > 2.5, "a basket on a wing stays upright")
	wing.arm = Vector3.ZERO
	wing.degrees_per_second = 0.0
	wing.drive = Vector3(0.5, 0, 0)
	check(is_equal_approx(wing.pose_at(rest, 2.5, stage).origin.x - wing.pose_at(rest, 1.5, stage).origin.x, 0.5), "the wind rolls a bale along")
	wing.free()

func _test_prism() -> void:
	var piece := PrimitivePiece.new()
	piece.primitive = "prism"
	piece.outline = PackedVector2Array([Vector2(-1, 0), Vector2(1, 0), Vector2(0.5, 1.5), Vector2(-0.5, 1.5)])
	piece.dimensions = Vector3(1, 1, 0.6)
	var hull := LevelDesign.projected_polygon(_definition(piece), 0.0, 0.0)
	var bounds := LevelDesign.polygon_bounds(hull)
	check(hull.size() >= 4 and absf(bounds.size.x - 2.0 * LevelDesign.UNIT) < 12.0 and absf(bounds.size.y - 1.5 * LevelDesign.UNIT) < 12.0, "a prism casts the shadow of its outline")
	piece.free()

func _definition(piece: PrimitivePiece) -> Dictionary:
	var holder := Node3D.new()
	holder.add_child(piece)
	var value := piece.definition(holder)
	holder.remove_child(piece)
	holder.free()
	return value

func _test_sway() -> void:
	var stage := CourseStage.new()
	stage.sway_degrees = 20.0
	stage.sway_period = 10.0
	var angle := 0.0
	var widest := 0.0
	for tick in 600:
		angle += stage.rotation_at(tick * TICK) * TICK
		widest = maxf(widest, absf(angle))
	check(absf(rad_to_deg(angle)) < 0.5 and absf(rad_to_deg(widest) - 20.0) < 0.5, "the disk swings to both sides and comes back")

	stage.disk_travel = 0.1
	stage.disk_depth = 0.25
	stage.disk_period = 8.0
	check(stage.disk_offset_at(0.0) == Vector3.ZERO and stage.disk_offset_at(8.0).is_zero_approx(), "diagonal travel starts and ends at the preview pose")
	check(stage.disk_offset_at(6.0).is_equal_approx(-stage.disk_offset_at(2.0)), "travel reaches equally far to both sides")
	stage.disk_travel = 0.0
	stage.disk_depth = 0.9
	var middle := LevelDesign.project_world_point(LevelDesign.RIG_CENTER)
	var rim := LevelDesign.projected_disk_at(0.0, Vector3.ZERO)
	for tick in 17:
		var offset := stage.disk_offset_at(tick * 0.5)
		check(LevelDesign.project_world_point(LevelDesign.RIG_CENTER + offset).is_equal_approx(middle), "the middle of the shadow stays in place on the way to the lamp")
	var near := LevelDesign.polygon_bounds(LevelDesign.projected_disk_at(0.0, stage.disk_offset_at(2.0))).size.x
	var far := LevelDesign.polygon_bounds(LevelDesign.projected_disk_at(0.0, stage.disk_offset_at(6.0))).size.x
	var rest := LevelDesign.polygon_bounds(rim).size.x
	check(near > rest * 1.2 and far < rest * 0.87, "a long way to the lamp visibly changes the size of the shadow")

func _test_belt() -> void:
	var belt := box(Vector3(5, 0.5, 1), Vector3(0, 0.25, 0))
	belt.belt_speed = 1.0
	var level := open([belt], Vector2(200, 530))
	await wait(30)
	var from := level.player.position
	await wait(60)
	var way := level.player.position - from
	check(absf(way.x - LevelDesign.UNIT) < 8.0 and absf(way.y) < 1.0 and level.player.is_on_floor(), "a conveyor takes a standing hero along (%.0f)" % way.x)
	await close(level)

func _test_gear() -> void:
	var wheel := MovingPart.new()
	wheel.position = Vector3(0, 1.2, 0)
	wheel.axis = Vector3.BACK
	wheel.period = 12.0
	wheel.turn_degrees = -360.0
	const GRIP := 1.4
	wheel.grip = GRIP
	var rim := PrimitivePiece.new()
	rim.primitive = "cylinder"
	rim.radius = 1.0
	rim.depth = 0.8
	wheel.add_child(rim)
	var level := open([wheel], Vector2(270, 376))
	await wait(6)
	var from := level.player.position.x
	check(is_equal_approx(level.field.grip_for(level.player.support), GRIP), "the tread grip belongs to the rotating mesh")
	check(level.field.grip_for(level.field.base_body) == 1.0, "grip does not leak to the base")
	level.player.sliding = true
	level.player.surface_speed = 45.0
	await wait(18)
	var way := level.player.position.x - from
	check(level.player.is_on_floor() and way > 8.0 and way < 26.0, "the top of a wheel carries the hero with the surface (%.0f)" % way)
	await close(level)

## The hero rests up to 18 degrees. A seesaw that stops there would be a floor.
func _test_steep_seesaws() -> void:
	var gentle := PackedStringArray()
	var seesaws := 0
	for card in GameEntry.CATALOG.all_courses():
		for stage in (load(card.run_path) as RunMode).stages:
			var toys := stage.installation.instantiate()
			for part in toys.get_children():
				if part is BalancePart and part.tilt_degrees > 0.0:
					seesaws += 1
					if part.tilt_degrees < 21.0:
						gentle.append("%s/%s" % [stage.resource_path.get_file(), part.name])
			toys.free()
	check(seesaws > 0 and gentle.is_empty(), "the hero slides off every seesaw of the campaign that went down %s" % gentle)

## The neck turns in the chest and carries the head, so nothing comes apart.
func _test_hen() -> void:
	var stage: CourseStage = load("res://scenes/levels/peck.tres")
	var toys := stage.installation.instantiate()
	var chest := INF
	var nape := INF
	for tick in 80:
		var hulls := {}
		for part in toys.get_children():
			if part is MovingPart:
				var pose: Transform3D = part.pose_at(part.transform, tick * part.period / 80.0)
				for piece in part.get_children():
					if piece is PrimitivePiece and piece.primitive == "prism":
						var outline := PackedVector2Array()
						for point: Vector2 in piece.outline:
							var place: Vector3 = pose * piece.transform * Vector3(point.x, point.y, 0)
							outline.append(Vector2(place.x, place.y))
						hulls[piece.name] = outline
		chest = minf(chest, _shared_area(hulls[&"Neck"], hulls[&"Body"]))
		nape = minf(nape, _shared_area(hulls[&"Neck"], hulls[&"Skull"]))
	toys.free()
	check(chest > 0.25 and nape > 0.05, "the neck of the hen stays in her chest and under her head (%.2f, %.2f)" % [chest, nape])

func _shared_area(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var sum := 0.0
	for shape in Geometry2D.intersect_polygons(a, b):
		for i in shape.size():
			sum += shape[i].cross(shape[(i + 1) % shape.size()]) * 0.5
	return absf(sum)

func _plank() -> BalancePart:
	var plank := BalancePart.new()
	plank.name = "Plank"
	plank.position = Vector3(0, 1.1, 0)
	plank.axis = Vector3.BACK
	plank.tilt_degrees = 14.0
	plank.reach = 1.2
	plank.add_child(box(Vector3(3.6, 0.2, 0.8), Vector3.ZERO))
	return plank

func _test_seesaw() -> void:
	var level := open([_plank()], Vector2(380, 470))
	await wait(100)
	var track := level.field.part_motion._tracks[0]
	check(track.share > 0.75 and level.player.is_on_floor(), "the plank goes down on the side of the hero (%.2f)" % track.share)
	level.player.position = Vector2(150, 380)
	await wait(110)
	check(track.share < -0.75 and level.player.is_on_floor(), "and tips over to the other side (%.2f)" % track.share)
	level.player.position = Vector2(30, 585)
	await wait(150)
	check(absf(track.share) < 0.05, "an empty plank levels out")
	await close(level)

func _test_buckets() -> void:
	var toys: Array[Node3D] = []
	for i in 2:
		var bucket := BalancePart.new()
		bucket.name = "Bucket%d" % i
		bucket.position = Vector3(i * 2.4 - 1.2, 1.4, 0)
		bucket.sink = Vector3(0, -0.8, 0)
		bucket.partner = NodePath("../Bucket%d" % (1 - i))
		bucket.add_child(box(Vector3(1.0, 0.4, 0.8), Vector3.ZERO))
		toys.append(bucket)
	var level := open(toys, Vector2(161, 440))
	await wait(110)
	var tracks := level.field.part_motion._tracks
	check(tracks[0].share > 0.9 and tracks[1].share < -0.9 and tracks[1].current.origin.y > 2.1, "one bucket sinks and pulls the other one up")
	await close(level)

func _test_small_boat() -> void:
	var boat := BalancePart.new()
	boat.position = Vector3(0, 0.9, 0)
	boat.axis = Vector3.BACK
	boat.sink = Vector3(0, -0.5, 0)
	boat.swing_degrees = 5.0
	boat.period = 2.0
	boat.add_child(box(Vector3(1.4, 0.3, 0.8), Vector3.ZERO))
	var level := open([boat], Vector2(270, 480))
	var track := level.field.part_motion._tracks[0]
	var tilts: Array[float] = []
	for i in 4:
		await wait(30)
		tilts.append(rad_to_deg(track.current.basis.get_euler().z))
	check(tilts.max() > 4.0 and tilts.min() < -4.0, "a boat rocks all the time (%.1f to %.1f degrees)" % [tilts.min(), tilts.max()])
	check(track.share > 0.9 and absf(track.current.origin.y - 0.4) < 0.06 and level.player.is_on_floor(), "and sinks under the hero (%.2f)" % track.current.origin.y)
	await close(level)

func _test_seat() -> void:
	var lift := MovingPart.new()
	lift.position = Vector3(0, 0.5, 0)
	lift.travel = Vector3(0, 1, 0)
	lift.period = 4.0
	lift.add_child(box(Vector3(1, 0.4, 0.8), Vector3.ZERO))
	var seat := StarSeat.new()
	seat.number = 1
	seat.position = Vector3(0, 0.5, 0)
	lift.add_child(seat)
	var level := open([lift], Vector2(40, 585))
	var before := level.session.targets[0]
	await wait(58)
	var after := level.session.targets[0]
	check(absf(before.x - 270.0) < 2.0 and before.y - after.y > 70.0 and level.session.targets[1] == Vector2(520, 60), "a star rides on its toy and the others stay")
	level.player.position = after
	await wait(2)
	check(level.session.total_stars == 1, "the hero collects a riding star")
	await close(level)

func _test_restart_of_route() -> void:
	var crate := MovingPart.new()
	crate.position = Vector3(0, 0, 0)
	crate.period = 4.0
	crate.phase = 0.8
	crate.route = PackedVector3Array([Vector3(-1.5, 0, 0), Vector3(1.5, 0, 0)])
	crate.route_closed = false
	crate.add_child(box(Vector3(1, 0.5, 0.8), Vector3(0, 0.25, 0)))
	var level := open([crate], Vector2(360, 530))
	var farthest := 0.0
	var last := level.player.position.x
	for tick in 90:
		await physics_frame
		farthest = maxf(farthest, absf(level.player.position.x - last))
		last = level.player.position.x
	check(farthest < 4.0 and last > 360.0, "a crate that starts over leaves the hero behind")
	await close(level)

func _test_throw() -> void:
	var piston := MovingPart.new()
	piston.position = Vector3(0, 0.3, 0)
	piston.travel = Vector3(0, 1.2, 0)
	piston.period = 3.0
	piston.program = ramp_curve([Vector2(0, 0), Vector2(0.3, 0), Vector2(0.35, 1), Vector2(0.7, 1), Vector2(1, 0)])
	piston.add_child(box(Vector3(1.4, 0.6, 0.8), Vector3.ZERO))
	var level := open([piston], Vector2(270, 530))
	var highest := 600.0
	for tick in 100:
		await physics_frame
		highest = minf(highest, level.player.position.y)
	check(highest < 600.0 - 1.8 * LevelDesign.UNIT - 60.0, "a fast piston throws the hero up (%.0f)" % highest)
	await close(level)

func _test_wind() -> void:
	var windy := func(stage: CourseStage) -> void:
		stage.wind = WindPattern.new()
		stage.wind.calm = 0.3
		stage.wind.gust = 20.0
	var level := open([box(Vector3(0.4, 0.2, 0.4), Vector3(-2, 0.1, 0))], Vector2(200, 585), windy)
	await wait(60)
	check(absf(level.player.position.x - 200.0) < 1.0, "the wind does not move a standing hero")
	level.player.request_jump()
	await wait(50)
	check(level.player.position.x > 235.0, "the wind carries a flying hero (%.0f)" % level.player.position.x)
	await close(level)

func _test_raft() -> void:
	var tidal := func(stage: CourseStage) -> void:
		stage.tide = TidePattern.new()
		stage.tide.height = 100.0
		stage.tide.warning = 0.5
		stage.tide.calm = 1.5
	var raft := FloatPart.new()
	raft.swing_degrees = 0.0
	raft.add_child(box(Vector3(1.6, 0.3, 0.8), Vector3(0, 0.15, 0)))
	var stone := FloatPart.new()
	stone.position.x = 1.8
	stone.draught = 1.0
	stone.add_child(box(Vector3(0.6, 0.3, 0.6), Vector3(0, 0.15, 0)))
	var level := open([raft, stone], Vector2(270, 550), tidal)
	var sea := level.diorama.tide.sea
	await wait(40)
	check(level.player.position.y > 545.0 and not sea.visible, "the raft lies on the dry disk")
	await wait(150)
	var water := level.active_stage.tide.surface_at(level.field.motion_time)
	check(is_equal_approx(water, 500.0) and sea.visible, "the water covers the disk (%.0f)" % water)
	check(level.session.state == RunSession.State.RUNNING and level.player.bounds().end.y < water - 10.0, "the raft lifts the hero above the water (%.0f)" % level.player.bounds().end.y)
	check(LevelDesign.polygon_bounds(level.field.polygons[1]).position.y > water + 30.0, "a heavy crate stays below the water")
	await close(level)

func _test_trimming() -> void:
	var trim := box(Vector3(1, 1, 0.4), Vector3(0, 0.5, 0))
	trim.solid = false
	var level := open([trim], Vector2(270, 560))
	await wait(30)
	check(level.field.polygons[0].is_empty() and level.field.pieces.size() == 1, "a trimming has no body")
	check(level.player.position.y > 580.0, "the hero stands in front of a trimming")
	await close(level)

func _test_scenery() -> void:
	var rope := box(Vector3(1, 1, 0.4), Vector3(0, 0.5, 0))
	rope.scenery = true
	check(not rope.solid, "scenery is never solid")
	var level := open([rope], Vector2(270, 560))
	await wait(30)
	check(level.field.polygons[0].is_empty() and level.player.position.y > 580.0, "the hero passes in front of scenery")
	var shown := level.diorama.installation.get_child(0) as PrimitivePiece
	var key := level.diorama.key_light
	check(shown.layers & key.shadow_caster_mask == 0 and shown.layers & key.light_cull_mask != 0, "the lamp lights scenery, but its black shadow is gone")
	check(shown._pale_shadow != null and shown._pale_shadow.mesh == shown.mesh, "a pale shadow stands in for it")
	await close(level)
