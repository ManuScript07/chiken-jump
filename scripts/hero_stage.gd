class_name HeroStage
extends Node2D
## The player's hero hops on a shadow shelf. The same avatar as in a run draws
## the look, the trail and the landing, so a fitting shows the real thing.

const GRAVITY := 1500.0
const JUMP := 440.0
const REST := 0.34
const HALF := 15.0
const LEDGE := Vector2(76, 13)
## The hero is drawn this much larger than in a run.
const ZOOM := 3.0

## Half the way between two hops. Zero keeps the hero in place.
var travel := 0.0
var jump_speed := JUMP
var avatar := SquareAvatar.new()
var _contact := CubeSupport.new()
var _speed := Vector2.ZERO
var _rest := REST
var _air := false
var _second := false
var _hops := 0
var _side := 1

func _ready() -> void:
	add_child(avatar)

func dress(look: WardrobeItem, trail: WardrobeItem, landing: WardrobeItem) -> void:
	avatar.wear(look, trail, landing)

## Start over, for example with another item or on another page.
func restart(first_rest := REST) -> void:
	avatar.reset_pose()
	avatar.position = Vector2(-travel, 0)
	_speed = Vector2.ZERO
	_rest = first_rest
	_air = false
	_hops = 0
	_side = 1
	queue_redraw()

## Confetti for a new thing, whichever landing the hero wears.
func cheer() -> void:
	for i in 2:
		var burst := CubeContactMarks.new()
		burst.landing_item = PlayerOptions.WARDROBE.pick(WardrobeItem.Kind.LANDING, "confetti")
		add_child(burst)
		burst.play(global_position + Vector2(0, -8 * i) * global_scale, 0.0, CubeContactMarks.Kind.LANDING, 1.0, global_scale * (1.0 + 0.7 * i))
		get_tree().create_timer(burst.duration() + 0.1).timeout.connect(burst.queue_free)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	# A slow frame must not carry the hero through the shelf.
	var step := minf(delta, 1.0 / 30.0)
	if _air:
		_speed.y += GRAVITY * step
		avatar.position += _speed * step
		if _second and _speed.y > -60.0:
			_second = false
			_speed.y = -jump_speed * 0.86
			avatar.on_jump(true)
		elif avatar.position.y >= 0.0 and _speed.y > 0.0:
			avatar.position = Vector2(travel * _side if travel > 0.0 else 0.0, 0.0)
			var impact := _speed.y
			_speed = Vector2.ZERO
			_air = false
			_rest = REST
			if travel > 0.0:
				_side = -_side
			avatar.on_land(impact)
	else:
		_rest -= step
		if _rest <= 0.0:
			_jump()
	avatar.update_pose(step, not _air, _side, _air, _contact)

func _jump() -> void:
	_hops += 1
	_air = true
	# Every third hop is a double one, as in the trials.
	_second = _hops % 3 == 0 or travel > 0.0
	_speed.y = -jump_speed
	if travel > 0.0:
		var rise := (jump_speed - 60.0) / GRAVITY
		var top := jump_speed * rise - 0.5 * GRAVITY * rise * rise
		var second := jump_speed * 0.86
		var fall := (second + sqrt(second * second + 2.0 * GRAVITY * top)) / GRAVITY
		_speed.x = 2.0 * travel * _side / (rise + fall)
	avatar.on_jump(false)

func _draw() -> void:
	var width := LEDGE.x + 2.0 * travel
	var box := StyleBoxFlat.new()
	box.bg_color = GameArt.PALETTE.letter_outline
	box.set_corner_radius_all(3)
	box.corner_detail = 6
	draw_style_box(box, Rect2(-width * 0.5, HALF, width, LEDGE.y))
