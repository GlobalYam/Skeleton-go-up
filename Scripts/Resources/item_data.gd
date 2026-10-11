class_name ItemData
extends Resource

@export var id: String = "" #Unique ID for saving
@export var item_name: String = ""
@export_multiline var description: String = ""
@export var model: PackedScene
@export var icon: Texture2D
# Placeholder: stacking stands in until items carry effects, see docs/stats-plan.md
@export var is_stackable: bool = false
@export var max_stack_size: int = 1
## What the item does, see ItemEffect. Not read yet, see docs/stats-plan.md
@export var effects: Array[ItemEffect] = []
