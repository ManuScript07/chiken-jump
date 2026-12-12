class_name ArcadeVolley
extends RefCounted

const EDGE := WallBomb.RADIUS + 8.0
const CENTER := LevelDesign.WALL_ORIGIN.x
const WIDTH := CENTER * 2.0

## Each pair is (launch x, impact x). The first lane is always locked to
## the player. Other paths stay outside the dodge gap at every height.
static func lanes(aim: float, count: int, spacing: float, alternate: bool) -> PackedVector2Array:
	var x := clampf(aim, EDGE, WIDTH - EDGE)
	var paths := PackedVector2Array([Vector2(x, x)])
	if count == 1:
		return paths
	var inward := 1.0 if x < CENTER else -1.0
	var at_edge := minf(x, WIDTH - x) < EDGE + spacing
	if count == 2:
		var outside_middle := absf(x - CENTER) > WIDTH / 6.0
		var side := inward if outside_middle or at_edge else (1.0 if alternate else -1.0)
		var launch := WIDTH - EDGE if side > 0 else EDGE
		paths.append(Vector2(launch, x + side * spacing))
	elif at_edge:
		# Near an edge, span all three thirds of the screen and fan inward.
		var far := WIDTH - EDGE if inward > 0 else EDGE
		var near_target := x + inward * spacing
		paths.append(Vector2(CENTER, near_target))
		paths.append(Vector2(far, lerpf(near_target, far, 0.62)))
	else:
		paths.append(Vector2(EDGE, x - spacing))
		paths.append(Vector2(WIDTH - EDGE, x + spacing))
	return paths
