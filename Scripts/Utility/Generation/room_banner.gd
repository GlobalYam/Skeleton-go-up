class_name RoomBanner
extends Node3D

## Shows the type of room a door leads to. Place it by hand as a child of a door
## (Doors/DoorN), positioned however it looks right in that room.
## Starts as a plain banner rolled up on its rod. When the room is cleared, BaseRoom calls
## show_room_type() on the banners under each door that gets a room: the plain banner is swapped
## for the matching one, which starts rolled up and unrolls. Banners under a door that gets no
## room stay plain and rolled up. A door with no banners gives no information about where it leads.

## The banner scene shown for each room type. A type missing here keeps the plain banner rolled up
@export var banners: Dictionary[RoomData.RoomType, PackedScene] = {
	RoomData.RoomType.COMBAT: preload("uid://cto2yvmotuw5u"), # combat_room_banner.tscn
	RoomData.RoomType.ELITE: preload("uid://danuhau7v0rfe"), # challenge_room_banner.tscn
	RoomData.RoomType.TREASURE: preload("uid://brepq8ykkbkfl"), # treasure_room_banner.tscn
	RoomData.RoomType.BOSS: preload("uid://rynow0m5fu0q"), # boss_room_banner.tscn
}

## The banner model's animation that unrolls it. Its first frame is rolled up, its last fully open
@export var unroll_animation := "open_anim_"

func _ready() -> void:
	# The plain banner waits rolled up. In the editor it shows open, which helps placing it
	for child in get_children():
		var player := _find_player(child)
		if player and player.has_animation(unroll_animation):
			player.play(unroll_animation)
			player.seek(0.0, true)
			player.pause()

func show_room_type(type: RoomData.RoomType) -> void:
	var scene: PackedScene = banners.get(type)
	if scene == null:
		return
	# Replaces the plain banner with the matching one, which unrolls from its first frame
	for child in get_children():
		child.queue_free()
	var banner := scene.instantiate()
	add_child(banner)
	var player := _find_player(banner)
	if player and player.has_animation(unroll_animation):
		player.play(unroll_animation)

func _find_player(banner: Node) -> AnimationPlayer:
	return banner.find_children("*", "AnimationPlayer", true, false).pop_front()
