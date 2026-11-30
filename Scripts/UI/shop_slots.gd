extends VBoxContainer

@export var slot_count: int = 5

func _ready() -> void:
	var template := $ring
	for i in slot_count - 1:
		add_child(template.duplicate())
