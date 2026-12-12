class_name ArcadeOrder
extends RefCounted

## Separate streams keep the order of the scenery independent of pickup speed.
## This instance lives in GameEntry so a trip through the lobby retains the
## previous opener. Only indices are stored, never the level or its resources.
class Bag:
	var _rng := RandomNumberGenerator.new()
	var _indices: Array[int] = []
	var _cursor := 0
	var _last := -1
	var _opener := -1

	func _init(value: int) -> void:
		_rng.seed = value

	func begin(count: int) -> void:
		_indices.assign(range(count))
		_shuffle(_opener)
		_opener = _indices[0]

	func take() -> int:
		if _cursor == _indices.size():
			_shuffle(_last)
		_last = _indices[_cursor]
		_cursor += 1
		return _last

	func _shuffle(exclude: int) -> void:
		_cursor = 0
		for i in range(_indices.size() - 1, 0, -1):
			_swap(i, _rng.randi_range(0, i))
		if _indices.size() > 1 and _indices[0] == exclude:
			_swap(0, _rng.randi_range(1, _indices.size() - 1))

	func _swap(a: int, b: int) -> void:
		var temp := _indices[a]
		_indices[a] = _indices[b]
		_indices[b] = temp

var waves: Bag
var formations: Bag
var hard: Bag
var openings: Bag

func _init(sequence_seed: int = randi()) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sequence_seed
	waves = Bag.new(rng.randi())
	formations = Bag.new(rng.randi())
	hard = Bag.new(rng.randi())
	openings = Bag.new(rng.randi())

func begin(rules: ArcadeRules) -> void:
	waves.begin(rules.waves.size())
	formations.begin(rules.formations.size())
	hard.begin(rules.hard_formations.size())
	openings.begin(rules.openings.size())
