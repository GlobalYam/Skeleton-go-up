extends Node
class_name HealthComponent

@export var max_health := 10.0

var current_health: float

func _ready() -> void:
	current_health = max_health

func take_damage(amount: float) -> void:
	current_health -= amount;
	DebugUI.print("Hit for: " + str(amount));
	if current_health <= 0:
		pass

## Finds the HealthComponent among a character's direct children, or null if it has none
static func find_on(character: Node) -> HealthComponent:
	for child in character.get_children():
		if child is HealthComponent:
			return child
	return null
