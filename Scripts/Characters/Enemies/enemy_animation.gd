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

@export_group("Death fall")
## Seconds the enemy's Model node takes to drop to the enemy's origin (the ground) when it dies, for
## models lifted in the enemy scene, such as the flying bat's. Speeds up like a fall. 0: no drop
@export var death_fall_time := 0.0

@onready var enemy: Enemy = get_owner()
@onready var _model: Node3D = enemy.get_node_or_null("Model")
## Where the model was put in the enemy scene, before any fall
@onready var _model_height: float = _model.position.y if _model else 0.0
var _fall: Tween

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
	_add_direct_transitions()
	state_machine.state_changed.connect(_on_state_changed)
	if state_machine.current_state:
		_on_state_changed(state_machine.current_state)

func _process(delta: float) -> void:
	if animation_tree:
		animation_tree.advance(delta * speed)

func _on_state_changed(state: State) -> void:
	speed = 1.0
	_stop_fall()
	# travel() blends with the tree's cross-fades; see _add_direct_transitions() for the one-off animations
	match state.get_script():
		EnemyWindup:
			_play(attack_animation)
			speed = _attack_speed(true)
		EnemyRecovery:
			# The attack animation keeps playing from its strike point, only the speed changes
			speed = _attack_speed(false)
		EnemyCombat, EnemyCombatPursue, EnemyCombatPosition, EnemyCombatRetreat, EnemyWander:
			playback.travel(chase_animation)
		EnemyHurt:
			_play(hurt_animation)
		EnemyDeath:
			_play(death_animation)
			# On through the tree's own death chain (die_start, die_middle, die_end) when there is one.
			# Already at its end (only when the enemy gallery plays a death again): start it over,
			# since travelling to the node already playing does nothing
			if death_end_animation != "":
				if playback.get_current_node() == death_end_animation:
					playback.start(death_animation)
				playback.travel(death_end_animation)
			_start_fall()
		_:
			playback.travel(idle_animation)

## Drops the model to the enemy's origin over death_fall_time
func _start_fall() -> void:
	if _model == null or death_fall_time <= 0.0:
		return
	_fall = create_tween()
	_fall.tween_property(_model, "position:y", 0.0, death_fall_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

## Puts the model back at its height. Only matters when the enemy gallery replays a death
func _stop_fall() -> void:
	if _fall != null:
		_fall.kill()
		_fall = null
		_model.position.y = _model_height

## Blends into an animation with the cross-fade set on the tree's transition into it. Cuts straight
## to it, as before blending was added, when it is already playing (it starts over) or while another
## cross-fade is still running: the tree only starts a transition once the running fade is done, so
## a hurt or an attack would come up to a fade late
func _play(animation: String) -> void:
	if playback.get_current_node() == animation or playback.get_fading_from_node() != &"":
		playback.start(animation)
	else:
		playback.travel(animation)

## The trees only have transitions to and from idle, so travelling from move to attack would wait in
## idle for its fade, which makes the strike late. This adds a direct transition from every state to
## the attack, hurt and death animations, with the same cross-fade as the tree's transition from idle
## into them (0.2 s if there is none). Every transition into them is also set to restart them: with
## reset off (the bat's idle to hurt) a hurt goes on from where the last one stopped, usually its end.
## Done once per tree: the tree is shared by every enemy of a kind
func _add_direct_transitions() -> void:
	var machine := animation_tree.tree_root as AnimationNodeStateMachine
	if machine == null:
		return
	for target: String in [attack_animation, hurt_animation, death_animation]:
		if target == "" or not machine.has_node(target):
			continue
		for i in machine.get_transition_count():
			if machine.get_transition_to(i) == StringName(target):
				machine.get_transition(i).reset = true
		var fade := _fade_into(machine, target)
		for from: StringName in machine.get_node_list():
			if from == StringName(target) or from == &"Start" or from == &"End" \
					or machine.has_transition(from, target):
				continue
			var transition := AnimationNodeStateMachineTransition.new()
			transition.xfade_time = fade
			machine.add_transition(from, target, transition)

## The cross-fade of the tree's first transition into an animation
func _fade_into(machine: AnimationNodeStateMachine, target: String) -> float:
	for i in machine.get_transition_count():
		if machine.get_transition_to(i) == StringName(target):
			return machine.get_transition(i).xfade_time
	return 0.2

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
