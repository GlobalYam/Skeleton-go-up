class_name EquipmentVisualProfile
extends Resource

## Optional wearable-specific scene. If empty, EquipmentVisuals uses ItemData.model.
## Use an override for a pickup model that is too large or poorly oriented to wear.
@export var visual_scene: PackedScene
@export var placements: Array[EquipmentVisualPlacement] = []
