class_name RoomBanner
extends Node3D

## Shows the type of room a door leads to. Place it by hand as a child of a door
## (Doors/DoorN), positioned however it looks right in that room.
## Hidden while the room still has enemies. When the room is cleared, BaseRoom calls
## show_room_type() on the banners under each door that gets a room, and the banner swaps
## its preview for the matching banner scene. Banners under a door that gets no room stay hidden.
## A door with no banners gives no information about where it leads.

## The banner scene shown for each room type. A type that is missing here shows no banner
@export var banners: Dictionary[RoomData.RoomType, PackedScene] = {
	RoomData.RoomType.COMBAT: preload("uid://cto2yvmotuw5u"), # combat_room_banner.tscn
	RoomData.RoomType.ELITE: preload("uid://danuhau7v0rfe"), # challenge_room_banner.tscn
	RoomData.RoomType.TREASURE: preload("uid://brepq8ykkbkfl"), # treasure_room_banner.tscn
	RoomData.RoomType.BOSS: preload("uid://rynow0m5fu0q"), # boss_room_banner.tscn
}

func _ready() -> void:
	hide()

func show_room_type(type: RoomData.RoomType) -> void:
	var scene: PackedScene = banners.get(type)
	if scene == null:
		hide()
		return
	# Replaces the editor preview (or an earlier banner) with the matching one
	for child in get_children():
		child.queue_free()
	add_child(scene.instantiate())
	show()
