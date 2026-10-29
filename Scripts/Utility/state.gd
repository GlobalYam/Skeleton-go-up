class_name State
extends Node

## One state of a StateMachine
## A state asks for a change by emitting state_transitioned with the name of the state to go to

@warning_ignore("unused_signal")
signal state_transitioned(state: State, new_state_name: String)


func enter():
	pass


func exit():
	pass


func update(_delta: float):
	pass


func physics_update(_delta: float):
	pass
