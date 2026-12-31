class_name WardrobeItem
extends Resource
## One thing to wear. Looks, trails and landings never change the physics.

enum Kind { LOOK, TRAIL, LANDING }
enum Trail { SQUARES, RIBBON, BUBBLES, SPARKS, FEATHERS, RAINBOW, FIRE }
enum Landing { SPECKS, WAVE, CONFETTI, FEET, SPLASH, FLOWERS }

## Stored in saves. Never rename it after a release.
@export var id: String
@export var title_key: StringName
@export var kind := Kind.LOOK
## Zero for items that are free or that finished levels unlock.
@export_range(0, 1000) var price := 0
@export_range(0, 100) var levels := 0
@export var tint := Color.WHITE
## Frames from tools/art/looks.py. Empty for the plain cube.
@export_file("*.png") var sheet_path: String
@export var flaps := false
@export var style := 0
## Every run picks one of the items that the player owns.
@export var random := false
