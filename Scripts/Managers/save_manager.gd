extends Node


const SAVE_PATH_FORMAT := "user://save_slot_%d.tres"

var current_save: SaveGame = SaveGame.new()


func save_game(slot: int = 1) -> bool:
	#Populate Player Data
	var snapshot := SaveGame.new()
	snapshot.version = SaveGame.CURRENT_VERSION
	var player = get_tree().get_first_node_in_group("player")
	if player and player.has_method("populate_save_data"):
		player.populate_save_data(snapshot.player_stats)
		print("Saved player stats")
	#Populate Game Data
	var game_manager = get_tree().get_first_node_in_group("game_manager")
	if game_manager and game_manager.has_method("populate_save_data"):
		game_manager.populate_save_data(snapshot.game_data)
	
	current_save = snapshot
	return ResourceSaver.save(snapshot, SAVE_PATH_FORMAT % slot) == OK



func load_game(slot: int) -> bool:
	var file_path := SAVE_PATH_FORMAT % slot
	if not ResourceLoader.exists(file_path):
		push_warning("No save at: ", file_path)
		return false
	
	var res: SaveGame = ResourceLoader.load(file_path, "", ResourceLoader.CACHE_MODE_REPLACE)
	if not res is SaveGame:
		push_warning("Not a SaveGame: ", file_path)
		return false
	
	if res.version > SaveGame.CURRENT_VERSION:
		push_warning("Save at %s is version %d, newer than %d — discarding"
			% [file_path, res.version, SaveGame.CURRENT_VERSION])
		return false
	
	if res.version < SaveGame.CURRENT_VERSION:
		var old_version := res.version
		SaveMigration.migrate(res)
		push_warning("Migrated save at %s from version %d to %d"
			% [file_path, old_version, SaveGame.CURRENT_VERSION])
	current_save = res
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
