class_name EquipmentSlot
enum Type {
	NONE,
	HAND,
	HEAD,
	CHEST,
	LEGS,
	SHOES,
	RING_1,
	RING_2,
	## Held items that are not weapons, such as the Bottle. Last, so the numbers saved in item
	## .tres files for the other slots stay the same
	OFF_HAND
}
const SLOT_NAMES: Array[String] = [
	"", "Main Hand", "Head", "Chest", "Legs", "Shoes", "Ring", "Ring", "Off-hand",
]
