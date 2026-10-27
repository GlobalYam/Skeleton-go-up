class_name InteractComponent
extends Area3D

func interact() -> void:
	
	var parent : Node3D = get_parent()
	print(parent, " - interact_component.gd")
	if parent.has_method("on_interact"):
		parent.on_interact()
