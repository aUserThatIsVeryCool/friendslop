# Lighthouse Night

**A co-op survival game for 1–8 friends, made with Godot 4.**
You are the keepers of an old lighthouse on a rock in the sea, for a season of **7 stormy nights**.
Keep the lamp burning so passing ships don't hit the reef, haul oil up the spiral stairs, sound the fog horn,
row out to supply buoys, put out fires, and whack the creatures that climb the tower to smash the glass.
On the last night a **giant crab** climbs the tower, and it takes the whole crew to push it off.
Talk to your crew with **proximity voice chat**: you hear friends louder up close and muffled through walls.

![The title screen](docs/menu.jpg)

Everything is free: the [Godot engine](https://godotengine.org) (MIT license), the built-in networking,
and the ways to play online described below. The models, textures, sounds, music and fonts are free assets that may
be used in commercial games (mostly CC0 from [Poly Haven](https://polyhaven.com) and [OpenGameArt](https://opengameart.org),
music by Kevin MacLeod under CC BY 4.0). The keepers are the [Godot Plush Character](https://github.com/gtibo/Godot-Plush-Character)
by Tibo (MIT). Every asset, its author and license is listed in [CREDITS.md](CREDITS.md) and on the in-game Credits screen.

> **Is this enough game to sell?** The game now has a full 7-night season with a boss night, four creatures, a rowboat,
> random events and 10 upgrades. [DESIGN.md](DESIGN.md) shows what comes next (unlockable lighthouses, Steam lobbies, more seasons).

---

## Quick start

1. Download **Godot 4.8** (standard version, not .NET) from https://godotengine.org/download. No install needed.
2. Open Godot, click **Import**, and select the `project.godot` file in this folder.
3. Press **F5** (or the ▶ button) to play.
4. Click **Host a Game**, then press **R** (controller: **Back**) to start the first night.

### Test multiplayer on your own PC

In Godot, open **Debug → Customize Run Instances…**, enable **multiple instances** and set the count to 2.
Give the first instance the launch argument `--host` and the second `--join=127.0.0.1`.
Press F5 and two windows open, already connected.

## How to play

Keyboard and mouse or a controller (Xbox / PlayStation / Switch pads all work; button names below use the Xbox layout).
Every key and button can be changed in **Esc → Settings → Controls**, and the hints in the game always show your keys.

| Keyboard / mouse | Controller | Action |
|---|---|---|
| **WASD** / arrow keys | Left stick | Move |
| Mouse | Right stick | Look around |
| **Shift** | L3 (click left stick) | Sprint |
| **Space** | A | Jump, get out of the boat |
| **Hold left mouse** | Hold RT | Grab and carry (heavy things need friends) |
| **Right mouse** | LT | Throw what you're carrying |
| **Mouse wheel** | RB / D-pad down | Rotate the item you're carrying |
| **E** | X | Use: lamp, fog horn, clockwork (hold), rowboat, water bucket |
| **F** | B | Whack a creature, or shove a friend |
| **Q** | Y | Yell (scares seagulls away) |
| **B** (hold) | LB (hold) | Push to talk (voice chat) |
| **V** | R3 (click right stick) | Switch between first and third person view |
| **Tab** (hold) | D-pad up (hold) | Show the full status: money, wrecks, lamp and the whole crew |
| **T** or **Enter** | | Chat |
| **1 / 2 / 3** | D-pad left / up / right | Buy an upgrade in the dawn shop |
| **Esc** | Start | Pause menu with controls and settings (the game keeps running for everyone else) |
| **R** | Back | Start the night (host only) |

### The season: 7 nights

A run is a **season of 7 nights**. Each night adds something new, and the storm gets worse:

| Night | What's new |
|---|---|
| 1 | Keep the lamp burning. Row out to supply buoys for extra oil. |
| 2 | Seagulls steal oil cans left outside. Yell at them or whack them! |
| 3 | The clockwork that turns the lens can jam. Hermit crabs need two keepers to lift off the glass. |
| 4 | Lightning starts fires: grab a bucket. Eels lurk by the jetty. |
| 5 | Rogue waves flood the tower and the houses. Get indoors when the alarm rings! |
| 6 | The worst storm of the season. Everything at once! |
| 7 | **The giant crab.** It climbs the tower and smashes the glass. Everyone whacks it together to push it off, three times. Dawn won't come while it's on the tower. Beat it and win the season (+$400). |

Get fired (three shipwrecks in one night) and the season starts over at night 1.

### The light station

The island is a small **light station** built like the real ones from the 1800s: a slender tower with a keeper's cottage
and a fog signal house next to it.

**The tower** is painted in red and white bands and rises about 30 m over the sea, on a granite base. From the arched door,
one **iron spiral stair** winds three times around the inside wall up to the watch room (small windows light the way and a
handrail runs along the wall). You can carry things up it: from the door to the lamp takes about 14 seconds.

| Part | What's there |
|---|---|
| **Ground floor** | The foot of the stairs, a life ring, a few crates. The clockwork's weight hangs down the middle. |
| **Watch room** | The **clockwork** that turns the lens (its weight sinks slowly down the stairwell), a telescope, the logbook. |
| **Lantern** | The lamp inside a big **Fresnel lens** (rings of glass prisms in a brass frame), under twelve glass panes. |
| **Gallery** | The iron balcony around the lantern, through a small door. Crabs climb up to here. |
| **Dome** | The red roof with a vent ball and a lightning rod. |

**The keeper's cottage** is where everyone starts the night. It holds the **oil store** (the oil cans are on the rack),
the **salvage corner** (bring salvage here for money), bunks, a table, and a stove that keeps it warm.
**The fog signal house** on the other side of the tower holds the **fog horn**: its brass trumpets point out to sea.

Outside, the island has a **cove** with a jetty and the rowboat, lamp posts along the path, the ruins of an old watch post
and a flagpole on the **bluff** to the west, a tool shed on the **knoll** to the east, and an old wreck on the rocks.
Indoors the storm sounds muffled and the rooms echo a little; outside, wind gusts shake your view.

The screen stays clean: the clock and night are in the top corner, and the lamp's oil and glass bars only show up when
they run low or you're near the lamp. **Hold Tab** (D-pad up) to see everything at once. Head bob and camera shake
can be turned off in **Esc → Settings → Controls**.

### The night (4 minutes, 10 PM to 6 AM)

- **Keep the lamp burning.** It burns oil all night. Oil cans are in the oil store in the **keeper's cottage**. Carry them
  across to the tower, up the **spiral stair** to the lantern, and press **E** at the lamp.
- **Guide the ships.** About every 40 seconds a ship passes the reef. If it can't see the light for a few seconds, it crashes.
  **Three shipwrecks in one night and the Lighthouse Authority fires you.** Each ship that passes safely pays $100.
- **Fog.** When fog rolls in, ships can't see the lamp at all. Someone has to sound the **fog horn** in the fog signal house (**E**).
  One blast guides ships for 6 seconds, so keep at it until the fog lifts.
- **Brine crabs** crawl out of the sea, climb the rocks and the tower, and smash the lamp glass. If the glass breaks,
  the wind blows the lamp out. Whack them with **F** or hit them with something you throw. Knock them off the tower
  and they have to climb all the way up again. The lamp beam scares them while they're on the way.
  Press **E** at the lamp to repair the glass.
- **Salvage.** Wrecks spill their cargo into the sea, and the current carries it around the island into **the cove**.
  Bring crates, brass compasses and sea chests to the **salvage corner** in the cottage to turn them into money.
  Supply boats also drop oil cans off the cove now and then.
- **The rowboat.** It's tied up next to the jetty. Press **E** to get in; the first keeper in rows, and two more can ride along.
  Row out to **supply buoys** (oil, crates, sometimes a sea chest) and to **wrecks** (a sunken ship leaves a sea chest
  and more on the spot). Markers on the screen show where they are. Press **E** next to cargo to haul it into the boat,
  row back to the jetty or the cove, and carry it in. Meanwhile someone has to keep the lamp going at home!
- **Seagulls** swoop down and fly off with oil cans that are left outside. Yell (**Q**) near them or whack them so they drop it.
  Cans indoors are safe.
- **Hermit crabs** are too heavy for one keeper. When one sits on the lamp glass, **two keepers** grab it together and
  throw it into the sea.
- **Eels** lurk by the jetty and knock keepers into the water (and out of the rowboat). Whack them while they're up.
- **The clockwork** in the watch room turns the lens, driven by a weight that sinks down the stairwell. When it jams, the lens
  stops and ships only see the light when a beam happens to point their way. **Hold E** at the clockwork to free it and wind
  it up again (faster with more keepers).
- **Lightning fires.** Lightning can start fires in the cottage, the watch room, on the gallery or the jetty. Fires grow, spread,
  burn keepers, burn salvage and make oil cans explode. Fill a **bucket** at the rain barrel by the tower door (or in the sea)
  and press **E** to throw the water on the fire.
- **Rogue waves.** An alarm gives you 8 seconds to get indoors. The wave knocks over everyone outside, washes things away,
  floods the ground floor of the tower and the houses for a while, and can jam the clockwork.
- **Fell in the sea?** Swim to the cove (the current helps you) and walk up the ramp.
- The storm gets worse during the night and wind gusts push you around outside. Careful on the gallery!

### Dawn

Survive until 6 AM and you get paid. Gulls come back and circle the lighthouse. Then everyone can spend the shared money
in the **dawn shop** (keys 1, 2, 3): bigger oil tank, cleaner wick, wider beams, thicker glass, more supply drops,
a faster lens, a bigger horn, sea legs, a toolbox (frees a jammed clockwork faster) and long oars (faster rowing).
The host presses **R** for the next night.

### Voice chat

Voice chat works over the same connection as the game, so there's nothing extra to set up.
Your voice comes from your keeper: friends hear you **louder up close and muffled through walls**, and a speaker icon in the
crew list shows who is talking. In **Esc → Settings → Sound & Voice** choose **Push to talk** (hold **B** / **LB**, the default),
**Open mic** (with a mic gate slider and a mic test meter), or **Off**. The voices volume slider sets how loud friends are.

### Settings for weaker PCs

**Esc → Settings → Graphics** has **Quality** (Low / Medium / High), **Resolution** (renders at 50–100% and scales up),
**Fullscreen** and **VSync**. Low turns off lamp shadows, glow and most of the rain. Use it (and a lower resolution) on older laptops.

| | |
|---|---|
| ![The lighthouse in the storm](docs/storm.jpg) | ![Third person view (V)](docs/third_person.jpg) |
| ![The island from the west: the bluff, the cottage, the tower](docs/island.jpg) | ![The lantern, the gallery and the dome](docs/tower.jpg) |
| ![The tower door, the keeper's cottage and the fog signal house](docs/entrance.jpg) | ![Up the spiral stair: three turns to the watch room](docs/spiral_stairs.jpg) |
| ![The keeper's cottage: oil store, salvage corner, bunks](docs/cottage.jpg) | ![The watch room and the clockwork that turns the lens](docs/watch_room.jpg) |
| ![The Fresnel lens, a crab on the gallery](docs/lamp_room.jpg) | ![Fog: sound the horn in the fog signal house](docs/fog_horn.jpg) |
| ![Dawn and the shop](docs/dawn_shop.jpg) | ![Settings: rebind keyboard keys and controller buttons](docs/pause.jpg) |
| ![The rowboat at the jetty](docs/rowboat.jpg) | ![A supply buoy and its marker, seen from the gallery](docs/supply_buoy.jpg) |
| ![An eel by the jetty](docs/eel.jpg) | ![The giant crab on the gallery (boss night)](docs/giant_crab.jpg) |
| ![A lightning fire in the cottage](docs/fire.jpg) | ![A rogue wave flooded the tower and jammed the clockwork](docs/flood.jpg) |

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
  game.tscn      The island, the light station (tower, lantern, cottage, fog signal house), sea and sky, plus the spawners
  player.tscn    A keeper (Godot Plush character in your color, fisherman's hat, lantern, camera)
  prop.tscn      Something you can carry (its model comes from items.gd)
  creature.tscn  A Brine Crab (animated crab model)
  hermit.tscn    A hermit crab (a carryable prop that needs two keepers)
  gull.tscn, eel.tscn, boss.tscn   Seagull, eel and the giant crab
  rowboat.tscn   The rowboat
  ship.tscn      A passing ship (Dutch ship model, placed by ship.gd)
  hud.tscn       Clock, oil and glass bars, warnings, dawn shop cards, crew list, chat, pause menu
scripts/
  game.gd        The rules: the night, fuel, ships, fog, creatures, money, the shop
  player.gd      Walking, swimming, wind, carrying, using stations, whacking, head bob and camera shake
  season.gd      The plan for the 7 nights (what each night adds)
  hazards.gd     The clockwork jamming, lightning fires, rogue waves and the flood
  sites.gd       Supply buoys and wreck sites you can row out to
  rowboat.gd     The rowboat: seats, rowing, cargo (boat_model.gd builds its looks)
  creature.gd    Brine Crab behavior (swim → climb the rocks → walk → climb the tower → smash)
  gull.gd, hermit.gd, eel.gd, boss.gd   The other creatures
  ship.gd        Ships: sail past, wreck if they can't see the light
  prop.gd        Carried items: floating, sea current, wind, teamwork lifting
  items.gd       The item list (oil, salvage): add your own here!
  lamp.gd        The rotating lamp and its beams (looks only)
  clockwork.gd   The clockwork in the watch room: turning wheels, the governor and the sinking weight (looks only)
  weather.gd     Rain, fog, lightning, sky, wind sounds (looks and sounds only)
  layout.gd      Where things are: the island's shape and hills, the floors and stairs (used by the rules, creatures and the current)
  island.gd      Builds the island's ground (hills, cliffs, the cove) from layout.gd
  stairs.gd      Builds the spiral stairs and cuts the stairwells from layout.gd
  ocean.gd       The wave formula (the same as shaders/sea.gdshader, so things float on the waves you see)
  network.gd     Autoload: host/join (ENet), player list, chat, saved settings
  sfx.gd         Autoload: sound effects (recorded sounds in assets/audio, plus a few voices made in code)
  music.gd       Autoload: music that cross-fades between calm and danger at night
  settings.gd    Autoload: volumes, mouse and stick sensitivity, graphics quality, voice chat mode (saved between launches)
  controls.gd    Autoload: controller support, key rebinding, and the key names shown in hints
  voice.gd       Autoload: voice chat (microphone capture, compression, sending; player.gd plays it in 3D)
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
Voice is sent on its own channel (16 kHz, compressed to about 16 KB/s per speaker) so it never delays the game.

## Make it yours

- **Tune the difficulty:** night length, oil burn rate, glass strength and the upgrade list are constants at the top of
  `scripts/game.gd`. What each night of the season brings (crabs, fog, gulls, fires, waves, ...) is in `scripts/season.gd`.
  Creature speed and health are at the top of each creature's script.
- **New item:** copy an entry in `scripts/items.gd` and change its shapes, mass, value or fuel.
  Add it to `WRECK_LOOT` to have wrecks spill it.
- **Change the level:** edit `tools/make_game_scene.py` and run it (or edit `scenes/game.tscn` in Godot, but then don't run the script again). If you move the tower, floors, stairs or lamp, or reshape the island, update the numbers in `scripts/layout.gd` (the stairs and the ground are built from it when the game starts).
- **New look for the UI:** colors and fonts are at the top of `tools/make_ui.py`.
- **Your own character:** the keeper is the Godot mascot plush, which is great for a prototype. For a game you sell, swap in an
  original character (the Godot logo is a trademark): replace `assets/characters/godot_plush/` and the `Skin` node in `scenes/player.tscn`.
- **What to build next:** see the build order in [DESIGN.md](DESIGN.md).
