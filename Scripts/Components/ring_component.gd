class_name RingComponent
extends Node

## The rings a character owns, their levels, and which are worn. Each worn ring adds its strategies
## to the StatsComponent once per level, in the META group, keyed by the ring's id. Rings are
## changed only in the hub, because the ring shop is the only thing that calls upgrade, equip and
## unequip. Kept apart from InventoryManager on purpose, see docs/rings.md

## Emitted after every change, once the stats are rebuilt
signal changed

const SLOT_COUNT := 5

## Ring id -> level, for every ring owned
var levels: Dictionary[String, int] = {}
## SLOT_COUNT entries, a ring id or "" for an empty slot
var slots: Array[String] = []
# The ids added to the StatsComponent by the last apply()
var _applied: Array[String] = []

@onready var stats: StatsComponent = StatsComponent.find_on(get_parent())

func _init() -> void:
	slots.resize(SLOT_COUNT)
	slots.fill("")

## 0 for a ring not owned
func get_level(ring: RingData) -> int:
	return levels.get(ring.id, 0)

## The slot a ring is worn in, or -1
func get_slot(ring: RingData) -> int:
	return slots.find(ring.id)

## The worn rings in slot order, null for an empty slot
func get_slotted() -> Array[RingData]:
	var out: Array[RingData] = []
	var catalog := RingCatalog.get_default()
	for id in slots:
		out.append(null if id.is_empty() else catalog.get_ring(id))
	return out

## Raises a ring's level by one. A ring owned for the first time goes in the first free slot.
## Does not take cash: the shop does that first
func upgrade(ring: RingData) -> bool:
	if ring == null:
		return false
	var first_time := not levels.has(ring.id)
	levels[ring.id] = get_level(ring) + 1
	if first_time and slots.has(""):
		slots[slots.find("")] = ring.id
	apply()
	return true

## Wears an owned ring in a slot. A ring already worn elsewhere moves, a ring in the slot comes off
func equip(ring: RingData, slot: int) -> bool:
	if ring == null or not levels.has(ring.id) \
			or slot < 0 or slot >= SLOT_COUNT:
		return false
	var current := get_slot(ring)
	if current != -1:
		slots[current] = ""
	slots[slot] = ring.id
	apply()
	return true

## Wears an owned ring in the first free slot. False if every slot is full
func equip_to_free_slot(ring: RingData) -> bool:
	if ring == null or get_slot(ring) != -1 or not slots.has(""):
		return false
	return equip(ring, slots.find(""))

func unequip(slot: int) -> bool:
	if slot < 0 or slot >= SLOT_COUNT or slots[slot].is_empty():
		return false
	slots[slot] = ""
	apply()
	return true

## Puts the worn rings' strategies in the StatsComponent, rebuilds once, then emits changed
func apply() -> void:
	if stats == null:
		return
	# Only the rings' own sources: other META sources, such as a weapon, stay
	for id in _applied:
		stats.remove_source(id)
	_applied.clear()
	for ring in get_slotted():
		if ring == null:
			continue
		var repeated: Array[Strategy] = []
		for i in get_level(ring):
			repeated.append_array(ring.strategies)
		stats.add_source(ring.id, repeated, StatsComponent.Group.META)
		_applied.append(ring.id)
	stats.rebuild()
	changed.emit()

## Copies the rings from a save. Ids not in the catalog are dropped with a warning. Does not apply
func restore(saved_levels: Dictionary, saved_slots: Array[String]) -> void:
	var catalog := RingCatalog.get_default()
	levels.clear()
	for id in saved_levels:
		if catalog.get_ring(str(id)) == null:
			push_warning("Save references unknown ring id: %s" % id)
			continue
		levels[str(id)] = int(saved_levels[id])
	slots.fill("")
	for i in mini(saved_slots.size(), SLOT_COUNT):
		if levels.has(saved_slots[i]) and not slots.has(saved_slots[i]):
			slots[i] = saved_slots[i]

## Finds the RingComponent among a character's direct children, or null if it has none
static func find_on(character: Node) -> RingComponent:
	for child in character.get_children():
		if child is RingComponent:
			return child
	return null
