class_name TimedLayoutPlayback
extends RefCounted

class Star:
	var id: int
	var position: Vector2
	var age: float
	var phase: StarPhase

	func opacity() -> float:
		return 1.0 if phase == null else phase.opacity_at(age)

	func is_collectible() -> bool:
		return phase == null or phase.is_collectible(age)

class SpawnSlot:
	var marker: TimedSpawn
	var next_cycle: float
	var due: float
	var started_at: float
	var star: Star
	var bomb: WallBomb

var stars: Array[Star] = []
var rotation_speed := 0.0
var offset := Vector3.ZERO

var _slots: Array[SpawnSlot] = []
var _platform_keys: Array[TimedPlatformKey] = []
var _platform_return_time: float
var _repeat: float
var _next_star_id := 0
var _random := RandomNumberGenerator.new()

func _init(layout: TimedLayout) -> void:
	_repeat = layout.repeat_spawns_every
	_platform_return_time = layout.platform_return_time
	for node in layout.get_children():
		if node is TimedSpawn:
			var slot := SpawnSlot.new()
			slot.marker = node
			slot.next_cycle = node.spawn_time
			_schedule(slot)
			_slots.append(slot)
	for key in layout.platform_keys:
		if key != null:
			_platform_keys.append(key)
	_platform_keys.sort_custom(func(a: TimedPlatformKey, b: TimedPlatformKey) -> bool: return a.time < b.time)

func has_platform_keys() -> bool:
	return not _platform_keys.is_empty()

func sample_platform(elapsed: float) -> void:
	var left := _platform_keys[0]
	var right := left
	if _platform_return_time > 0.0:
		var last := _platform_keys.back() as TimedPlatformKey
		elapsed = fposmod(elapsed, last.time + _platform_return_time)
		if elapsed > last.time:
			_set_motion(last, left, (elapsed - last.time) / _platform_return_time)
			return
	for key in _platform_keys:
		right = key
		if elapsed < key.time:
			break
		left = key
	var weight := clampf(inverse_lerp(left.time, right.time, elapsed), 0.0, 1.0) if right.time > left.time else 0.0
	_set_motion(left, right, weight)

func _set_motion(left: TimedPlatformKey, right: TimedPlatformKey, weight: float) -> void:
	rotation_speed = deg_to_rad(lerpf(left.rotation_speed_degrees, right.rotation_speed_degrees, weight))
	offset = left.offset.lerp(right.offset, weight)

func advance(elapsed: float, bombs: BombField) -> void:
	for slot in _slots:
		if slot.star != null:
			var age := elapsed - slot.started_at
			if slot.marker.lifetime > 0.0 and age >= slot.marker.lifetime:
				_remove_star(slot)
			else:
				slot.star.age = age
				slot.star.position = slot.marker.point_at(age)
		if elapsed < slot.due:
			continue
		if slot.star == null and not is_instance_valid(slot.bomb):
			_spawn(slot, elapsed, bombs)
		if _repeat > 0.0:
			slot.next_cycle += _repeat
			_schedule(slot)
		else:
			slot.due = INF

func collect_near(player: Vector2, radius: float, session: RunSession) -> void:
	for slot in _slots:
		var star := slot.star
		if star != null and star.position.distance_squared_to(player) < radius * radius and star.is_collectible():
			if session.collect_scheduled_star(star.id, star.position):
				_remove_star(slot)

func _schedule(slot: SpawnSlot) -> void:
	var spread := minf(slot.marker.random_delay, _repeat) if _repeat > 0.0 else slot.marker.random_delay
	slot.due = slot.next_cycle + _random.randf_range(0.0, spread)

func _spawn(slot: SpawnSlot, elapsed: float, bombs: BombField) -> void:
	slot.started_at = elapsed
	if slot.marker.kind == TimedSpawn.Kind.BOMB:
		slot.bomb = bombs.spawn_from_marker(slot.marker)
		return
	var star := Star.new()
	star.id = _next_star_id
	_next_star_id += 1
	star.age = 0.0
	star.position = slot.marker.point_at(0.0)
	star.phase = slot.marker.star_phase
	slot.star = star
	stars.append(star)

func _remove_star(slot: SpawnSlot) -> void:
	stars.erase(slot.star)
	slot.star = null
