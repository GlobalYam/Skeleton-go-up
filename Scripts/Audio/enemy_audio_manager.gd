class_name EnemyAudioManager
extends Node3D

var enemy: Enemy


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	enemy = get_parent().character
	


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
