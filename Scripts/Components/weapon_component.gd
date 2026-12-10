extends Node
class_name Weapon

## Makes a character's attacks from one WeaponData. Times its own cooldown, so several weapons on
## one character never block each other. See docs/character-plan.md
## The character's own attack (innate) is always kept. A held weapon (equipped) replaces it while
## held; taking the weapon away goes back to the innate attack

## The character's own attack, used when nothing is held: player_unarmed, bat_unarmed. Never cleared
@export var innate: WeaponData
## The cooldown never goes below this, however high attack speed gets
@export var min_cooldown := 0.1
## Metres above the wielder's origin where its attacks appear. Lower for short wielders that
## swing low, such as the lil guy's knight and rogue
@export var attack_height := Attack.DEFAULT_HEIGHT
## Mirrors the swing sprite (flip_v) to match a right-handed swing animation: on for the player.
## The sprites are drawn for the other hand, so left-handed wielders (the lil guys) leave it off
@export var mirror_swing := false

## Every enemy weapon attack is this colour, whatever weapon it holds, so the player can always tell
## enemy attacks apart. The player's attacks use the weapon's own attack_tint
const ENEMY_ATTACK_TINT := Color(1, 0.25, 0.25)

@onready var source: Character = get_owner()

## The held weapon, null when unarmed. Set through set_weapon()
var equipped: WeaponData
## The weapon attacks are made with: the held one, or the innate one when nothing is held
var data: WeaponData:
	get:
		return equipped if equipped != null else innate

## Seconds left before the next attack
var cooldown_left := 0.0
var can_attack: bool:
	get:
		return cooldown_left <= 0.0

func _physics_process(delta: float) -> void:
	if cooldown_left > 0.0:
		cooldown_left -= delta

## Holds a weapon, or goes back to the innate attack with null. The cooldown already running is kept,
## so swapping weapons never skips it
func set_weapon(new_weapon: WeaponData) -> void:
	equipped = new_weapon

## Seconds between attacks: the weapon's recovery, shortened by the character's attack speed (a
## percent, 0 for normal speed), never below min_cooldown
func get_cooldown() -> float:
	if data == null:
		return min_cooldown
	var attack_speed := 0.0
	if source and source.stats:
		attack_speed = source.stats.total.attack_speed
	return maxf(min_cooldown, data.recovery_time / (1.0 + attack_speed / 100.0))

## Damage of one hit before strategies and crits: the weapon's, plus what items add to the attack stat,
## plus strength times the weapon's scaling. The base attack on the stat sheet is not used: weapons own
## the base damage, and old saves still hold an attack of 1.
## Never below 1, so a negative attack bonus (the Crown's -1) can't leave bare hands doing nothing
func get_damage() -> float:
	if data == null:
		return 0.0
	var damage := data.damage + source.stats.get_bonus(&"attack") \
			+ source.stats.total.strength * data.strength_scaling
	# Whole numbers only, rounded to the nearest
	return maxf(1.0, roundf(damage * (1.0 + source.stats.total.damage_percent / 100.0)))

## How far from the wielder an attack can hit, in metres: where the hitbox spawns, plus the front
## half of its length, plus how far it travels in its lifetime. The wielder's own velocity is left
## out, enemies stand still when they strike
## The attack_size stat, never below MIN_ATTACK_SIZE: items can take it under 0 (the brown Backpack)
func get_size_multiplier() -> float:
	return maxf(source.stats.total.attack_size, MIN_ATTACK_SIZE)

## The smallest attack_size multiplier an attack gets
const MIN_ATTACK_SIZE := 0.25

func get_reach() -> float:
	if data == null:
		return 0.0
	var length := data.attack_size.y * get_size_multiplier() \
			* AttackFrames.scale_of(data.swing_frames)
	var travel_speed := data.attack_velocity + source.stats.total.attack_velocity
	return data.attack_distance + length / 2.0 + travel_speed * data.attack_lifetime

## direction is the world-space direction the wielder wants to attack in, only the horizontal part is used.
## Falls back to the wielder's forward (-Z) if no direction is given
func attack(direction := Vector3.ZERO) -> void:
	if not can_attack:
		return
	if data == null:
		push_warning("Weapon on %s has no WeaponData" % source.name)
		return
	cooldown_left = get_cooldown()

	var forward := Vector3(direction.x, 0, direction.z)
	if forward.is_zero_approx():
		forward = -source.global_basis.z
		forward.y = 0
	forward = forward.normalized()

	var spawned_attack := Attack.create()
	spawned_attack.source = source
	spawned_attack.damage = get_damage()
	spawned_attack.crit_chance = source.stats.total.crit_chance
	spawned_attack.cooldown = get_cooldown()
	spawned_attack.size = data.attack_size * get_size_multiplier()
	spawned_attack.lifetime = data.attack_lifetime
	spawned_attack.expire_on_walls = data.expire_on_walls
	spawned_attack.inherit_velocity = data.inherit_velocity
	# Copies, so an item swapped mid-swing never changes an attack already in the air
	spawned_attack.strategies = source.stats.get_attack_strategies()
	spawned_attack.strategies.append_array(data.strategies)

	# Added to the level, not the wielder, so it stays where it spawned and is freed with the level
	spawned_attack.launch(GameManager.spawn_parent(self), source.global_position \
			+ forward * data.attack_distance + Vector3.UP * attack_height, forward)
	if data.swing_frames:
		spawned_attack.set_swing_frames(data.swing_frames)
	var from_enemy := source.is_in_group("enemy")
	spawned_attack.swing.modulate = ENEMY_ATTACK_TINT if from_enemy else data.attack_tint
	spawned_attack.swing.flip_v = mirror_swing

	# Travel speed only: the attack_velocity stat is flat m/s added to the weapon's own, attack_speed is not involved
	var travel_speed := data.attack_velocity + source.stats.total.attack_velocity
	spawned_attack.travel(forward * travel_speed)

	for strategy in spawned_attack.strategies:
		strategy.on_spawn(spawned_attack)
	# Again after the strategies: an item's AttackTintStrategy (the knight's purple helmet) must not
	# recolour an enemy's attack. Set before them too, so trails take the red
	if from_enemy:
		spawned_attack.swing.modulate = ENEMY_ATTACK_TINT
	DebugUI.print("Attack Confirm")
