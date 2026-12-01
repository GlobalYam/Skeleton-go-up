class_name RingData
extends Resource

## One ring: what one level of it does, how it looks at each tier and what the next level costs.
## Levels have no cap. Every level adds strategies once more; the look changes every
## levels_per_tier levels until the tiers run out. See docs/rings.md
## Listed in Resources/Rings/ring_catalog.tres, which is how the shop and the save find it

## Unique save key. Do not rename once rings are saved
@export var id: String = ""
@export var ring_name: String = ""
@export_multiline var description: String = ""
## What one level does. Repeated once per level
@export var strategies: Array[Strategy] = []

@export_group("Look")
## The sprite per tier. The last one is kept for every tier after it
@export var tier_icons: Array[Texture2D] = []
## The 3D models of every tier in one scene: its children are the tiers in order, whichever of them
## are hidden. The last one is kept for every tier after it. Empty: the sprite is shown
@export var model: PackedScene
@export var levels_per_tier: int = 10

@export_group("Price")
## Price of the first level
@export var base_price: int = 5
## Each level costs this much times the one before
@export var price_growth: float = 1.15

## The tier a level shows: 0 for levels 1 to levels_per_tier (and for level 0, not owned yet)
func get_tier(level: int) -> int:
	return maxi(0, level - 1) / maxi(1, levels_per_tier)

## The picture for a level: a render of the tier's model, or the tier's sprite without a model.
## The last tier's look is kept once the tiers run out. Null if the ring has neither
func get_icon(level: int) -> Texture2D:
	var sprite: Texture2D = null
	if not tier_icons.is_empty():
		sprite = tier_icons[mini(get_tier(level), tier_icons.size() - 1)]
	return ItemRender.icon_for_scene(model, sprite, get_tier(level))

## The price of going from level to level + 1
func get_price(level: int) -> int:
	return maxi(1, roundi(base_price * pow(price_growth, level)))

## The effect of the given number of levels as text, one line per stat, such as "Attack +0.3"
func describe_levels(levels: int) -> String:
	var lines: PackedStringArray = []
	for strategy in strategies:
		var bonus := strategy as StatBonusStrategy
		if bonus == null:
			continue
		var bonuses := bonus.get_bonuses()
		for key: StringName in bonuses:
			lines.append("%s %s" % [CharacterStats.get_stat_label(key),
				CharacterStats.format_key_value(key, float(bonuses[key]) * levels)])
	return "\n".join(lines)
