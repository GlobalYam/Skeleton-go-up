class_name HitboxComponent
extends Area3D

@export var damage: float = 5

func _on_area_entered(area: Area3D) -> void:
	DebugUI.print("Hitbox hit something")
	if area is HurtboxComponent:
		DebugUI.print("Hitbox hit HurtBox")
		var attack = Attack.new()
		attack.damage = damage
		area.take_damage(attack)
