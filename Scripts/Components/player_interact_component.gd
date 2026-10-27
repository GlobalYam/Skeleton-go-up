#TODO: have a look at the interaction system, works but a bit iffy -k
class_name PlayerInteractComponent
extends Area3D

@onready var game_ui: GameUI = $"../GameUI"

var current_interactable : Area3D
var _interactable_in_range: bool = false

func _reset_interaction(area: Area3D = null) -> void:
	if area == null:
		return
	
	if area is InteractComponent:
		current_interactable = area
		game_ui.show_interact_icon()
		print("Current Interactable: " + str(current_interactable))

func _on_area_entered(area: Area3D) -> void:
	print("Area entered:" + str(area.name))
	_interactable_in_range = true
	_reset_interaction(area)


func _on_area_exited(area: Area3D) -> void:
	if area != current_interactable:
		print("hehehuhu: ", area.name)
		return
	game_ui.hide_all()
	current_interactable = null
	_interactable_in_range = false

func interact() -> void:
	if current_interactable != null:
		game_ui.hide_interact_icon()
		current_interactable.interact()
		current_interactable = null
	else:
		game_ui.hide_all()
	if _interactable_in_range:
		_reset_interaction()
