class_name EquipmentVisualProfile
extends Resource

## Ring position -> socket. Positions alternate hands so the default
## ring_capacity = 2 puts one ring on each hand. Index N is ring position N.
const DEFAULT_RING_SOCKETS: Array[StringName] = [
	&"SocketRing2",  # 0 left ring finger
	&"SocketRing7",  # 1 right ring finger
	&"SocketRing3",  # 2 left middle finger
	&"SocketRing8",  # 3 right middle finger
	&"SocketRing4",  # 4 left index finger
	&"SocketRing9",  # 5 right index finger
	&"SocketRing1",  # 6 left pinky
	&"SocketRing6",  # 7 right pinky
	&"SocketRing5",  # 8 left thumb
	&"SocketRing10", # 9 right thumb
]

## Optional wearable-specific scene. If empty, EquipmentVisuals uses ItemData.model.
@export var visual_scene: PackedScene
@export var placements: Array[EquipmentVisualPlacement] = []

## Rings use this one transform, scale, and offset. No per-finger rows.
@export var ring_local_transform := Transform3D.IDENTITY
@export_range(0.0001, 1000.0, 0.0001) var ring_visual_scale := 0.6
@export var ring_auto_center := true
@export var ring_world_offset := Vector3.ZERO

## The single mapping used by EquipmentVisuals for every ring position.
static func ring_socket_for(index: int) -> StringName:
	return DEFAULT_RING_SOCKETS[
		clampi(index, 0, DEFAULT_RING_SOCKETS.size() - 1)
	]
