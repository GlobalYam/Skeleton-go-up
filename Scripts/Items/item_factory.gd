class_name ItemFactory
extends RefCounted


const RANDOM_SEED := -1

static func create(data: ItemData, rng: RandomNumberGenerator = null) -> InventoryItem:
	var item := InventoryItem.new(data)
	if data == null:
		return item
	
	var ranges := get_ranges_for(data)
	if ranges.is_empty():
		return item
	
	var base_rng := rng if rng != null else make_rng()
	var item_seed := int(base_rng.randi())
	var roll_rng := make_rng(item_seed)
	
	item.roll_seed = item_seed
	item.rolled_stats = roll_stats(ranges, roll_rng)
	
	if not item.rolled_stats.is_empty():
		item.quantity = 1
	return item

static func roll_stats(ranges: Array[StatRollRange], rng: RandomNumberGenerator) -> Dictionary:
	var out: Dictionary = {}
	for range_res in ranges:
		if range_res == null or String(range_res.stat).is_empty():
			continue
		out[range_res.stat] = range_res.roll(rng)
	return out
	

static func make_rng(seed_value: int = RANDOM_SEED) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	if seed_value == RANDOM_SEED:
		rng.randomize()
	else:
		rng.seed = seed_value
	return rng

static func reroll(item: InventoryItem, seed_value: int = RANDOM_SEED) -> void:
	if item == null or item.data == null:
		return
	var ranges := get_ranges_for(item.data)
	if ranges.is_empty():
		return
	var item_seed := seed_value
	if item_seed == RANDOM_SEED:
		item_seed = int(make_rng().randi())
	var rng := make_rng(item_seed)
	item.roll_seed = item_seed
	item.rolled_stats = roll_stats(ranges, rng)
	item.clear_roll_cache()

static func get_ranges_for(data: ItemData) -> Array[StatRollRange]:
	if data == null:
		return []
	return data.stat_rolls

static func pick_room_items(room: RoomData, count: int, rng: RandomNumberGenerator = null) -> Array[ItemData]:
	if room == null or count <= 0:
		return []
	
	var roll_rng := rng if rng != null else make_rng()
	
	if not room.loot_tags.is_empty():
		var pool = ItemRegistery.get_pool(room.loot_tags, room.loot_tags_match_all)
		return ItemRegistery.pick_weighted(pool, count, roll_rng, room.loot_exclude_ids)
	
	var copy: Array[ItemData] = []
	for item in room.loot_table:
		if item == null or item.id in room.loot_exclude_ids:
			continue
		if not copy.has(item):
			copy.append(item)
	
	for i in range(copy.size() - 1, 0, -1):
		var j := roll_rng.randi_range(0, i)
		var swap := copy[i]
		copy[i] = copy[j]
		copy[j] = swap
	
	var out: Array[ItemData] = []
	for i in mini(count, copy.size()):
		out.append(copy[i]) 
	return out
