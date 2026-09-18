class_name GameUI
extends Control

@onready var interact_icon: MarginContainer = $InteractIcon

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	interact_icon.visible = false


func show_interact_icon():
	interact_icon.visible = true

func hide_interact_icon():
	interact_icon.visible = false
