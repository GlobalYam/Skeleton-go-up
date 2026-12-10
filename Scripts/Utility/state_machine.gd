class_name StateMachine
extends Node

## Runs one of its child states at a time, for the player, every enemy and every prop alike.
## The states ask for changes themselves. Getting hurt and dying are the exception: the machine
## listens to its character's HealthComponent and switches to hurt_state or death_state from
## whatever state is running, so no state has to wire up damage itself

## Emitted when a state has been entered, the first state included
signal state_changed(state: State)

@export var initial_state: State
## Entered when the character is staggered. Further staggers are ignored until it has left
@export var hurt_state: State
## Entered when the character dies, from any state
@export var death_state: State

var current_state: State
var states: Dictionary = {}
## The player, enemy or prop this machine moves
@onready var character: Character = get_parent()

func _ready() -> void:
	for child in get_children():
		if child is State:
			states[child.name.to_lower()] = child
			child.state_transitioned.connect(on_child_transition)

	var health := HealthComponent.find_on(character)
	if health:
		health.staggered.connect(_on_staggered)
		health.died.connect(_on_died)

	if initial_state:
		change_to(initial_state)

func _process(delta: float) -> void:
	if current_state:
		current_state.update(delta)

func _physics_process(delta: float) -> void:
	if current_state:
		current_state.physics_update(delta)

## A state asking to change. Only the running state may ask
func on_child_transition(state: State, new_state_name: String) -> void:
	if state != current_state:
		return
	var new_state: State = states.get(new_state_name.to_lower())
	if new_state:
		change_to(new_state)

func change_to(new_state: State) -> void:
	if current_state:
		current_state.exit()
	# Set before enter(): enter() can cause another change, such as dying from the Grunge pants'
	# On-dash self-damage. That change must win, so it must not be overwritten afterwards
	current_state = new_state
	new_state.enter()
	if current_state != new_state:
		return
	state_changed.emit(current_state)
	DebugUI.print(character.name + " state: " + current_state.name)

func _on_staggered() -> void:
	if hurt_state and current_state != hurt_state and current_state != death_state:
		change_to(hurt_state)

func _on_died() -> void:
	if death_state and current_state != death_state:
		change_to(death_state)

## Finds the StateMachine among a character's direct children, or null if it has none
static func find_on(character: Node) -> StateMachine:
	for child in character.get_children():
		if child is StateMachine:
			return child
	return null
