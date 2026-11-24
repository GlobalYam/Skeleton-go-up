class_name RandomTurnOnHitStrategy
extends AttackStrategy

## Every time the attack hits something it turns to a random direction along the ground and flies on
## at the same speed, so a long-lived attack bounces between enemies. An attack never hits the same
## target twice (Attack.hit_bodies). Used by the Wizard hat

func modify_hit_damage(attack: Attack, _target: Node3D, damage: float) -> float:
	var speed := Vector2(attack.velocity.x, attack.velocity.z).length()
	var angle := randf() * TAU
	var direction := Vector3(sin(angle), 0.0, cos(angle))
	attack.velocity = direction * speed
	attack.look_at(attack.global_position + direction, Vector3.UP)
	return damage
