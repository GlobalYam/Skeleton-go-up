class_name PlayerStats
extends Resource


#NOTE: If adding new stats, remember to put them in the 
#populate_save_data() function in player_script.gd and to equipment_data.gd

@export var base_max_health: float = 6.0
@export var base_move_speed: float = 10.0
@export var base_attack: float = 1.0
@export var base_attack_speed: float = 10.0
@export var base_attack_size: float = 1.0
@export var base_defence: float = 1.0
@export var base_crit_chance: float = 10.0
@export var base_crit_multi: float = 1.5
@export var base_iframes: int = 10
@export var base_life_steal: float = 0.0

@export var cash: int = 0

@export var inventory: Array[EquipmentData] = []
@export var equipped_ids: Array[String] = []
@export var storage_ids: Array[String] = []


const STAT_ORDER: Array[StringName] = [
	&"max_health", &"move_speed", &"attack", &"attack_speed", &"attack_size",
	&"defence", &"crit_chance", &"crit_multi", &"iframes", &"life_steal",
]
const PERCENT_KEYS: Array[StringName] = [&"move_speed", &"crit_chance"]

var bonus_max_health: float = 0.0
var bonus_move_speed: float = 0.0
var bonus_attack: float = 0.0
var bonus_attack_speed: float = 0.0
var bonus_attack_size: float = 0.0
var bonus_defence: float = 0.0
var bonus_crit_chance: float = 0.0
var bonus_crit_multi: float = 0.0
var bonus_iframes: int = 0
var bonus_life_steal: float = 0.0

# Emits changed so the HUD can follow the player's health
var current_health: float = 0:
	set(value):
		current_health = value
		emit_changed()


var total_max_health: float:
	get: return base_max_health + bonus_max_health

var total_move_speed: float:
	get: return base_move_speed + bonus_move_speed

var total_attack: float: 
	get: return base_attack + bonus_attack

var total_attack_speed: float:
	get: return base_attack_speed + bonus_attack_speed

var total_attack_size: float:
	get: return base_attack_size + bonus_attack_size

var total_defence: float:
	get: return base_defence + bonus_defence

var total_crit_chance: float:
	get: return base_crit_chance + bonus_crit_chance

var total_crit_multi: float:
	get: return base_crit_multi + bonus_crit_multi

var total_iframes: int:
	get: return base_iframes + bonus_iframes

var total_life_steal: float:
	get: return base_life_steal + bonus_life_steal

## A stack of an equipped item gives its bonuses once per item in the stack.
## Placeholder: multiplying by the stack size stands in until items carry effects. Each item will
## then exist on its own and add its own effects, see docs/stats-plan.md
func update_equipment_bonuses(equipped_items: Array[InventoryItem]) -> void:
	bonus_max_health = 0.0
	bonus_move_speed = 0.0
	bonus_attack = 0.0
	bonus_attack_speed = 0.0
	bonus_attack_size = 0.0
	bonus_defence = 0.0
	bonus_crit_chance = 0.0
	bonus_crit_multi = 0.0
	bonus_iframes = 0
	bonus_life_steal = 0.0
	
	for stack in equipped_items:
		var item := stack.data as EquipmentData if stack else null
		if item:
			bonus_max_health += item.bonus_max_health * stack.quantity
			bonus_move_speed += item.bonus_move_speed * stack.quantity
			bonus_attack += item.bonus_attack * stack.quantity
			bonus_attack_speed += item.bonus_attack_speed * stack.quantity
			bonus_attack_size += item.bonus_attack_size * stack.quantity
			bonus_defence += item.bonus_defence * stack.quantity
			bonus_crit_chance += item.bonus_crit_chance * stack.quantity
			bonus_crit_multi += item.bonus_crit_multi * stack.quantity
			bonus_iframes += item.bonus_iframes * stack.quantity
			bonus_life_steal += item.bonus_life_steal * stack.quantity
	emit_changed()

static func get_stat_label(key: StringName) -> String:
	var words := String(key).split("_")
	for i in words.size():
		words[i] = words[i].capitalize()
	return " ".join(words)

func get_value(key: StringName) -> float:
	return float(get("total_" + key))

func get_bonus(key: StringName) -> float:
	return float(get("bonus_" + key))

static func format_signed(amount: float) -> String:
	var amount_snapped := snappedf(amount, 0.1)
	return "%+d" % int(amount_snapped) if amount_snapped == floorf(amount_snapped) else "%+.01f" % amount_snapped

static func format_key_value(key: StringName, amount: float) -> String:
	return "%+0.1f%%" % amount if key in PERCENT_KEYS else format_signed(amount) 
