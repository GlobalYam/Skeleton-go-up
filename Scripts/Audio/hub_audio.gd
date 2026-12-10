extends Node3D

## Starts the hub song. While the player's intro plays, the intro starts it instead, at the landing
## (PlayerIntro._start_music())

func _ready() -> void:
	# The player is added after the hub is ready; its intro has started by the next frame
	await get_tree().process_frame
	var player := get_tree().get_first_node_in_group("player") as Player
	if player and player.intro_playing:
		return
	var song := AudioManager.get_managed_player("hub_song")
	if song:
		song.play()
