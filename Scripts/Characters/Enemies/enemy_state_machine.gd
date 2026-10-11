extends Node

## Emitted when a state has been entered, the first state included
signal state_changed(state: EnemyState)

@export var initial_state: EnemyState

var current_state: EnemyState
var states: Dictionary = { }
var enemy: Node

func _ready() -> void:
	enemy = get_parent()
	for child in get_children():
		if child is EnemyState:
			states[child.name.to_lower()] = child
			child.state_transitioned.connect(on_child_transition)
	
	if initial_state:
		initial_state.enter()
		current_state = initial_state
		state_changed.emit(current_state)
	
	DebugUI.print("Enemy StateMachine initialized with states: " + str(states.keys()))


func _process(delta: float) -> void:
	if current_state:
		current_state.update(delta)


func _physics_process(delta: float) -> void:
	if current_state:
		current_state.physics_update(delta)


func on_child_transition(state, new_state_name) -> void:
	if state != current_state:
		return

	var new_state = states.get(new_state_name.to_lower())
	if !new_state:
		return

	if current_state:
		current_state.exit()

	new_state.enter()

	current_state = new_state
	state_changed.emit(current_state)
	var debug_text = "Current Enemy State: " + current_state.name
	DebugUI.print(debug_text)
