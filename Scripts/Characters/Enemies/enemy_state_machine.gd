extends Node

@export var initial_state: State

var current_state: State
var states: Dictionary = { }


func _ready() -> void:
	var enemy = get_parent()
	# Try to find AnimationPlayer: prefer FBX instance (has imported animations), then root, then Model
	var anim_player = enemy.get_node_or_null("Model/Slime_fbx/AnimationPlayer")
	if not anim_player:
		anim_player = enemy.get_node_or_null("AnimationPlayer")
	if not anim_player:
		anim_player = enemy.get_node_or_null("Model/AnimationPlayer")
	var ability_container = enemy.get_node_or_null("AbilityContainer")
	
	for child in get_children():
		if child is State:
			states[child.name.to_lower()] = child
			child.state_transitioned.connect(on_child_transition)
			# Auto-wire dependencies to states
			if child.has_method("set_references"):
				child.set_references(enemy, anim_player, ability_container)
	
	if initial_state:
		initial_state.enter()
		current_state = initial_state
	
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
	var debug_text = "Current Enemy State: " + current_state.name
	DebugUI.print(debug_text)
