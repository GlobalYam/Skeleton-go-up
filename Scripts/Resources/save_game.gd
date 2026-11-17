class_name SaveGame
extends Resource

const CURRENT_VERSION := 7
@export var version: int = 1
@export var player_stats: PlayerStats = PlayerStats.new()
@export var game_data: GameData = GameData.new()

func _init() -> void:
	version = CURRENT_VERSION
