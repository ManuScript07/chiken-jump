class_name StarSeat
extends Node3D
## A place for a star on a toy. The star follows the shadow of this point.

## The number of the lamp that the moving light comes from.
const LAMP := -1
## The number of the star in the stage, from one. Zero seats the nest.
@export_range(-1, 12) var number := 1
