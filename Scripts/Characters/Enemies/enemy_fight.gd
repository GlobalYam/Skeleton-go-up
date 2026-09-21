extends EnemyState
class_name  EnemyFight

@onready var enemy: Enemy = $"../.."

func enter():
	enemy.velocity = Vector3.ZERO


func physics_update(_delta: float):
	pass
