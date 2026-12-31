class_name RunMode
extends Resource

@export var card := CourseCard.new()
@export var installation: PackedScene
@export var stages: Array[CourseStage]
@export var bombs: BombPattern
@export var star_phase_modifiers: Array[StarPhaseModifier] = []
@export var use_timed_layout := false
@export var timed_layout: PackedScene
## Optional continuous arcade rules for generated waves.
@export var arcade: ArcadeRules
## The hero of the arcade fades away from time to time.
@export var vanishing: GhostRhythm

func is_timed() -> bool:
	return stages.is_empty()

func preview() -> PackedScene:
	return installation if is_timed() else stages[0].installation
