class_name PlayerInteractComponent
extends Area3D

var current_interactable : Area3D
@onready var game_ui: GameUI = $"../GameUI"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
@warning_ignore("unused_parameter")
func _process(delta: float) -> void:
	pass


func _on_area_entered(area: Area3D) -> void:
	print("Area entered:" + str(area))
	if area is InteractComponent:
		current_interactable = area
		game_ui.show_interact_icon()
		print("Current Interactable: " + str(current_interactable))

@warning_ignore("unused_parameter")
func _on_area_exited(area: Area3D) -> void:
	if area != current_interactable:
		print("hehehuhu: ", area)
		return
	game_ui.hide_all()
	current_interactable = null

func interact() -> void:
	if current_interactable != null:
		game_ui.hide_interact_icon()
		current_interactable.interact()
		#current_interactable = null
