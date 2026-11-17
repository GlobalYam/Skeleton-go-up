class_name EquipmentHitTarget
extends Area3D

enum Part { HAND, HEAD, CHEST, LEGS, SHOES }

## The equipment region represented by this clickable area.
@export var part: Part = Part.HAND
## The hand opens the ring menu by default; the panel can also switch to hand gear.
@export var open_ring_menu := false
## Optional exact ring position selected by a finger click; -1 uses the current one
@export_range(-1, 9, 1) var preferred_ring_index: int = -1
## Optional bracket/outline shown while this region is selected.
@export var selection_marker: Node3D
