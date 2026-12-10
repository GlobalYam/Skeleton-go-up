# Audio

All sounds and music go through the `AudioManager` autoload
(`Scenes/Managers/audio_manager.tscn`, script `Scripts/Audio/audio_manager_3d.gd`). Every sound
has one entry there: a `SoundEffect` resource (`Scripts/Audio/sound_effect_settings.gd`) with the
file (or an `AudioStreamRandomizer` of several), volume, volume and pitch randomness, an
instance limit and the bus. **To make a sound louder or quieter, change its entry's `volume`**:
open `audio_manager.tscn`, select the `AudioManager` node and find the entry in `sound_effects`
(each one is named).

## Buses and settings

| Bus | Settings slider | Used by |
|---|---|---|
| `Master` | Master | everything (the other two send to it) |
| `SFX` | Sound effects | every sound effect entry |
| `Music` | Music | the music tracks and the hub song |

A `SoundEffect` without a `bus_name` plays on Master and ignores the SFX slider: give every new
entry `SFX`. Until 2026-12-10 the Dash Swoosh had none.

## Playing a sound

- `AudioManager.play_audio_at_location(position, type, volume_offset_db)`: a 3D one-shot.
- `AudioManager.play_audio(type)`: a 2D one-shot (UI, the intro thud).
- `AudioManager.get_sound_effect(type)`: the entry itself, for code that plays the sound its own way
  but keeps its file, volume and bus in the entry:
  - the intro fall (`PlayerIntro`: starts partway in and swells, see [Player](player.md#intro)),
  - the shopkeepers' voice blips (`SpeechComponent.voice_sound`, see [Dialogue](dialogue.md)).
- A new sound: add a name at the end of `SOUND_EFFECT_TYPE` in `sound_effect_settings.gd` (never in
  the middle: the entries store the number), then a `SoundEffect` entry with that type.

`SpawnAttackEffect.sound_file` (a condition effect playing a file of its own) still works, but no
condition uses it any more: Heat plays the Heat Burn entry.

## Player sounds

| Entry | When | Volume |
|---|---|---|
| Footstep | every `step_distance` (3 m) walked in the Move state, on the floor; one of `Assets/Audio/Player/footstep_v2_1-3.wav`, at most 3 at once | -12 dB |
| Dash Swoosh | once at the start of each dash (`PlayerDash.enter()`). It used to start on every physics frame of the dash, stacking about ten | -4 dB |
| Intro Fall | the intro's whoosh (`falling.wav`), swelling from `fall_swell_db` (-18) below this | -6 dB |
| Intro Thud | the intro's landing (`falling_thud.wav`) | 0 dB |
| Speech Voice | the shopkeepers' blips while a line appears (`coins_1.wav`) | +10 dB |
| Heat Burn | the Heat condition's fire wave (`fireball.wav`) | -6 dB |
| Player Death | when the player dies (`evilDeath.wav`), after all music has faded out over `music_fade_time` (0.4 s, on `PlayerDeath`). It plays on the audio manager, so it carries on while the hub reloads | 0 dB |

The hub song is a managed `AudioStreamPlayer3D` in `hub.tscn` (`hub_song`, bus Music); the
player's intro starts it at the landing (see [Player](player.md#intro)).
