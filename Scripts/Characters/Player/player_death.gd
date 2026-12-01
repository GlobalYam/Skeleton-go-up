extends State
class_name PlayerDeath

## Seconds the player lies dead before being sent back to the hub
@export var respawn_delay := 1.5

var player: Player
var stun: float
var respawn_timer: float

func enter():
	player = get_parent().character
	print("player-death")
	player.transform.basis = player.transform.basis.rotated(Vector3.RIGHT, 1.5)
	respawn_timer = respawn_delay
	player.set_collision_layer_value(2, false)
	player.set_collision_mask_value(3, true)

func physics_update(_delta: float):
	if player.is_on_floor():
		player.velocity = Vector3.ZERO
	respawn_timer -= _delta
	if respawn_timer <= 0:
		# Coins still in the level are not lost, see Coin. Before end_run() too, so they are saved
		Coin.collect_all(player)
		# Before end_run(), which saves, so the hub reloads without the run's items
		player.inventory_manager.clear_run_items()
		RunManager.end_run()
