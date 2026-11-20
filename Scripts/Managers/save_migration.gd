class_name SaveMigration
extends RefCounted

static func migrate(save: SaveGame):
	if save == null:
		return
	if save.version < 7:
		_migrate_v6_to_v7(save.player_stats)
	if save.version < 8:
		_migrate_v7_to_v8(save.player_stats)
	save.version = SaveGame.CURRENT_VERSION

static func _migrate_v6_to_v7(stats: PlayerStats):
	if stats == null:
		return
	var equipped := stats.equipped_ids
	var stored := stats.storage_ids
	
	var single: Dictionary = {}
	var single_slots := {
		"HAND": 0,
		"HEAD": 1,
		"CHEST": 2,
		"LEGS": 3,
		"SHOES": 4,
	}
	for key: String in single_slots:
		var id := _id_at(equipped, int(single_slots[key]))
		if not id.is_empty():
			single[key] = id
	stats.single_equipment_ids = single

	# Head is a normal single-item slot now.
	stats.hat_ids.clear()
	stats.equipped_hat_index = -1

	# Old inventory ring items are obsolete. Rings are RingData bought in the ring
	# shop now, so old equipped/stored ring ids are dropped with a warning.
	for slot_index in [
		int(EquipmentSlot.Type.RING_1),
		int(EquipmentSlot.Type.RING_2),
	]:
		var id := _id_at(equipped, slot_index)
		if not id.is_empty():
			push_warning("SaveMigration: old equipped ring '%s' discarded" % id)

	stats.recovery_pickup_ids.clear()
	for id in stored:
		if id.is_empty():
			continue
		var data := ItemRegistery.get_item(id) as EquipmentData
		if data == null:
			push_warning("Save migration: unknown stored item id %s" % id)
			continue
		if data.equipment_slot_type == EquipmentSlot.Type.HEAD:
			# Older saves could store several hats. Head is now one slot: keep
			# the first spare only if nothing is worn there.
			if not stats.single_equipment_ids.has("HEAD"):
				stats.single_equipment_ids["HEAD"] = id
			else:
				push_warning("SaveMigration: extra stored hat '%s' discarded" % id)
			continue
		if data.equipment_slot_type in [
			EquipmentSlot.Type.RING_1,
			EquipmentSlot.Type.RING_2,
		]:
			push_warning("SaveMigration: old stored ring '%s' discarded" % id)
			continue
		if data.equipment_slot_type in [
			EquipmentSlot.Type.HAND,
			EquipmentSlot.Type.CHEST,
			EquipmentSlot.Type.LEGS,
			EquipmentSlot.Type.SHOES,
		]:
			stats.recovery_pickup_ids.append(id)

static func _migrate_v7_to_v8(stats: PlayerStats) -> void:
	if stats == null:
		return
	# v7 items had fixed authored stats only. Leave item_rolls empty so those
	# items keep their authored values instead of being rerolled on load.
	# New items created after this version always write their roll.
	if not (stats.item_rolls is Dictionary):
		stats.item_rolls = {}



static func _id_at(ids: Array[String], index: int) -> String:
	return ids[index] if index >= 0 and index < ids.size() else ""
