class_name InteractComponent
extends Area3D

func interact():
	var parent : Node3D = get_parent()
	if parent.has_method("on_interact"):
		parent.on_interact()
