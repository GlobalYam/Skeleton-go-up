class_name DamageAreaEffect
extends ConditionEffect

## Damages every enemy (and the training dummy) within a circle round the character that has the condition, at once and
## without an attack: height and walls do not matter, and nothing is drawn. On an enemy it damages
## the player instead. See SpawnAttackEffect for a pulse that is an attack

@export var damage: float = 1.0
## Metres, measured on the ground
@export var radius: float = 4.0
## How much it counts towards staggering what it hits. 0 never adds up to a stagger
@export var stance_multiplier: float = 0.0

func run(holder: Character, _condition: Condition) -> void:
	var tree := holder.get_tree()
	var targets: Array[Node]
	if holder.is_in_group("enemy"):
		targets = tree.get_nodes_in_group("player")
	else:
		targets = tree.get_nodes_in_group("enemy")
		targets.append_array(tree.get_nodes_in_group(Prop.AURA_TARGET_GROUP))
	for node in targets:
		var target := Character.if_valid(node)
		if target == null:
			continue
		var offset := target.global_position - holder.global_position
		offset.y = 0.0
		if offset.length() <= radius:
			target.health.take_damage(damage, stance_multiplier, holder)
