class_name EnemyAnimation
extends Node

## Plays an enemy model's animations to match the state the enemy is in.
## The model needs an AnimationTree whose root is a state machine. The names below are
## the tree's state names, the defaults fit the bat

@export var state_machine: Node

@export_group("Animation names")
@export var idle_animation := "idle"
@export var chase_animation := "fly"
@export var attack_animation := "attack"
@export var hurt_animation := "hurt"
@export var death_animation := "die_start"
## Last part of a death made of several animations, the tree plays everything in between. Empty if there is only one
@export var death_end_animation := "die_end"

@onready var enemy: Enemy = get_owner()

var animation_tree: AnimationTree
var playback: AnimationNodeStateMachinePlayback
var shown_state: Node

func _ready() -> void:
	animation_tree = enemy.find_children("*", "AnimationTree", true, false).pop_front()
	if animation_tree:
		animation_tree.active = true
		playback = animation_tree.get("parameters/playback")
		for one_shot in [attack_animation, hurt_animation, death_animation]:
			_add_missing_state(one_shot)

func _process(_delta: float) -> void:
	if playback == null or state_machine.current_state == shown_state:
		return
	shown_state = state_machine.current_state
	# start() cuts straight to an animation. travel() is only used for the looping ones,
	# since it waits for the tree's own transitions and those are tied to conditions
	match String(shown_state.name).to_lower():
		"enemycombat":
			playback.travel(chase_animation)
		"enemyattack":
			playback.start(attack_animation)
		"enemyhurt":
			playback.start(hurt_animation)
		"enemydeath":
			playback.start(death_animation)
			if death_end_animation != "":
				playback.travel(death_end_animation)
		_:
			playback.travel(idle_animation)

## Some trees have no state for an animation the model does have (the ghost's attack).
## This adds the state, going back to idle when the animation is over
func _add_missing_state(animation: String) -> void:
	var tree_states := animation_tree.tree_root as AnimationNodeStateMachine
	var animation_player := animation_tree.get_node_or_null(animation_tree.anim_player) as AnimationPlayer
	if tree_states == null or animation_player == null:
		return
	if tree_states.has_node(animation) or not animation_player.has_animation(animation):
		return
	var state := AnimationNodeAnimation.new()
	state.animation = animation
	tree_states.add_node(animation, state)
	var back_to_idle := AnimationNodeStateMachineTransition.new()
	back_to_idle.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
	back_to_idle.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	tree_states.add_transition(animation, idle_animation, back_to_idle)
