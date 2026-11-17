class_name RingCatalog
extends Resource

## Every ring in the game, in shop order. A list rather than a folder scan, so an exported game
## finds the same rings as the editor. Adding a ring: make its RingData .tres, add it here

const PATH := "res://Resources/Rings/ring_catalog.tres"

@export var rings: Array[RingData] = []

static var _loaded: RingCatalog

## The game's catalog, loaded once
static func get_default() -> RingCatalog:
	if _loaded == null:
		_loaded = load(PATH) as RingCatalog
	return _loaded

## The ring with this id, or null
func get_ring(id: String) -> RingData:
	for ring in rings:
		if ring != null and ring.id == id:
			return ring
	return null
