class_name Shopkeeper
extends CharacterBody3D

@onready var animation_player: AnimationPlayer = $skeleton/AnimationPlayer


func on_interact() -> void:
	animation_player.play("skeleton-skeleton|taunt")
	print("Get fucked")
