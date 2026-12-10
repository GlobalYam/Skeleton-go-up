extends CanvasLayer

signal on_transition_finished

@onready var color_rect = $ColorRect
@onready var animation_player = $AnimationPlayer

func _ready():
	color_rect.visible = false
	animation_player.animation_finished.connect(_on_animation_finished)

func _on_animation_finished(anim_name):
	if anim_name == "fade_to_black":
		on_transition_finished.emit()
		animation_player.play("fade_to_normal")
	elif anim_name == "fade_to_normal":
		animation_player.play("fade_to_black")
		color_rect.visible = false

## True from transition() until the fade back in ends. GameUI ignores Esc and Tab meanwhile
func is_fading() -> bool:
	return color_rect.visible

func transition():
	color_rect.visible = true
	animation_player.play("fade_to_black")
