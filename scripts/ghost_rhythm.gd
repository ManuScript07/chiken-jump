class_name GhostRhythm
extends Resource
## How long the hero of the ghost mode is seen and gone, in seconds of the run.

@export_range(2.0, 30.0, 0.1) var first_seen := 8.0
@export_range(1.0, 30.0, 0.1) var seen := 6.0
@export_range(1.0, 30.0, 0.1) var seen_in_hard := 4.5
@export_range(0.3, 3.0, 0.05) var warning := 0.9
@export_range(0.5, 10.0, 0.1) var gone := 2.0
@export_range(0.1, 2.0, 0.05) var back := 0.35
## A landing or a star shows a silhouette for this time.
@export_range(0.1, 2.0, 0.05) var glimpse := 0.45
@export_range(0.1, 1.0, 0.05) var silhouette := 0.6
