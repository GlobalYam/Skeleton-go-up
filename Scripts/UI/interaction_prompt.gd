class_name InteractionPrompt
extends PanelContainer

@onready var prompt_label: Label = %PromptLabel
@onready var comparison: ItemComparisonView = %Comparison


func _ready() -> void:
	hide()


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


func hide_prompt() -> void:
	comparison.clear()
	hide()
