class_name GhostRhythm
extends Resource
## How long the hero of the ghost mode is gone and seen, in seconds of the run.
## It is gone most of the time: the marks of its landings lead the player.

@export_range(1.0, 30.0, 0.1) var first_seen := 3.0
@export_range(1.0, 30.0, 0.1) var gone := 5.0
@export_range(1.0, 30.0, 0.1) var gone_in_hard := 6.5
@export_range(0.1, 2.0, 0.05) var back := 0.25
@export_range(0.2, 30.0, 0.05) var seen := 0.8
@export_range(0.2, 3.0, 0.05) var warning := 0.5
## A star shows a silhouette for this time.
@export_range(0.1, 2.0, 0.05) var glimpse := 0.4
@export_range(0.1, 1.0, 0.05) var silhouette := 0.55
@export_range(0.1, 1.0, 0.01) var landing_time := 0.23
@export_range(0.1, 1.0, 0.05) var landing_opacity := 0.4
@export_range(0.0, 600.0, 10.0) var landing_speed := 140.0
