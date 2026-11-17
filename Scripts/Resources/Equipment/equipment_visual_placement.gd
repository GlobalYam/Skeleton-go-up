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
## Extra scale applied after local_transform. The player skeleton is authored at
## 0.017 scale, so pickup-authored wearables need ~58.8235 (1 / 0.017) to render
@export_range(0.0001, 1000.0, 0.0001) var visual_scale: float = 58.8235
## Move the model so the centre of its mesh bounds lands on the socket origin.
## Leave false for held items whose origin is the grip (sword, axe, bottle, can).
@export var auto_center := true
## Final nudge in metres in the character's model space. +Y is up, +Z is the
## character's forward direction in the preview. This is not affected by the
## socket's rot, so it is much easier to tune than Transform3D.origin.
@export var world_offset := Vector3.ZERO
