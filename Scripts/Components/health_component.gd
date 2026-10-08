extends Node
class_name HealthComponent

signal damage_taken


func _ready() -> void:
	pass

func take_damage(amount: float) -> void:
	get_parent().stats.current_health -= amount;
	DebugUI.print("Hit for: " + str(amount));
	damage_taken.emit()
	if get_parent().stats.current_health <= 0:
		pass

## Finds the HealthComponent among a character's direct children, or null if it has none
static func find_on(character: Node) -> HealthComponent:
	for child in character.get_children():
		if child is HealthComponent:
			return child
	return null
