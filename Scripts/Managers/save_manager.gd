extends Node


const SAVE_PATH_FORMAT := "user://save_slot_%d.tres"

var current_save: SaveGame = SaveGame.new()


func save_game(slot: int) -> bool:
	# I think this is not needed as the stats change straight in the PlayerStats
	##Populate Player Data
	#var player = get_tree().get_first_node_in_group("player")
	#if player and player.has_method("populate_save_data"):
		##player.populate_save_data(current_save.player_stats)
		#print("Saved player stats")
	#Populate Game Data
	var game_manager = get_tree().get_first_node_in_group("game_manager")
	if game_manager and game_manager.has_method("populate_save_data"):
		game_manager.populate_save_data(current_save.game_data)
	
	#Write save
	var file_path = SAVE_PATH_FORMAT % slot
	var error = ResourceSaver.save(current_save, file_path)
	if error == OK:
		print("Game Saved to ", file_path)
		return true
	else:
		push_error("Failed to save game: ", error)
		return false


func load_game(slot: int) -> bool:
	var file_path = SAVE_PATH_FORMAT % slot
	if not ResourceLoader.exists(file_path):
		push_warning("Savefile doesnt exist at: ", file_path)
		return false
	
	var loaded_resource = ResourceLoader.load(file_path, "", ResourceLoader.CACHE_MODE_REPLACE)
	if loaded_resource is SaveGame:
		current_save = loaded_resource
		
		#Load Player Data
		var player = get_tree().get_first_node_in_group("player")
		if player and player.has_method("load_from_save_data"):
			player.load_from_save_data(current_save.player_stats)
			print("loaded player stats")
		#Load Game Data
		var game_manager = get_tree().get_first_node_in_group("game_manager")
		if game_manager and game_manager.has_method("load_from_save_data"):
			game_manager.load_from_save_data(current_save.game_data)
		print("Game loaded succefully from ", file_path)
		return true
		
	push_warning("Something failed")
	return false
