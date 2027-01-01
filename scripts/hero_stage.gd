class_name HeroStage
extends Node2D
## The player's hero hops above its soft shadow. The same avatar as in a run
## draws the look, the trail and the landing, so a fitting shows the real thing.

const GRAVITY := 1500.0
const JUMP := 440.0
const REST := 0.34
const HALF := 15.0
## The hero is drawn this much larger than in a run.
const ZOOM := 3.0
const SPOT := preload("res://assets/soft_spot.tres")
const SHADOW := Vector2(46, 9)
const SHADOW_OPACITY := 0.42
## The shadow fades and narrows while the hero is this high.
const SHADOW_REACH := 90.0

## Half the way between two hops. Zero keeps the hero in place.
var travel := 0.0
var jump_speed := JUMP
var rest_time := REST
var avatar := SquareAvatar.new()
var _outfit: Array[WardrobeItem] = []
## What the random items of the outfit can turn into.
var _choices: Dictionary[int, Array] = {}
var _random := RandomOutfit.new()
var _contact := CubeSupport.new()
var _speed := Vector2.ZERO
var _rest := REST
var _air := false
var _hops := 0
var _side := 1
var _portrait_loader := CourseLoader.new()
var _portrait_owner: CharacterMotion

func _ready() -> void:
	avatar.preview = true
	add_child(avatar)
	visibility_changed.connect(_release_hidden)

func _release_hidden() -> void:
	if not is_visible_in_tree():
		_portrait_loader.cancel()
		if _portrait_owner:
			_portrait_owner.portrait = null
			_portrait_owner = null

func _exit_tree() -> void:
	_portrait_loader.shutdown()

func _update_portrait() -> void:
	_portrait_loader.poll()
	var current := avatar.character
	# The window stretches the canvas, and only its final transform knows by how much.
	var pixels := (get_viewport().get_final_transform() * get_global_transform_with_canvas()).x.length()
	if current and CharacterMotion.FRAME_BOX.size.x * pixels <= current.sheet.get_width() / float(CharacterMotion.COLUMNS):
		current = null
	if _portrait_owner == current:
		return
	_portrait_loader.cancel()
	if _portrait_owner:
		_portrait_owner.portrait = null
	_portrait_owner = current
	if current:
		var path := current.sheet.resource_path
		_portrait_loader.request(path.get_base_dir().path_join("portraits").path_join(path.get_file()), _on_portrait)

func _on_portrait(texture: Resource) -> void:
	if _portrait_owner:
		_portrait_owner.portrait = texture as Texture2D

## The items of all three kinds. The choices replace random ones in every hop.
func dress(outfit: Array[WardrobeItem], choices: Dictionary[int, Array] = {}) -> void:
	_choices = choices
	_random.prepare(choices)
	# The same outfit again leaves the hero as its random items made it.
	if outfit != _outfit:
		_outfit = outfit.duplicate()
		_put_on(_outfit)

func _shuffle() -> void:
	var drawn := _random.take(_choices)
	var worn := _outfit.duplicate()
	for kind: int in _choices:
		worn[kind] = drawn[kind]
	_put_on(worn)

func _put_on(items: Array[WardrobeItem]) -> void:
	avatar.wear(items[0], items[1], items[2])

## Start over, for example with another item or on another page.
func restart(first_rest := REST) -> void:
	if not _choices.is_empty():
		_put_on(_outfit)
	avatar.reset_pose()
	avatar.position = Vector2(-travel, 0)
	_speed = Vector2.ZERO
	_rest = first_rest
	_air = false
	_hops = 0
	_side = 1

## Show a new trail or landing at once instead of resting first.
func hurry() -> void:
	_rest = minf(_rest, 0.05)

## Confetti for a new thing, whichever landing the hero wears.
func cheer() -> void:
	var confetti := PlayerOptions.WARDROBE.pick(WardrobeItem.Kind.LANDING, "confetti")
	for i in 2:
		var place := global_position + Vector2(0, -8 * i) * global_scale
		avatar.marks.play(place, 0.0, CubeContactMarks.Kind.LANDING, 1.0, global_scale * (1.0 + 0.5 * i), confetti)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_portrait_loader.poll()
		return
	_update_portrait()
	# A slow frame must not carry the hero through the floor.
	var step := minf(delta, 1.0 / 30.0)
	if _air:
		avatar.position += _speed * step + Vector2.DOWN * (0.5 * GRAVITY * step * step)
		_speed.y += GRAVITY * step
		if avatar.position.y >= 0.0 and _speed.y > 0.0:
			avatar.position = Vector2(travel * _side if travel > 0.0 else 0.0, 0.0)
			var impact := _speed.y
			_speed = Vector2.ZERO
			_air = false
			_rest = rest_time
			if travel > 0.0:
				_side = -_side
			avatar.on_land(impact if rest_time > REST else maxf(impact, 700.0))
	else:
		_rest -= step
		if _rest <= 0.0:
			_jump()
	avatar.update_pose(step, not _air, _side, _air, _contact)
	queue_redraw()

func _jump() -> void:
	if not _choices.is_empty() and _hops > 0:
		_shuffle()
	_hops += 1
	_air = true
	_speed.y = -jump_speed
	if travel > 0.0:
		_speed.x = travel * _side * GRAVITY / jump_speed
	avatar.on_jump(false)

func _draw() -> void:
	draw_shadow(self, Vector2(avatar.position.x, HALF), 1.0, maxf(0.0, -avatar.position.y))

## A soft spot on the floor that shrinks while its owner is high.
static func draw_shadow(canvas: CanvasItem, foot: Vector2, zoom: float, height := 0.0, opacity := 1.0) -> void:
	var near := 1.0 - minf(1.0, height / SHADOW_REACH)
	var size := SHADOW * zoom * lerpf(0.62, 1.0, near)
	var ink := Color(GameArt.PALETTE.letter_outline, SHADOW_OPACITY * lerpf(0.4, 1.0, near) * opacity)
	canvas.draw_texture_rect(SPOT, Rect2(foot - size * 0.5, size), false, ink)
