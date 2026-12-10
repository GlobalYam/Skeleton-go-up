# Audio

All sounds and music go through the `AudioManager` autoload
(`Scenes/Managers/audio_manager.tscn`, script `Scripts/Audio/audio_manager_3d.gd`). Every sound
has one entry there: a `SoundEffect` resource (`Scripts/Audio/sound_effect_settings.gd`) with the
file (or an `AudioStreamRandomizer` of several), volume, volume and pitch randomness, an
instance limit and the bus. **To make a sound louder or quieter, change its entry's `volume`**:
open `audio_manager.tscn`, select the `AudioManager` node and find the entry in `sound_effects`
(each one is named).

## Buses and settings

| Bus | Sends to | Settings slider | Used by |
|---|---|---|---|
| `Master` | | Master | everything |
| `Music` | Master | Music | the music tracks and the hub song |
| `SFX` | Master | SFX | every sound effect, through the four groups below |
| `Player` | SFX | Player | Dash Swoosh, Footstep, Intro Fall, Intro Thud, Player Death, Heal, Hit 1, Weapon Impact, Weapon Slash |
| `Enemies` | SFX | Enemies | Enemy Spawn, Boss Spawn, the chirps, Ghost Death, Ghost Spear, Fireball, Wizard Spell, Heat Burn |
| `UI` | SFX | UI | UI Click, Coin Ding, Chest Open, Chest Shine, Coin |
| `Ambient` | SFX | Ambient | Door, Speech Voice |

SFX turns every sound effect up or down; a group slider only its group. The group sliders are
saved in `user://settings.cfg` as `player_volume`, `enemies_volume`, `ui_volume` and
`ambient_volume` (default 1.0), next to the others (`SettingsManager.GROUP_BUSES`). The buses are
in `default_bus_layout.tres`.

A new sound entry goes on one of the four group buses. One without a `bus_name` plays on Master
and ignores the SFX and group sliders (until 2026-12-10 the Dash Swoosh had none).

## Music

Since 2026-12-10:

- **Music plays on during pauses.** The pause menu, inventory, chest and other screens pause the
  tree; music players run anyway (`process_mode` Always): those `AudioManager.play_music()` makes
  and the hub song (`hub_audio.gd` sets its children).
- **Muffled while paused.** The Music bus has a low-pass filter, `Muffle`, as its first effect
  (`default_bus_layout.tres`, off by default). `AudioManager._update_muffle()` runs every frame
  through `SceneTree.process_frame` (sent while paused too): while the tree is paused, and the
  loading screen is not what paused it, the filter is switched on and its cutoff slides from
  20000 Hz down to `muffle_cutoff_hz` (700) over `muffle_time` (0.25 s), and back up and off
  after. Sound effects are not muffled.
- **The start menu plays the hub song** (`main_menu.gd` `menu_song`, `hubsong.wav`) on the Music
  bus at the hub's -10 dB, fading in over `menu_song_fade_in` (1 s), so the Music and Master
  sliders change it live. Pressing Play fades it out over `menu_song_fade_out` (0.4 s); the hub
  starts the song again when the player lands.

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
