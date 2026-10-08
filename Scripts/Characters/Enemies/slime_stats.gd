extends Resource
class_name SlimeStats

@export var base_max_health: float = 1.0
@export var base_move_speed: float = 10.0
@export var base_attack: float = 1.0
@export var base_attack_speed: float = 10.0
@export var base_attack_size: float = 1.0
@export var base_defence: float = 1.0
@export var base_crit_chance: float = 10.0
@export var base_crit_multi: float = 1.5
@export var base_iframes: int = 10
@export var base_life_steal: float = 0.0

var current_health: float = 0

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

func _ready():
	current_health += total_max_health
