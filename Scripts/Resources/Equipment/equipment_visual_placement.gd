class_name EquipmentVisualPlacement
extends Resource

## Set for a regular slot or the equipped Hat. Leave NONE for ring placement.
@export var equipment_slot: EquipmentSlot.Type = EquipmentSlot.Type.NONE
## Ring position 0-9. Use -1 for non-ring equipment.
@export_range(-1, 9, 1) var ring_index: int = -1
## Must match a Socket* BoneAttachment3D name under the player Skeleton3D.
@export var socket_name: StringName = &""
## Calibrated in the socket's local space.
@export var local_transform: Transform3D = Transform3D.IDENTITY
