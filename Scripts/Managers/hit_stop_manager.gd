#Autoload
extends Node

var player: Player

#Call with duration. 
func hit_stop(duration: float):
	player = get_tree().get_first_node_in_group("player")
	if player == null and player.camera == null: return
	player.camera.shake_on()
	Engine.time_scale = 0
	await get_tree().create_timer(duration, true, false ,true).timeout
	player.camera.shake_off()
	print(player.camera, " -- Camera")
	Engine.time_scale = 1
