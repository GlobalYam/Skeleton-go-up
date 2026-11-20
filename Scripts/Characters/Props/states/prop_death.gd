extends State
class_name PropDeath

## Seconds the body stays in the level before it is removed
@export var despawn_time := 1.5
## How hard the pieces of a breakable model fly when the killing hit had no damage to spare
@export var default_intensity := 3.0

var prop: Prop

func enter():
	prop = get_parent().character
	# Dead bodies can't be hit or block anyone, but still rest on the floor
	prop.collision_layer = 0
	# Nothing listens yet: rooms only wait for enemies, see BaseRoom
	prop.killed.emit()
	var player: Player = get_tree().get_first_node_in_group("player")
	if player:
		player.earn_cash(prop.cash_reward)
	
	if prop.prop_model.has_method("explode"):
		# Get the current health of the prop (0 or less)
		# add intensity based on how much excess damage was dealt 
		var intensity = abs(prop.health.current_health) + default_intensity
		prop.prop_model.explode(intensity)
		
		# Flash the model WHITE, this way shards appear flashing as white
		prop.flash(0.25, Color.WHITE);
	
	get_tree().create_timer(despawn_time).timeout.connect(prop.queue_free)

func physics_update(_delta: float):
	if prop.is_on_floor():
		prop.velocity = Vector3.ZERO
