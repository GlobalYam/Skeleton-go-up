class_name InteractionPrompt
extends PanelContainer

@onready var prompt_label: Label = %PromptLabel
@onready var input_icon: TextureRect = %InputIcon
@onready var comparison: ItemComparisonView = %Comparison


func _ready() -> void:
	hide()
	InputManager.device_changed.connect(_update_input_icon)
	_update_input_icon()


func _update_input_icon(_device: int = -1) -> void:
	var texture := InputManager.get_action_icon(&"interact")
	input_icon.texture = texture
	input_icon.visible = texture != null


func show_for(text: String, data: Dictionary = {}) -> void:
	prompt_label.text = text

	var item := data.get("item") as InventoryItem
	if item != null:
		comparison.show_preview(item)
		comparison.show()
	else:
		comparison.clear()
		comparison.hide()

	show()
	_fit.call_deferred()


## Shrinks the prompt back to its content once the layout has updated, keeping its bottom edge
## and centre where they are; the HUD lets it grow upwards and to both sides from there
func _fit() -> void:
	offset_top = offset_bottom
	var centre := (offset_left + offset_right) * 0.5
	offset_left = centre
	offset_right = centre


func hide_prompt() -> void:
	comparison.clear()
	hide()
