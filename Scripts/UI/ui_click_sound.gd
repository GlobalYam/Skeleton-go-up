extends Node

## Plays the UI_CLICK sound effect whenever a BaseButton is pressed.
##
## Registered as an autoload so every button is covered - menus, HUD, and
## buttons created at runtime (shop entries, reward cards, ...) - with no
## per-scene setup. The sound itself is configured on the AudioManager as the
## "UI Click" SoundEffect resource.

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	# Catch buttons that are already in the tree when this autoload becomes ready.
	for node in get_tree().root.find_children("*", "BaseButton", true, false):
		_connect_button(node)

func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		_connect_button(node)

func _connect_button(button: BaseButton) -> void:
	if not button.pressed.is_connected(_on_button_pressed):
		button.pressed.connect(_on_button_pressed)

func _on_button_pressed() -> void:
	AudioManager.play_audio(SoundEffect.SOUND_EFFECT_TYPE.UI_CLICK)
