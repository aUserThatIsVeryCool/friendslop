# Lighthouse Night

**A co-op survival game for 1–8 friends, made with Godot 4.**
You are the keepers of an old lighthouse on a rock in the sea. Tonight there's a storm.
Keep the lamp burning so passing ships don't hit the reef, haul oil up the ladders, sound the fog horn,
and whack the crabs that climb up the tower to smash the glass.

![The title screen](docs/menu.jpg)

Everything is free: the [Godot engine](https://godotengine.org) (MIT license), the built-in networking,
and the ways to play online described below. The models, textures, sounds, music and fonts are free assets that may
be used in commercial games (mostly CC0 from [Poly Haven](https://polyhaven.com) and [OpenGameArt](https://opengameart.org),
music by Kevin MacLeod under CC BY 4.0). The keepers are the [Godot Plush Character](https://github.com/gtibo/Godot-Plush-Character)
by Tibo (MIT). Every asset, its author and license is listed in [CREDITS.md](CREDITS.md) and on the in-game Credits screen.

> **Is this enough game to sell?** The prototype is one lighthouse and one creature. [DESIGN.md](DESIGN.md) shows how it grows
> into a full roguelite (7-night seasons, more creatures and weather, upgrades, unlockable lighthouses) worth $3.99–4.99 on Steam.

---

## Quick start

1. Download **Godot 4.8** (standard version, not .NET) from https://godotengine.org/download. No install needed.
2. Open Godot, click **Import**, and select the `project.godot` file in this folder.
3. Press **F5** (or the ▶ button) to play.
4. Click **Host a Game**, then press **R** to start the first night.

### Test multiplayer on your own PC

In Godot, open **Debug → Customize Run Instances…**, enable **multiple instances** and set the count to 2.
Give the first instance the launch argument `--host` and the second `--join=127.0.0.1`.
Press F5 and two windows open, already connected.

## How to play

| Key | Action |
|---|---|
| **WASD** / arrow keys | Move (on a ladder: **W** climbs up, **S** climbs down) |
| **Shift** | Sprint |
| **Space** | Jump (also lets go of a ladder) |
| **Hold left mouse** | Grab and carry |
| **Right mouse** | Throw what you're carrying |
| **Mouse wheel** | Rotate the item you're carrying |
| **E** | Use the lamp (pour oil, repair the glass) or the fog horn |
| **F** | Whack a crab, or shove a friend |
| **V** | Switch between first and third person view |
| **Q** | Yell |
| **T** or **Enter** | Chat |
| **1 / 2 / 3** | Buy an upgrade in the dawn shop |
| **Esc** | Pause menu with controls and settings: music and sound volume, mouse sensitivity, fullscreen (the game keeps running for everyone else) |
| **R** | Start the night (host only) |

### The night (4 minutes, 10 PM to 6 AM)

- **Keep the lamp burning.** It burns oil all night. Oil cans are on the ground floor. Carry them up **two ladders**
  to the lamp room and press **E** at the lamp. (You carry things over your head while climbing.)
- **Guide the ships.** About every 40 seconds a ship passes the reef. If it can't see the light for a few seconds, it crashes.
  **Three shipwrecks in one night and the Lighthouse Authority fires you.** Each ship that passes safely pays $100.
- **Fog.** When fog rolls in, ships can't see the lamp at all. Someone has to sound the **fog horn** on the middle floor (**E**).
  One blast guides ships for 6 seconds, so keep at it until the fog lifts.
- **Brine crabs** crawl out of the sea, climb the rocks and the tower, and smash the lamp glass. If the glass breaks,
  the wind blows the lamp out. Whack them with **F** or hit them with something you throw. Knock them off the tower
  and they have to climb all the way up again. The lamp beam scares them while they're on the way.
  Press **E** at the lamp to repair the glass.
- **Salvage.** Wrecks spill their cargo into the sea, and the current carries it around the island into **the cove**.
  Bring crates, brass compasses and sea chests to the **storage corner** on the ground floor to turn them into money.
  Supply boats also drop oil cans off the cove now and then.
- **Fell in the sea?** Swim to the cove (the current helps you) and walk up the ramp.
- The storm gets worse during the night and wind gusts push you around outside. Careful on the gallery!

### Dawn

Survive until 6 AM and you get paid. Then everyone can spend the shared money in the **dawn shop** (keys 1, 2, 3):
bigger oil tank, cleaner wick, wider beams, thicker glass, more supply drops, a faster lens, a bigger horn and sea legs.
The host presses **R** for the next night. Every night brings more storm, fog and creatures.

| | |
|---|---|
| ![The lighthouse in the storm](docs/storm.jpg) | ![Third person view (V)](docs/third_person.jpg) |
| ![The lamp room](docs/lamp_room.jpg) | ![The ground floor](docs/ground_floor.jpg) |
| ![Fog: sound the horn](docs/fog_horn.jpg) | ![Dawn and the shop](docs/dawn_shop.jpg) |
| ![Pause menu with settings](docs/pause.jpg) | |

## Playing with friends (free)

One person **hosts**, everyone else **joins** with the host's IP address. The default port is **7777** (UDP).
Everyone needs the same version of the game.

| Situation | What to do |
|---|---|
| **Same Wi-Fi / LAN** | The host finds their local IP (Windows: `ipconfig`, Mac/Linux: `ip a` or system settings, usually `192.168.x.x`). Friends type it into the join field. Done. |
| **Over the internet: easiest** | Everyone installs a free virtual-LAN app such as [Tailscale](https://tailscale.com) or [ZeroTier](https://www.zerotier.com) and joins the same network. Friends then join with the host's Tailscale/ZeroTier IP (for Tailscale that's a `100.x.x.x` address). No router setup. |
| **Over the internet: no extra app** | The host forwards **UDP port 7777** on their router to their PC, then shares their public IP (search "what is my ip"). |

If joining fails: check the IP, make sure the host clicked **Host a Game** first, and allow the game through the host's firewall
(Windows shows a popup the first time you host. Click "Allow").

## Sharing the game as a real program

1. In Godot: **Editor → Manage Export Templates → Download and Install** (free, one time).
2. **Project → Export… → Add…** and pick Windows, Linux and/or macOS → **Export Project**.
3. Send the exported files to your friends or upload them to [itch.io](https://itch.io) (free hosting).

The in-game **Credits** screen already shows every credit and license the assets ask for, so an exported build is covered.

## How it works (for tinkerers)

```
scenes/
  main.tscn      Title menu over a 3D view of the island + empty "Level" slot (a MultiplayerSpawner copies the level to everyone)
  game.tscn      The island, the tower, ladders, lamp, horn, storage, sea and sky, plus the spawners
  player.tscn    A keeper (Godot Plush character in your color, fisherman's hat, lantern, camera)
  prop.tscn      Something you can carry (its model comes from items.gd)
  creature.tscn  A Brine Crab (animated crab model)
  ship.tscn      A passing ship (Dutch ship model, placed by ship.gd)
  hud.tscn       Clock, oil and glass bars, warnings, dawn shop cards, crew list, chat, pause menu
scripts/
  game.gd        The rules: the night, fuel, ships, fog, creatures, money, the shop
  player.gd      Walking, ladders, swimming, wind, carrying, using stations, whacking
  creature.gd    Brine Crab behavior (swim → climb the rocks → walk → climb the tower → smash)
  ship.gd        Ships: sail past, wreck if they can't see the light
  prop.gd        Carried items: floating, sea current, wind, teamwork lifting
  items.gd       The item list (oil, salvage): add your own here!
  lamp.gd        The rotating lamp and its beams (looks only)
  weather.gd     Rain, fog, lightning, sky, wind sounds (looks and sounds only)
  layout.gd      Where things are on the island (used by creatures and the current)
  ocean.gd       The wave formula (the same as shaders/sea.gdshader, so things float on the waves you see)
  network.gd     Autoload: host/join (ENet), player list, chat, saved settings
  sfx.gd         Autoload: sound effects (recorded sounds in assets/audio, plus a few voices made in code)
  music.gd       Autoload: music that cross-fades between calm and danger at night
  settings.gd    Autoload: volumes, mouse sensitivity, fullscreen (saved between launches)
  hud.gd         On-screen UI
  main.gd        The title menu; menu_backdrop.gd shows the island behind it
assets/          Models, textures, sounds, music, fonts and the plush character (see CREDITS.md)
ui/              The UI theme (colors, fonts, buttons) and icons
tools/           Python scripts that generate game.tscn, the UI scenes and theme, the credits and the audio files
```

Some files are **generated** so their layout stays readable in one place. Edit the script, then run it again from this folder:
`python3 tools/make_game_scene.py` (the island and tower), `python3 tools/make_ui.py` (theme, HUD and menu),
`python3 tools/make_credits.py` (CREDITS.md and the in-game credits).

**Network model:** the **host** runs the rules, the creatures, the ships and all item physics, and sends a short
summary (fuel, weather, money, ...) to everyone 5 times a second. Each player controls **their own keeper**.
Everyone's waves are synced to the host's clock, so floating things bob on the same waves for every player.

## Make it yours

- **Tune the difficulty:** night length, oil burn rate, glass strength, creature numbers and the upgrade list are
  constants at the top of `scripts/game.gd`. Creature speed and health are at the top of `scripts/creature.gd`.
- **New item:** copy an entry in `scripts/items.gd` and change its shapes, mass, value or fuel.
  Add it to `WRECK_LOOT` to have wrecks spill it.
- **Change the level:** edit `tools/make_game_scene.py` and run it (or edit `scenes/game.tscn` in Godot, but then don't run the script again). If you move the tower, ladders or lamp, update the numbers in `scripts/layout.gd`.
- **New look for the UI:** colors and fonts are at the top of `tools/make_ui.py`.
- **Your own character:** the keeper is the Godot mascot plush, which is great for a prototype. For a game you sell, swap in an
  original character (the Godot logo is a trademark): replace `assets/characters/godot_plush/` and the `Skin` node in `scenes/player.tscn`.
- **What to build next:** see the build order in [DESIGN.md](DESIGN.md).
