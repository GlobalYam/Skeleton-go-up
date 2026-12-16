class_name CharacterStats
extends Resource

## One stat sheet: a number for each stat a character or prop has. A StatsComponent holds two of
## these, the starting numbers (base, a shared .tres that nothing writes to) and the numbers after
## every strategy ran (total, what gameplay reads). See docs/character-plan.md
## Every int or float export here is a stat. Adding a stat is adding an export: the stat sheet,
## tooltips, StatBonusStrategy's list of fields and the save all read the list from stat_names()
## The defaults below are a rough default enemy, so a new enemy's .tres only needs the stats it
## changes. The player's numbers are all written out in average_skeleton.tres

@export var max_health: float = 1.0
@export var move_speed: float = 5.0
@export var attack: float = 1.0
## Adds to weapon damage in proportion to the weapon's WeaponData.strength_scaling, so heavy weapons
## gain more from it than fast ones. Raised by the Ring of Strength. attack is added flat to any weapon
@export var strength: float = 0.0
## Percent more damage on every hit, 0 for none. Multiplies the weapon's whole damage (weapon damage,
## attack and strength together), see Weapon.get_damage(). Raised on enemies by EnemyScalingStrategy
@export var damage_percent: float = 0.0
## Percent more attacks, 0 for normal speed. Shortens the weapon's cooldown, see Weapon.get_cooldown().
## Does not change how fast an attack travels, that is attack_velocity
@export var attack_speed: float = 0.0
## Metres per second added to the weapon's own WeaponData.attack_velocity, 0 for none.
## Does not change how often the weapon attacks, that is attack_speed
@export var attack_velocity: float = 0.0
## Multiplies the size of the weapon's attack, 1 for the weapon's own size
@export var attack_size: float = 1.0
@export var defence: float = 1.0
@export var crit_chance: float = 10.0
@export var crit_multi: float = 1.5
@export var iframes: int = 10
@export var life_steal: float = 0.0
## Gold gain: each point adds the kill's base reward once more (Player.get_kill_coins). Raised by the Ring of Greed,
## see docs/rings.md
@export var cash_gain: float = 0.0
## Multiplies how big the character is, 1 for its own size. On enemies it scales the model and the
## collision shape from the enemy's feet (Enemy._apply_body_size). Attacks stay at the same height,
## so a big enemy still hits the player; how big they are is its own stat, attack_size. Meant for
## bosses: a StatMultiplyStrategy with multiplier 2 makes an enemy twice as big
@export var body_size: float = 1.0
## Damage shrugged off before a hit staggers. Smaller hits add up until they reach it.
## 0 means every hit staggers
@export var stance: float = 0.0

@export_group("Attack timing")
## Only read by enemies without a Weapon, such as the gargoyle. Everyone else takes windup and
## recovery from their WeaponData (chunk W1). Kept as stats because the save holds the whole sheet
## Seconds the character winds up before it strikes, the player's chance to get out of the way.
## The attack animation is sped up or slowed down so its strike point lands at the end of this time
@export var windup_time: float = 0.5
## Seconds the character stands still after striking, before it starts chasing again.
## The rest of the attack animation is sped up or slowed down to end with this time
@export var recovery_time: float = 0.5


## Shown as a percentage in the stat sheet and tooltips
const PERCENT_KEYS: Array[StringName] = [&"attack_speed", &"crit_chance", &"damage_percent"]

static var _stat_names: Array[StringName] = []

## Every stat, in the order they are declared above. Read from this script's own exports, so
## subclasses such as PlayerStats add none
static func stat_names() -> Array[StringName]:
	if _stat_names.is_empty():
		for property in (CharacterStats as Script).get_script_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.type in [TYPE_INT, TYPE_FLOAT]:
				_stat_names.append(StringName(property.name))
	return _stat_names

## Copies every stat from another sheet
func copy_from(other: CharacterStats) -> void:
	for key in stat_names():
		set(key, other.get(key))

static func get_stat_label(key: StringName) -> String:
	var words := String(key).split("_")
	for i in words.size():
		words[i] = words[i].capitalize()
	return " ".join(words)

static func format_signed(amount: float) -> String:
	var amount_snapped := snappedf(amount, 0.1)
	return "%+d" % int(amount_snapped) if amount_snapped == floorf(amount_snapped) else "%+.01f" % amount_snapped

static func format_key_value(key: StringName, amount: float) -> String:
	return "%+0.1f%%" % amount if key in PERCENT_KEYS else format_signed(amount)
