class_name SculptedKey
extends Control

const DEPTH := 12.0
const PAUSE_BAR_TOP := -18.0
const PAUSE_FACE_TOP := PAUSE_BAR_TOP - DEPTH * 0.5

var kind := "jump"
var pressure := 0.0
var held := false
var feedback_time := 0.0
var _pointer_holds: Dictionary[int, bool] = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process_input(false)

func press() -> void:
	feedback_time = 0.12

func hold_pointer(pointer: int) -> void:
	_pointer_holds[pointer] = true
	pressure = 1.0
	feedback_time = 0.0
	queue_redraw()
	set_process_input(true)

func release_pointer(pointer: int) -> void:
	_pointer_holds.erase(pointer)
	if _pointer_holds.is_empty():
		set_process_input(false)

func _input(event: InputEvent) -> void:
	# The same sculpted key can stay visible when the screen that pressed it closes.
	if event.is_pressed():
		return
	if event is InputEventScreenTouch:
		release_pointer(event.index)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		release_pointer(TapTarget.MOUSE_POINTER)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
		_pointer_holds.clear()
		set_process_input(false)

func _process(delta: float) -> void:
	feedback_time = maxf(0.0,feedback_time-delta)
	var down := held or not _pointer_holds.is_empty() or feedback_time > 0.0
	var next := move_toward(pressure, 1.0 if down else 0.0, delta * 16.0)
	if not is_equal_approx(next,pressure):
		pressure = next
		queue_redraw()

func _rounded_triangle(vertices: PackedVector2Array, cut: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in vertices.size():
		var corner := vertices[i]
		var start := corner.move_toward(vertices[(i+vertices.size()-1)%vertices.size()],cut)
		var end := corner.move_toward(vertices[(i+1)%vertices.size()],cut)
		for j in 7:
			var t := float(j)/6.0
			result.append(start.lerp(corner,t).lerp(corner.lerp(end,t),t))
	return result

func _outline(points: PackedVector2Array, color: Color, width: float) -> void:
	var closed := points.duplicate()
	closed.append(closed[0])
	draw_polyline(closed,color,width,true)

func _solid(points: PackedVector2Array, scale_factor: float) -> void:
	var primary := kind == "jump"
	var colors := GameArt.PALETTE
	var ink := colors.key_outline
	var fill := colors.accent if primary else colors.key_face
	var face := PackedVector2Array()
	var side_vertices := PackedVector2Array()
	var depth := DEPTH
	var axis := Vector2.DOWN
	var bottom := axis * depth * 0.5 * scale_factor
	var top := bottom - axis * lerpf(depth, 3.0, pressure) * scale_factor
	for point in points:
		face.append(point + top)
		side_vertices.append(point + top)
		side_vertices.append(point + bottom)
	var body := Geometry2D.convex_hull(side_vertices)
	body.resize(body.size() - 1) # convex_hull repeats the first vertex.
	var side_color := colors.accent_side if primary else colors.key_side
	draw_colored_polygon(body, side_color)
	_outline(body, ink, 1.6 * scale_factor)
	var pressed_fill := colors.pause_pressed if kind == "pause" else fill.darkened(0.04)
	draw_colored_polygon(face, fill.lerp(pressed_fill, pressure))
	_outline(face, ink, 1.4 * scale_factor)

func _draw() -> void:
	var unit := minf(size.x/108.0,size.y/118.0)
	var center := size*0.5
	if kind=="pause":
		unit = size.x/64.0
		for offset in [-10.0,10.0]:
			var rect := Rect2(center+Vector2(offset-6.5,PAUSE_BAR_TOP)*unit,Vector2(13,33)*unit)
			_solid(PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]),unit)
	elif kind=="jump":
		var points := PackedVector2Array()
		for i in 80:
			points.append(center+Vector2.from_angle(float(i)*TAU/80.0)*44.0*unit)
		_solid(points,unit)
	else:
		# Mirror one silhouette so both controls share the same proportions.
		var direction := -1.0 if kind=="left" else 1.0
		var half_height := 44.0 # Same nominal span as the jump key diameter.
		var half_width := half_height*sqrt(3.0)*0.5
		var vertices := PackedVector2Array([Vector2(half_width,0),Vector2(-half_width,half_height),Vector2(-half_width,-half_height)])
		draw_set_transform(center,0.0,Vector2(direction*unit,unit))
		_solid(_rounded_triangle(vertices,4.0),1.0)
		draw_set_transform(Vector2.ZERO)
