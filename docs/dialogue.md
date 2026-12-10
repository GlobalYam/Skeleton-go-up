# Dialogue (shopkeeper speech)

Characters say short lines as floating text over their heads (`FloatingTexts.say`, see
[effects.md](effects.md)). What they say is kept in **line files**, one per character:

| Character | Line file |
|---|---|
| Ring keeper (hub) | `Resources/Dialogue/ring_keeper_lines.tres` |
| Wares shopkeeper, Mr. Bones (hub) | `Resources/Dialogue/shopkeeper_lines.tres` |

## Editing lines

Open the `.tres` file in Godot (FileSystem dock, double-click) and edit the lists in the
inspector: add, remove or change entries. Each list is one trigger:

| List | Said when |
|---|---|
| `greetings` | the player gets control in the hub, after the intro fall (with the arrival animation) |
| `on_interact` | the player talks to the character. The ring keeper's tips; Mr. Bones' lines when he has nothing to sell |
| `taunts` | with an invite (taunt) animation now and then, half of the time (`taunt_chance` on the Speech node) |
| `goodbyes` | the character's shop is closed (with the wave) |
| `intro` | in order, after starting the game from the main menu (not after a run): the first when the player gets control (in place of the greeting), inviting them over; each next one when they talk to the character. Every line with a taunt animation. Until the last is said, nothing else is said (tips, taunt lines, goodbyes). Only the ring keeper has them: `Line 1`, `Line 2`, `Line 3` for now |

Nothing is said before the player has control: the keepers wait for the player's intro
(`Player.intro_finished`) before their first invite. An intro line stays at least `intro_line_time`
(2.5 s, on the Speech node); talking again before then does not skip it.

With `no_repeats` on (the default) a list is said in a shuffled order and no line twice before all
have been said. Keep lines short: they are read while playing.

How high the text sits: `extra_height` on the character's `Speech` node (metres above the usual
speech height). The look and the slow up-down float (`bob_amplitude`, `bob_speed`) are in the
speech text style, `Resources/FloatingText/bark.tres`.

The speaker's voice: `voice_sound` on the `Speech` node (Voice group), a sound played every
`voice_every_letters` letters while a line appears, each at a random pitch between
`voice_pitch_min` and `voice_pitch_max`. Its file, volume and bus are the audio manager's Speech
Voice entry (the coin sound, `Assets/Audio/coins_1.wav`, +10 dB; see [Audio](audio.md)).
Unassigned: silent.

## How it works

- `SpeechLines` (`Scripts/Resources/speech_lines.gd`): the resource with the five lists.
- `SpeechComponent` (`Scripts/Components/speech_component.gd`): a `Speech` node on the character
  with `lines` set to its line file. `speak(trigger)` says the next line of a list. It listens to a
  sibling `ShopkeeperAnimations` (`Animations`) for the greeting, taunts and goodbye (its signals
  `arrived`, `invited`, `waved`). `start_intro()` says the first intro line; `ShopkeeperAnimations`
  calls it when `Player.intro_finished(first_start)` comes with `first_start` true, and plays each
  intro line's taunt (`taunt_now()`, even from another animation).
- A new speaking character: add a `Speech` node (script `speech_component.gd`), make a new line file
  (duplicate one in `Resources/Dialogue`) and set it as `lines`. Call `speech.speak(&"interact")`
  from its `on_interact()`.

## Ring keeper and ring box

Talking to the ring keeper (`RingShop`, `Scripts/Characters/NPC/ring_shop.gd`) gives a tip; rings
are bought at the ring box. On `_ready` the keeper puts a `RingBoxCounter` with an interact area at
the box (`ring_box`, or the node named `ring_shop_box` in the hub), which opens the ring shop; the
keeper still waves when it is closed.

## "New Items available!"

The weapon rack and the ring box say "New Items available!" over themselves each time the player
can afford something there they could not before (on arriving in the hub and when their cash
changes): a `NewItemsNotice` node (`Scripts/Components/new_items_notice.gd`) that their scripts
add, asking `affordable_item_ids()` on its parent. The text, height and `show_time` (10 s; how
long the text stays) are on the node.

## Weapon prices

Each weapon unlocked at the rack doubles the price of the next (`price_growth` on the
`WeaponRack`, default 2): base price, then x2, x4 ... `WeaponRack.price_of()` gives the current
price; the panel shows and charges it. An entry with `fixed_price` on (the Training sword, 5) always costs its base
price and is not counted when raising the others.
