class_name SaveMigration
extends RefCounted

static func migrate(save: SaveGame):
	if save == null:
		return
	if save.version < 7:
		_migrate_v6_to_v7(save.player_stats)
	save.version = SaveGame.CURRENT_VERSION

static func _migrate_v6_to_v7(stats: PlayerStats):
	if stats == null:
		return
	var equipped := stats.equipped_ids
	var stored := stats.storage_ids
	
	var single: Dictionary = {}
	var single_slots := {
		"HAND": 0,
		"CHEST": 2,
		"LEGS": 3,
		"SHOES": 4,
	}
	for key: String in single_slots:
		var id := _id_at(equipped, int(single_slots[key]))
		if not id.is_empty():
			single[key] = id
	stats.single_equipment_ids = single
	
	stats.hat_ids.clear()
	stats.equipped_hat_index = -1
	var worn_head := _id_at(equipped, int(EquipmentSlot.Type.HEAD))
	if not worn_head.is_empty():
		stats.hat_ids.append(worn_head)
		stats.equipped_hat_index = 0
	for id in stored:
		if id.is_empty():
			continue
		var data := ItemRegistery.get_item(id) as EquipmentData
		if data == null:
			push_warning("SaveMigration: unknown stored item id %s" % id)
			continue
		if data.equipment_slot_type == EquipmentSlot.Type.HEAD:
			stats.hat_ids.append(id)
	
	stats.ring_ids.clear()
	stats.equipped_ring_indices.clear()
	for slot_index in [
		int(EquipmentSlot.Type.RING_1),
		int(EquipmentSlot.Type.RING_2),
	]:
		var id := _id_at(equipped, slot_index)
		if id.is_empty():
			stats.equipped_ring_indices.append(-1)
			continue
		stats.ring_ids.append(id)
		stats.equipped_ring_indices.append(stats.ring_ids.size() - 1)
	
	for id in stored:
		if id.is_empty() or stats.ring_ids.size() >= 10:
			continue
		var data := ItemRegistery.get_item(id) as EquipmentData
		if data == null:
			push_warning("Save migration: unknown stored item id %s" % id)
			continue
		if data.equipment_slot_type in [
			EquipmentSlot.Type.RING_1,
			EquipmentSlot.Type.RING_2,
		]:
			stats.ring_ids.append(id)
	
	stats.recovery_pickup_ids.clear()
	for id in stored:
		if id.is_empty():
			continue
		var data := ItemRegistery.get_item(id) as EquipmentData
		if data == null:
			push_warning("Save migration: unknown stored item id %s" % id)
			continue
		if data.equipment_slot_type in [
			EquipmentSlot.Type.HAND,
			EquipmentSlot.Type.CHEST,
			EquipmentSlot.Type.LEGS,
			EquipmentSlot.Type.SHOES,
		]:
			stats.recovery_pickup_ids.append(id)

static func _id_at(ids: Array[String], index: int) -> String:
	return ids[index] if index >= 0 and index < ids.size() else ""
