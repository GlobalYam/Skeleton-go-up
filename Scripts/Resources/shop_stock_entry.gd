class_name ShopStockEntry
extends Resource

@export var item: ItemData
@export_range(1, 999999, 1) var price: int = 1
## Weapon rack only: always costs price, and unlocking it doesn't raise the other weapons' prices
## (WeaponRack.price_growth). For cheap starter weapons such as the Training sword
@export var fixed_price := false

## -1 means unlimited stock.
@export_range(-1, 999999, 1) var stock: int = -1
