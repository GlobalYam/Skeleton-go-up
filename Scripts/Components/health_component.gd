extends Node
class_name HealthComponent

signal damage_taken

# Damage taken since the owner was last staggered, see Enemy.stance
var stance_damage: float = 0.0

func _ready() -> void:
	pass

func take_damage(amount: float) -> void:
	var parent := get_parent()
	parent.stats.current_health -= amount;
	DebugUI.print("Hit for: " + str(amount));
	# Duct tape: damage_taken is what sends a character into its hurt state, so characters with
	# stance don't get the signal until enough damage has added up. A killing hit always gets through
	if parent.get("stance") and parent.stats.current_health > 0:
		stance_damage += amount
		if stance_damage < parent.stance:
			return
	stance_damage = 0.0
	damage_taken.emit()
	HitStopManager.hit_stop(0.08)
	if get_parent().stats.current_health <= 0:
		pass

## Finds the HealthComponent among a character's direct children, or null if it has none
static func find_on(character: Node) -> HealthComponent:
	for child in character.get_children():
		if child is HealthComponent:
			return child
	return null
