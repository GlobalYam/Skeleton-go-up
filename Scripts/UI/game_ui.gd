class_name GameUI
extends Control

@onready var dialogue_box: VBoxContainer = $DialogueBox
@onready var dialogue_label: RichTextLabel = $DialogueBox/HBoxContainer/DialogueLabel
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var hud: HUD = $HUD
@onready var dialogue_timer: Timer = %DialogueTimer


@export var duration_per_character: float = 0.03
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	hide_all()

func _unhandled_input(event: InputEvent) -> void:
	if Input.is_action_just_pressed("pause"):
		if pause_menu != null:
			pause_menu.toggle_pause()
			hud.toggle_hud()

func hide_all() -> void:
	hide_dialogue_box()
	hide_interact_icon()

func show_interact_icon() -> void:
	hud.show_interact_icon()

func hide_interact_icon() -> void:
	hud.hide_interact_icon()

func show_dialogue_box() -> void:
	dialogue_box.show()
	dialogue_timer.start()

func hide_dialogue_box() -> void:
	dialogue_box.hide()

func inventory_full():
	DebugUI.print("Backpack full")


func dialogue_label_text(text: String) -> void:
	dialogue_label.text = text
	dialogue_label.visible_ratio = 0.0
	
	var total_duration: float = text.length() * duration_per_character
	
	var tween: Tween = create_tween()
	tween.tween_property(dialogue_label, "visible_ratio", 1.0, total_duration)


func _on_dialogue_timer_timeout() -> void:
	hide_dialogue_box()
