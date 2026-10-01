class_name InteractComponent
extends Area3D

func interact():
	var parent : Node3D = get_parent()
	parent.on_interact()
