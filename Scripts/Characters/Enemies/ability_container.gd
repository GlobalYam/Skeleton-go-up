class_name AbilityContainer
extends Node

@export var cooldown_timer: float = 1

var ability_dictionary: Dictionary = {}


func _ready() -> void:
	for child in get_children():
		if child is EnemyAbility:
			ability_dictionary[child.name.to_lower()] = child
	DebugUI.print("AbilityContainer loaded abilities: " + str(ability_dictionary.keys()))

#TODO: Make the abilities weighted
func get_ability():
	if ability_dictionary.is_empty():
		return null
	var size = ability_dictionary.size()
	var random_key = ability_dictionary.keys()[randi() % size]
	var ability = ability_dictionary[random_key]
	return ability
