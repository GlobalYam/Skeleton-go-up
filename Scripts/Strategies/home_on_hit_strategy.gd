class_name HomeOnHitStrategy
extends AttackStrategy

## Every time the attack hits, it turns towards the closest enemy it has not hit yet and flies on at
## the same speed. Bodies it no longer touches are forgotten first, so it can come back to them. Only
## moving attacks turn: a swing that stands still has no path to change. The Enchanted Tome

func modify_hit_damage(attack: Attack, target: Node3D, damage: float) -> float:
	var speed := Vector2(attack.velocity.x, attack.velocity.z).length()
	if speed <= 0.0:
		return damage
	# Forget everything outside the attack, but never the body hit now
	var touching := attack.get_overlapping_bodies()
	attack.hit_bodies = attack.hit_bodies.filter(
		func(body: Node3D) -> bool: return is_instance_valid(body) and (body == target or body in touching))
	var source := attack.get_source()
	var group := &"player" if source != null and source.is_in_group("enemy") else &"enemy"
	var closest: Node3D = null
	var best := INF
	for node in attack.get_tree().get_nodes_in_group(group):
		var body := node as Node3D
		if body == null or body in attack.hit_bodies or body == source:
			continue
		var health := HealthComponent.find_on(body)
		if health == null or health.is_dead():
			continue
		var distance := attack.global_position.distance_squared_to(body.global_position)
		if distance < best:
			best = distance
			closest = body
	if closest == null:
		return damage
	var direction := closest.global_position - attack.global_position
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return damage
	direction = direction.normalized()
	attack.velocity = direction * speed
	attack.look_at(attack.global_position + direction, Vector3.UP)
	return damage
