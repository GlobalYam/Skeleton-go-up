class_name EnemyGalleryReroll
extends Node3D

## Debug: interacting makes a new enemy on the stand, so a wild card rolls new items. Needs an
## InteractComponent child

@export var stand: EnemyGalleryStand

func get_interaction_prompt() -> String:
	return "Re-roll %s" % (stand.name if stand else "")

func on_interact() -> void:
	if stand != null:
		stand.spawn()
