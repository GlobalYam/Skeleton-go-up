Changes to stuff other people made:
	Stun is gone: i commented out the stun, it was 0.5 originally which is way too long and got stunlocked, 
		changed to 0.12 but with the hitstop i removed from my gameplay experience
		needs testing

Idea:
	Isaac style health: If this an infinite dungeon game, 
	there could be increasing difficulty in a way that enemies damage scales with how far you have made it
	1 bone would be 2 health and at the beginning enemies deal 1 damage and elites 2 damage, 
	later after a given amount of rooms enemies damage would increase to 2 and elites to 4 and so on until you win
	Really good players can get further and others grind for upgrades 

Bugs:
	Pause Destroyal: Interesting one i found. if you attack and pause the game while the attack sprite is halway with the animation
		it will pause but get destroyed while the game is still paused and the engine is paused
	Inventory Sort button: you cant close the inventory panel if you click it. Hiding it fixes things, 
		and can be removed if unnessecary, i think it was left unfinished
		
Features:
	HitStopManager Autoload: 1 function hit_stop(duration: float) which pauses the engine called from healthcomponent 
		with camera shake and a new camera_3d.gd script, could add character color flash later
