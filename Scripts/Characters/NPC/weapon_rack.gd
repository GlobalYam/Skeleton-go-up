class_name WeaponRack
extends Node3D

## The hub's weapon rack: weapons are unlocked here once with cash, then taken and put back for
## free, like owned rings. Interacting opens the WeaponRackPanel. The weapons on the wall next to it
## are the look; this node is only the interact area. See docs/inventory.md

## The weapons on the rack and their unlock prices. Stock counts are not used
@export var stock: ShopStock
## Each weapon unlocked here multiplies the price of the next by this (base price x 2, x 4 ...), so
## new weapons come slower
@export var price_growth := 2.0

func _ready() -> void:
	var notice := NewItemsNotice.new()
	notice.name = "NewItemsNotice"
	add_child(notice)

## What unlocking the weapon of entry costs now: its base price, times price_growth for every
## weapon of this rack already unlocked. Fixed-price entries cost their base price and don't count
func price_of(entry: ShopStockEntry, player: Player) -> int:
	if entry.fixed_price:
		return maxi(1, entry.price)
	var unlocked := 0
	if player != null and stock != null:
		for other in stock.entries:
			if other != null and not other.fixed_price and other.item is WeaponItemData \
					and player.is_weapon_unlocked((other.item as WeaponItemData).id):
				unlocked += 1
	return maxi(1, roundi(maxi(1, entry.price) * pow(price_growth, unlocked)))

## For the NewItemsNotice: the locked weapons the player can unlock now
func affordable_item_ids(player: Player) -> Array[String]:
	var ids: Array[String] = []
	if stock == null:
		return ids
	for entry in stock.entries:
		if entry == null or not entry.item is WeaponItemData:
			continue
		var weapon := entry.item as WeaponItemData
		if not player.is_weapon_unlocked(weapon.id) and player.get_cash() >= price_of(entry, player):
			ids.append(weapon.id)
	return ids

func get_interaction_prompt() -> String:
	return "Weapon rack"

func on_interact() -> void:
	var game_ui := get_tree().get_first_node_in_group("game_ui") as GameUI
	if game_ui:
		game_ui.show_weapon_rack(self)
