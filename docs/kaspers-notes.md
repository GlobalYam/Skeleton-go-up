## Changes to stuff other people made:

* **Stun is gone:** I commented out the stun, it was 0.5 originally which is way too long and got stunlocked, changed to 0.12 but with the hitstop i removed from my gameplay experience
  * Needs testing

## Idea:

* **Isaac style health:** If this an infinite dungeon game, there could be increasing difficulty in a way that enemies damage scales with how far you have made it
  * 1 bone would be 2 health and at the beginning enemies deal 1 damage and elites 2 damage, later after a given amount of rooms enemies damage would increase to 2 and elites to 4 and so on until you win
  * Really good players can get further and others grind for upgrades 
	
* **Rings:** Are the rings going to be either a static upgrades as a purchasable or do you also loot them. 
  * If there is no looting of rings, the inventory backpack is not nessessary really in my opinion and you could only be able to have equipped items. Rings could be a tiered upgrade that you buy from the shopkeeper. 
  * There could be up to ten permanent buffs that you grind with gold and theyre always active. 
  * Or then theyre buyable/lootable in more of a collection style where you can choose your rings before the run 

## Bugs:

* **Pause Destroyal:** Interesting one i found. if you attack and pause the game while the attack sprite is halway with the animation it will pause but get destroyed while the game is still paused and the engine is paused
* **Inventory Sort button:** You cant close the inventory panel if you click it. Hiding it fixes things, and can be removed if unnessecary, i think it was left unfinished

## Features:

* **HitStopManager Autoload:** 1 function `hit_stop(duration: float)` which pauses the engine called from healthcomponent with camera shake and a new `camera_3d.gd` script, could add character color flash later
* **Inventory tooltip:** Shows details on the items
