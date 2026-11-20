extends Node

const ITEM_ROOT := "res://Resources/Items/"

var _items: Dictionary = {}
var _unknown_ids: PackedStringArray = []

func _ready() -> void:
	_scan(ITEM_ROOT)
	print("ItemRegistry: %d items" % _items.size())

func register(item: ItemData) -> void:
	if item == null or item.id.is_empty():
		push_warning("ItemRegistry: item with no id: " + str(item))
		return
	if _items.has(item.id):
		push_warning("ItemRegistry: duplicate item id: " + item.id)
		return
	_items[item.id] = item

func get_item(id: String) -> ItemData:
	return _items.get(id, null) as ItemData

func get_pool(aa, aas):
	pass

func has_item(id: String) -> bool:
	return _items.has(id)

func get_unknown_ids() -> PackedStringArray:
	return _unknown_ids

func _scan(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		push_warning("ItemRegistry: cannot open " + path)
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		# Exported games keep converted resources as "name.tres.remap"; loading "name.tres" still works
		entry = entry.trim_suffix(".remap")
		var full := path.path_join(entry)
		if dir.current_is_dir():
			if not entry.begins_with("."):
				_scan(full)
		elif entry.get_extension().to_lower() == "tres":
			var res := ResourceLoader.load(full, "", ResourceLoader.CACHE_MODE_IGNORE)
			if res is ItemData:
				register(res as ItemData)
		entry = dir.get_next()
	dir.list_dir_end()
