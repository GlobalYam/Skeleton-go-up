class_name EnemyAnimation
extends Node

## Plays an enemy model's animations to match the state the enemy is in.
## Expects the model's AnimationTree to be a state machine with these states:
## idle, fly, attack, hurt, die_start (like the bat's)

@export var state_machine: Node

@onready var enemy: Enemy = get_owner()

var animation_tree: AnimationTree
var playback: AnimationNodeStateMachinePlayback
var shown_state: Node

func _ready() -> void:
	animation_tree = enemy.find_children("*", "AnimationTree", true, false).pop_front()
	if animation_tree:
		animation_tree.active = true
		playback = animation_tree.get("parameters/playback")

func _process(_delta: float) -> void:
	if playback == null or state_machine.current_state == shown_state:
		return
	shown_state = state_machine.current_state
	# start() cuts straight to an animation. travel() is only used for the looping ones,
	# since it waits for the tree's own transitions and those are tied to conditions
	match String(shown_state.name).to_lower():
		"enemycombat":
			playback.travel("fly")
		"enemyattack":
			playback.start("attack")
		"enemyhurt":
			playback.start("hurt")
		"enemydeath":
			# Plays the whole death: die_start, die_middle, then die_end
			playback.start("die_start")
			playback.travel("die_end")
		_:
			playback.travel("idle")
