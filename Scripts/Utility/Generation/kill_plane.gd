class_name KillPlane
extends Area3D

## Kills any character that falls into it: the player, enemies and props. Place it under a room and
## scale it to cover the floor; the editor shows its box. A character that falls out of the room
## dies the normal way, so a fallen enemy still counts toward clearing the room.
## Watches the Player and Enemy layers (props are on the Enemy layer). Other bodies are left alone.

func _on_body_entered(body: Node3D) -> void:
	if body is Character and body.health and not body.health.is_dead():
		DebugUI.print(body.name + " fell into a kill plane")
		body.health.kill()
