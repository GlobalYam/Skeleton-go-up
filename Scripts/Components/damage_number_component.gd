extends Node3D
class_name DamageNumberComponent

## Shows every hit on its owner as a floating number (FloatingTexts.spawn_number): bigger for bigger
## hits, orange and bigger for a critical hit, red when the owner is the player. A character without
## this node shows no damage numbers.
## Connected to the HealthComponent's hit signal in each scene. See docs/effects.md

func _on_health_component_hit(amount: float) -> void:
	if amount <= 0:
		return
	var owner_node := get_parent() as Node3D
	var health := HealthComponent.find_on(owner_node)
	var style := FloatingText.Style.DAMAGE
	if owner_node is Player:
		style = FloatingText.Style.HURT
	elif health != null and health.last_hit_crit:
		style = FloatingText.Style.CRIT
	FloatingTexts.spawn_number(roundi(amount), owner_node, style)
