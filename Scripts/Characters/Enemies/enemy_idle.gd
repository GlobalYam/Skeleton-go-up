extends EnemyState
class_name  EnemyIdle

@onready var enemy: Enemy = $"../.."

var idle_timer : float
var time_uhh
var roam: bool

func enter():
	enemy.velocity = Vector3.ZERO
	time_uhh = randi_range(1, 5)
	roam = false


func physics_update(delta: float):
	if enemy.is_on_floor():
		idle_timer += time_uhh * delta
		if idle_timer >= 1:
			idle_timer = 0
			time_uhh = randi_range(1, 5)
			if roam:
				roam = false
				enemy.velocity = Vector3(randi_range(-5,5), 0, randi_range(-5,5)) * enemy.speed
			else:
				roam = true
				enemy.velocity = Vector3.ZERO
