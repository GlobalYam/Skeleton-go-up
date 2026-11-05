class_name InteractComponent
extends Area3D

## Fallback prompt for objects that do not override get_interaction_prompt().
@export var prompt_text: String = "Interact"


func get_interaction_priority() -> int:
	# Area3D already has a native priority property. Higher values win when two
	# interactables overlap: item pickups use 20, chests use 10, and NPCs use 0.
	return priority


func get_interaction_prompt() -> String:
	var parent := get_parent()
	if parent != null and parent.has_method("get_interaction_prompt"):
		return parent.get_interaction_prompt()
	return prompt_text


func get_interaction_data() -> Dictionary:
	var parent := get_parent()
	if parent != null and parent.has_method("get_interaction_data"):
		return parent.get_interaction_data()
	return {"kind": "generic"}


func interact() -> void:
	var parent := get_parent()
	if parent != null and parent.has_method("on_interact"):
		parent.on_interact()
