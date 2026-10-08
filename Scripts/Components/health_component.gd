extends Node
class_name HealthComponent

signal damage_taken

var current_health

func _ready() -> void:
	var parent = get_parent()
	if parent == get_tree().get_first_node_in_group("player"):
		current_health = parent.player_stats.current_health
	else:
		current_health = parent.stats.current_health

func take_damage(amount: float) -> void:
	current_health -= amount;
	DebugUI.print("Hit for: " + str(amount));
	damage_taken.emit()
	if current_health <= 0:
		pass

## Finds the HealthComponent among a character's direct children, or null if it has none
static func find_on(character: Node) -> HealthComponent:
	for child in character.get_children():
		if child is HealthComponent:
			return child
	return null
