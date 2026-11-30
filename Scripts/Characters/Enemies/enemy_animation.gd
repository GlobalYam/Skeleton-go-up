class_name EnemyAnimation
extends Node

## Plays an enemy model's animations to match the state the enemy is in.
## The model needs an AnimationTree whose root is a state machine. The names below are
## the tree's state names, the defaults fit the bat.
## The enemy's weapon owns the timing: the attack animation is played faster or slower so that it
## reaches its strike point when the windup ends and its last frame when the recovery ends

@export var state_machine: StateMachine

@export_group("Animation names")
@export var idle_animation := "idle"
@export var chase_animation := "move"
@export var attack_animation := "attack"
@export var hurt_animation := "hurt"
@export var death_animation := "die_start"
## Last part of a death made of several animations, the tree plays everything in between. Empty if there is only one
@export var death_end_animation := "die_end"

@export_group("Attack timing")
## Frame of the attack animation where the hit lands, as the animation timeline shows it.
## At 0 the animation is split between windup and recovery by the length of the two timings
@export var strike_frame := 0

@onready var enemy: Enemy = get_owner()

var animation_tree: AnimationTree
var playback: AnimationNodeStateMachinePlayback
## How fast the tree is played, 1 is the speed the animations were made at
var speed := 1.0

func _ready() -> void:
	animation_tree = enemy.find_children("*", "AnimationTree", true, false).pop_front()
	if animation_tree == null:
		return
	animation_tree.active = true
	# The tree is stepped by hand in _process, which is what lets the speed change per state
	animation_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	playback = animation_tree.get("parameters/playback")
	state_machine.state_changed.connect(_on_state_changed)
	if state_machine.current_state:
		_on_state_changed(state_machine.current_state)

func _process(delta: float) -> void:
	if animation_tree:
		animation_tree.advance(delta * speed)

func _on_state_changed(state: State) -> void:
	speed = 1.0
	# start() cuts straight to an animation. travel() is only used for the looping ones,
	# since it waits for the tree's own transitions and those are tied to conditions
	match state.get_script():
		EnemyWindup:
			playback.start(attack_animation)
			speed = _attack_speed(true)
		EnemyRecovery:
			# The attack animation keeps playing from its strike point, only the speed changes
			speed = _attack_speed(false)
		EnemyCombat, EnemyCombatPursue, EnemyCombatPosition, EnemyCombatRetreat:
			playback.travel(chase_animation)
		EnemyHurt:
			playback.start(hurt_animation)
		EnemyDeath:
			playback.start(death_animation)
			if death_end_animation != "":
				playback.travel(death_end_animation)
		_:
			playback.travel(idle_animation)

## Speed that fits one part of the attack animation into the time its state takes:
## start to strike point for the windup, strike point to end for the recovery
func _attack_speed(is_windup: bool) -> float:
	var animation := _get_animation(attack_animation)
	var windup := enemy.get_windup_time()
	var recovery := enemy.get_recovery_time()
	if animation == null or windup <= 0.0 or recovery <= 0.0:
		return 1.0
	var strike_time := animation.length * windup / (windup + recovery)
	if strike_frame > 0:
		# step is the length of one frame of the animation
		strike_time = minf(strike_frame * animation.step, animation.length)
	if is_windup:
		return strike_time / windup
	return (animation.length - strike_time) / recovery

func _get_animation(animation: String) -> Animation:
	var animation_player := animation_tree.get_node_or_null(animation_tree.anim_player) as AnimationPlayer
	if animation_player == null or not animation_player.has_animation(animation):
		return null
	return animation_player.get_animation(animation)
