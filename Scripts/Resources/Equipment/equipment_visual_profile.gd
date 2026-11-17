class_name EquipmentVisualProfile
extends Resource

## Optional wearable-specific scene. If empty, EquipmentVisuals uses ItemData.model.
@export var visual_scene: PackedScene
@export var placements: Array[EquipmentVisualPlacement] = []
