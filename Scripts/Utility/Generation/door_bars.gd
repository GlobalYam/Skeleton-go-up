class_name DoorBars
extends Node3D

## Blocks doors. 
## Falls when a door is opened

## The state (in the asset's AnimationTree) or animation that drops the planks
@export var falloff_anim := "plank_open_anim"
@export var planks_asset: Node3D

func door_opened() -> void:
	# An active AnimationTree overrides AnimationPlayer.play(), so go through the tree
	var tree := planks_asset.find_children("*", "AnimationTree", true, false).pop_front() as AnimationTree
	if tree and tree.active:
		tree.set("parameters/conditions/clear_room", true)
	else:
		self.visible = false
