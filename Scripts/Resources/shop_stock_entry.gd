class_name ShopStockEntry
extends Resource

@export var item: ItemData
@export_range(1, 999999, 1) var price: int = 1

## -1 means unlimited stock.
@export_range(-1, 999999, 1) var stock: int = -1
