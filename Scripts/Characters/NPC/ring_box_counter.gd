class_name RingBoxCounter
extends Node3D

## The interactable spot at the ring box: made by its RingShop, opens that shop

var shop: RingShop

func _ready() -> void:
	var notice := NewItemsNotice.new()
	notice.name = "NewItemsNotice"
	notice.height = 1.0
	add_child(notice)

## For the NewItemsNotice: the rings the player can buy or upgrade now
func affordable_item_ids(player: Player) -> Array[String]:
	var ids: Array[String] = []
	var catalog := RingCatalog.get_default()
	if catalog == null or player.rings == null:
		return ids
	for ring in catalog.rings:
		if ring == null:
			continue
		var level := player.rings.get_level(ring)
		if player.get_cash() >= ring.get_price(level):
			# The level is part of the id, so an affordable upgrade counts as new
			ids.append("%s:%d" % [ring.resource_path, level])
	return ids

func get_interaction_prompt() -> String:
	return "Rings"

func on_interact() -> void:
	if shop != null:
		shop.open_ring_shop()
