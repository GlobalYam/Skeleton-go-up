extends RefCounted

## Scenes that are created during play rather than placed in a level. LoadingScreen loads and
## instantiates each one once at game start, so their resources, materials and rendering pipelines
## are ready before the first kill, drop, attack or room.
##
## The paths are strings on purpose: this script is parsed at startup, and preloading every scene
## here would pull them (and their dependencies) in before the loading screen can show progress.
## A scene that no longer exists only logs a warning in LoadingScreen.

const SCENE_PATHS := [
	# Combat effects
	"res://Scenes/Dynamics/Attack.tscn",
	"res://Scenes/Dynamics/crit_crackle.tscn",
	"res://Scenes/Dynamics/fireball_3d.tscn",
	"res://Scenes/Dynamics/damage_circle.tscn",
	"res://Scenes/Dynamics/bleed_drip.tscn",
	"res://Scenes/Dynamics/crackle_trail.tscn",
	"res://Scenes/Dynamics/duck_trail.tscn",
	"res://Scenes/Dynamics/duck_attack_model.tscn",
	# Condition visuals (ConditionData.visual), shown when a condition starts
	"res://Scenes/Dynamics/curse_smoke.tscn",
	"res://Scenes/Dynamics/dark_smoke.tscn",
	"res://Scenes/Dynamics/landing_dust.tscn",
	"res://Scenes/Dynamics/Conditions/crit_cultivation_crackle.tscn",
	"res://Scenes/Dynamics/Conditions/frost_sparkles.tscn",
	"res://Scenes/Dynamics/Conditions/heat_embers.tscn",
	"res://Scenes/Dynamics/Conditions/rapid_sparks.tscn",
	"res://Scenes/Dynamics/Conditions/rush_sparks.tscn",
	"res://Scenes/Dynamics/Conditions/shiny_sparkles.tscn",
	"res://Scenes/Dynamics/Conditions/sluggish_drips.tscn",
	"res://Scenes/Dynamics/Conditions/soaked_bubbles.tscn",
	"res://Scenes/Dynamics/Conditions/speedy_sparkles.tscn",
	"res://Scenes/Dynamics/Conditions/vulnerable_crackle.tscn",
	"res://Scenes/Dynamics/Conditions/whimsy_rainbow.tscn",
	# Death and pickup effects
	"res://Scenes/Dynamics/death_burst.tscn",
	"res://Scenes/Dynamics/sparkle.tscn",
	"res://Scenes/Dynamics/sparkle_burst.tscn",
	"res://Scenes/Dynamics/heal_burst.tscn",
	"res://Scenes/Dynamics/sparkle_ring.tscn",
	"res://Scenes/Dynamics/coin_pickup_ring.tscn",
	# Items
	"res://Scenes/Items/coin_drop.tscn",
	"res://Scenes/Items/item_pickup.tscn",
	"res://Scenes/Items/loot_chest.tscn",
	# Enemies spawned by BaseRoom
	"res://Scenes/Characters/Enemies/bat_enemy.tscn",
	"res://Scenes/Characters/Enemies/wizard_enemy.tscn",
	"res://Scenes/Characters/Enemies/knight_enemy.tscn",
	"res://Scenes/Characters/Enemies/rogue_enemy.tscn",
	"res://Scenes/Characters/Enemies/ghost_enemy.tscn",
	"res://Scenes/Characters/Enemies/walking_gargoyle_enemy.tscn",
	"res://Scenes/Characters/Enemies/static_gargoyle_enemy.tscn",
	"res://Scenes/Characters/Enemies/lil_guy_enemy.tscn",
	"res://Scenes/Characters/Enemies/wild_card_enemy.tscn",
	"res://Scenes/Characters/Enemies/big_guy_brute.tscn",
]
