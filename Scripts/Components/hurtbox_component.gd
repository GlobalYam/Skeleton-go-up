class_name HurtboxComponent
extends Area3D

@export var health_component: HealthComponent

func take_damage(attack: Attack):
	if health_component:
		health_component.damage(attack)
