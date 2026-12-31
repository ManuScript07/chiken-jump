class_name CourseCard
extends Resource

## No scene references here. These cards live for the lifetime of the menu.
@export var course_id: String
@export var title_key: StringName
@export var hint_key: StringName
@export var wall_color := Color("e5bba9")
@export var floor_color := Color("ac7caa")
## A pale coat over all the toys. Alpha is its strength.
@export var toy_veil := Color.TRANSPARENT
@export_file("*.tscn") var preview_path: String
@export_file("*.tres") var run_path: String
