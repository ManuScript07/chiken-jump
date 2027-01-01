class_name SignBadge
extends Control
## A small toy beside a name. The signs stand in one row of the sheet.

enum Sign { STAR, CUP, GHOST, FLAG, JUMP, CLOCK, MEDAL }
const SHEET := preload("res://assets/tokens/signs.png")
var sign_kind := Sign.STAR
var radius := 16.0

func _init(kind := Sign.STAR) -> void:
	sign_kind = kind

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func place(center: Vector2, new_radius: float) -> void:
	radius = new_radius
	size = Vector2.ONE * radius * GameArt.TOKEN_BOX
	position = center - size * 0.5
	queue_redraw()

func _draw() -> void:
	GameArt.draw_token(self, SHEET, sign_kind, size * 0.5, radius)
