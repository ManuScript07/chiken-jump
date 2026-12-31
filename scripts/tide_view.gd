class_name TideView
extends Node2D
## Paper waves in front of the shadows. They rise from the line of the disk.

const LEFT := -40.0
const RIGHT := 580.0
const STEP := 10.0
const FAR := Color("2f86e0")
const NEAR := Color("1c5fc4")
const FOAM := Color("f2fbff")
const RIPPLE := 9.0
## Length, height, speed and phase of each layer.
const LAYERS := [[74.0, 6.5, 26.0, 0.0], [92.0, 5.0, -34.0, 2.1]]

var pattern: TidePattern
var time := 0.0

func _ready() -> void:
	z_index = 1

func open(value: TidePattern) -> void:
	if value == null and pattern == null:
		return
	pattern = value
	time = 0.0
	visible = pattern != null
	queue_redraw()

func advance(seconds: float) -> void:
	time = seconds
	queue_redraw()

func _draw() -> void:
	if pattern == null:
		return
	var level := pattern.level_at(time)
	var ripple := pattern.warning_at(time)
	if level <= 0.0 and ripple <= 0.0:
		return
	# The ripples stay under the harmless mark, then the whole water follows.
	var strength := maxf(level, ripple)
	var surface := LevelDesign.WALL_ORIGIN.y - maxf(pattern.height * level, RIPPLE * smoothstep(0.0, 1.0, ripple))
	_draw_layer(surface - 5.0 * level, LAYERS[0], FAR, strength, false)
	_draw_layer(surface, LAYERS[1], NEAR, strength, true)

func _draw_layer(surface: float, wave: Array, color: Color, strength: float, foam: bool) -> void:
	var crest := PackedVector2Array()
	var x := LEFT
	while x <= RIGHT:
		# Rounded crests with sharp hollows, like waves cut out of paper.
		var turn := absf(sin((x + time * wave[2]) * PI / wave[0] + wave[3]))
		crest.append(Vector2(x, surface - wave[1] * strength * (turn - 0.5) * 2.0))
		x += STEP
	var floor_y := LevelDesign.WALL_ORIGIN.y + 2.0
	var body := crest.duplicate()
	body.append(Vector2(RIGHT, floor_y))
	body.append(Vector2(LEFT, floor_y))
	if surface + wave[1] < floor_y - 1.0:
		draw_colored_polygon(body, Color(color, 0.88 * strength))
	draw_polyline(crest, Color(FOAM, strength * (1.0 if foam else 0.55)), 3.0 if foam else 2.0, true)
