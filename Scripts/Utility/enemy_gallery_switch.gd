class_name EnemyGallerySwitch
extends Node3D

## Debug: interacting steps every EnemyGalleryStand in the room on to the next animation
## (EnemyGalleryStand.STEPS). Needs an InteractComponent child

@onready var _label: Label3D = get_node_or_null("Label3D")

var _index := 0

func _ready() -> void:
	_update_label()

func get_interaction_prompt() -> String:
	var steps := EnemyGalleryStand.STEPS
	return "Animation: %s (next: %s)" % [steps[_index], steps[(_index + 1) % steps.size()]]

func on_interact() -> void:
	_index = (_index + 1) % EnemyGalleryStand.STEPS.size()
	for stand: EnemyGalleryStand in get_tree().get_nodes_in_group(EnemyGalleryStand.GROUP):
		stand.show_step(EnemyGalleryStand.STEPS[_index])
	_update_label()

func _update_label() -> void:
	if _label != null:
		_label.text = "Animation: " + EnemyGalleryStand.STEPS[_index]
