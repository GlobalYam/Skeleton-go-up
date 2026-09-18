class_name InteractComponent
extends Area3D

var parent = Node3D

func _ready() -> void:
	parent = get_parent()


func interact():
	parent.on_interact()
