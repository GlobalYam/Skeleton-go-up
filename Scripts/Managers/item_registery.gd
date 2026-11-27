extends Node

const ITEM_ROOT := "res://Resources/Items/"

var _items: Dictionary = { }
var _paths_by_id: Dictionary = { }
var _by_tag: Dictionary = { }
var _unknown_ids: PackedStringArray = []


func _ready() -> void:
	reload()
	_items.sort()
	for item in _items:
		print(item)


func reload() -> void:
	_items.clear()
	_paths_by_id.clear()
	_by_tag.clear()
	_unknown_ids.clear()

	var paths: Array[String] = []
	_collect(ITEM_ROOT, paths)
	paths.sort()

	for path in paths:
		_load_items(path)

	for tag in _by_tag:
		_by_tag[tag].sort_custom(
			func(a, b) -> bool:
				return a.id < b.id,
		)

	print("ItemRegistery: %d items, %d tags" % [_items.size(), _by_tag.size()])
	for tag in _by_tag:
		print("  tag %s: %d " % [tag, _by_tag[tag].size()])


func _collect(path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		push_warning("ItemRegistery: cannot open " + path)
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if entry.begins_with("."):
			entry = dir.get_next()
			continue
		entry = entry.trim_suffix(".remap")
		var full := path.path_join(entry)
		if dir.current_is_dir():
			_collect(full, out)
		else:
			var ext := entry.get_extension().to_lower()
			if ext == "tres" or ext == "res":
				out.append(full)
		entry = dir.get_next()
	dir.list_dir_end()


func _load_items(path: String) -> void:
	var res := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
	if not res is ItemData:
		return
	var item := res as ItemData

	if item.id.is_empty():
		push_warning("ItemRegistery: item at %s has no id, skipped" % path)
		return
	if _items.has(item.id):
		push_warning(
			"ItemRegistery: duplicate id '%s' at %s (kept %s)"
			% [item.id, path, _paths_by_id[item.id]]
		)
		return

	_items[item.id] = item
	_paths_by_id[item.id] = path

	for warning in item.get_loot_warnings():
		push_warning('ItemRegistery: %s : %s' % [item.id, warning])

	for tag in item.loot_tags:
		if String(tag).is_empty():
			continue
		if not _by_tag.has(tag):
			_by_tag[tag] = []
		_by_tag[tag].append(item)


func get_item(id: String) -> ItemData:
	return _items.get(id, null) as ItemData


func has_item(id: String) -> bool:
	return _items.has(id)


func get_count() -> int:
	return _items.size()


func get_all() -> Array[ItemData]:
	var out: Array[ItemData] = []
	for item in _items.values():
		out.append(item as ItemData)
	out.sort_custom(
		func(a: ItemData, b: ItemData) -> bool:
			return a.id < b.id,
	)
	return out


func get_ids() -> Array[String]:
	var out: Array[String] = []
	for id in _items.keys():
		out.append(String(id))
	out.sort()
	return out


func get_pool(tags: Array[StringName], match_all: bool = true) -> Array[ItemData]:
	if tags.is_empty():
		return get_all()

	if tags.size() == 1 and match_all:
		var bucket: Array = _by_tag.get(tags[0], [])
		var fast_out: Array[ItemData] = []
		for item in bucket:
			fast_out.append(item as ItemData)
		return fast_out

	var out: Array[ItemData] = []
	for item in get_all():
		var matches := 0
		for tag in tags:
			if item.loot_tags.has(tag):
				matches += 1
		var ok := matches == tags.size() if match_all else matches > 0
		if ok:
			out.append(item)
	return out


func pick_weighted(
	pool: Array[ItemData],
	count: int,
	rng: RandomNumberGenerator,
	exclude_ids: Array[String] = [],
) -> Array[ItemData]:
	var remaining: Array[ItemData] = []
	for item in pool:
		if item == null or item.loot_weight <= 0.0 or item.id in exclude_ids:
			continue
		remaining.append(item)

	var out: Array[ItemData] = []
	while out.size() < count and not remaining.is_empty():
		var total := 0.0
		for item in remaining:
			total += item.loot_weight
		if total <= 0.0:
			break

		var roll := rng.randf() * total
		var index := remaining.size() - 1
		for i in remaining.size():
			roll -= remaining[i].loot_weight
			if roll <= 0.0:
				index = i
				break
		out.append(remaining[index])
		remaining.remove_at(index)
	return out


func get_unknown_ids() -> PackedStringArray:
	return _unknown_ids
