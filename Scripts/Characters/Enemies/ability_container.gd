class_name AbilityContainer
extends Node

@export var cooldown_timer: float = 1

var ability_dictinary: Dictionary


func _ready() -> void:
	for child in get_children():
		ability_dictinary[child.name.to_lower()] = child

#TODO: Make the abilities weighted
func get_ability():
	var size = ability_dictinary.size()
	var random_key = ability_dictinary.keys()[randi() % size]
	var ability = ability_dictinary[random_key]
	return ability
