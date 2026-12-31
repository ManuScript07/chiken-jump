class_name WindView
extends Node2D
## Streaks that show which way the wind carries a flying hero.

const COUNT := 11
const WIDTH := 540.0
const MARGIN := 130.0
const TINT := Color("ffffff")
const LEAVE_TIME := 0.4

var stage: CourseStage
var _drift := 0.0
var _way := 0.0
var _exit: Tween

func _ready() -> void:
	show_behind_parent = true

func open(value: CourseStage) -> void:
	if _exit != null:
		_exit.kill()
	stage = value
	_drift = 0.0
	visible = stage != null and stage.wind != null
	queue_redraw()

func blow(drift: float, delta: float) -> void:
	_drift = drift
	_way += drift * 4.2 * delta
	queue_redraw()

## The stage is over, the air comes to rest.
func leave() -> void:
	if not visible:
		return
	if _exit != null:
		_exit.kill()
	_exit = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_exit.tween_method(blow.bind(0.0), _drift, 0.0, LEAVE_TIME)

func _draw() -> void:
	if stage == null or stage.wind == null:
		return
	var force := absf(_drift) / stage.wind.strength
	if force < 0.02:
		return
	for i in COUNT:
		var lane := fposmod(i * 0.618034, 1.0)
		var pace := 0.75 + 0.5 * fposmod(i * 0.754878, 1.0)
		var x := fposmod(i * 97.0 + _way * pace, WIDTH + MARGIN * 2.0) - MARGIN
		var y := 130.0 + 440.0 * lane
		_draw_streak(Vector2(x, y), 46.0 + 58.0 * pace, force, i)

## A line that thins out behind and curls a little.
func _draw_streak(head: Vector2, length: float, force: float, seed_value: int) -> void:
	var back := -signf(_drift)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for n in 9:
		var part := n / 8.0
		points.append(head + Vector2(back * length * part, sin(part * 5.0 + seed_value + _way * 0.01) * 4.0))
		colors.append(Color(TINT, 0.62 * force * sin(PI * minf(1.0, part * 0.86 + 0.14))))
	draw_polyline_colors(points, colors, 2.6, true)
