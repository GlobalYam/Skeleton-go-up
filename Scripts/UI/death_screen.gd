extends CanvasLayer
class_name DeathScreen

## Shown by PlayerDeath once the skeleton has burst: the screen darkens, "You died" and the floor
## reached fade in, and the button sends the player back to the hub (PlayerDeath ends the run).
## Styled like the main menu. See docs/ui.md

signal continue_pressed

## Seconds the screen takes to fade in
@export var fade_time := 0.6

@onready var root: Control = $Root
@onready var floor_label: Label = %FloorLabel
@onready var continue_button: Button = %ContinueButton

func _ready() -> void:
	root.modulate.a = 0.0
	continue_button.pressed.connect(_on_continue_pressed)

func open(floor_reached: int) -> void:
	floor_label.text = "Reached floor %d" % floor_reached
	var tween := create_tween()
	tween.tween_property(root, "modulate:a", 1.0, fade_time)
	continue_button.grab_focus()

func _on_continue_pressed() -> void:
	# Only once: the run ends and the hub loads
	continue_button.disabled = true
	continue_pressed.emit()
