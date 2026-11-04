class_name PropAnimation
extends Node

## Plays a prop model's hurt animation whenever the prop is hurt, e.g. the training dummy's jerk.
## The model needs an AnimationTree whose root is a state machine with a state named
## hurt_animation. The tree's own transitions take it back to idle afterwards.
## Props without a hurt animation just leave this node out

## Name of the hurt state in the model's AnimationTree
@export var hurt_animation := "hurt"

var playback: AnimationNodeStateMachinePlayback

func _ready() -> void:
	var animation_tree: AnimationTree = get_owner().find_children("*", "AnimationTree", true, false).pop_front()
	if animation_tree == null:
		return
	playback = animation_tree.get("parameters/playback")
	StateMachine.find_on(get_owner()).state_changed.connect(_on_state_changed)

func _on_state_changed(state: State) -> void:
	if state is PropHurt:
		# start() cuts straight to the animation and restarts it on every hit
		playback.start(hurt_animation)
