class_name DebugOnly
extends Node

## Shows its parent only while the debug menu (DebugUI) is open. Otherwise the parent is hidden
## and disabled, which also takes its collision and interaction areas out of physics.
## Add as a child of anything that should exist only for testing, such as the wares shop

@onready var target: Node = get_parent()

func _ready() -> void:
	DebugUI.visibility_changed.connect(_apply)
	_apply()

func _apply() -> void:
	var on: bool = DebugUI.visible
	if "visible" in target:
		target.visible = on
	target.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
