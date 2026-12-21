# Lighthouse Night

**A co-op survival game for 1–8 friends, made with Godot 4.**
You are the keepers of an old lighthouse on a rock in the sea, for a season of **7 stormy nights**.
Keep the lamp burning so passing ships don't hit the reef, haul oil up the spiral stairs, sound the fog horn,
row out to supply buoys, put out fires, and whack the creatures that climb the tower to smash the glass.
On the last night a **giant crab** climbs the tower, and it takes the whole crew to push it off.
Talk to your crew with **proximity voice chat**: you hear friends louder up close and muffled through walls.

![The title screen: your keeper in your raincoat color, then Play Solo, Host or Join](docs/menu.jpg)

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
4. Pick a name and a raincoat color, then click **Play Solo** (or **Host a Game** to play with friends).
5. You start in the keeper's cottage at dusk. **Sign the logbook** on the table (or press **R**, controller: **Back**)
   to start the first night.

### Test multiplayer on your own PC

In Godot, open **Debug → Customize Run Instances…**, enable **multiple instances** and set the count to 2.
Give the first instance the launch argument `--host` and the second `--join=127.0.0.1`.
Press F5 and two windows open, already connected. Other launch arguments: `--solo`, `--name=Keeper`, `--port=7800`,
`--no-upnp` and `--no-lan`. They only apply to that launch and don't change your saved settings.
`--host` and `--solo` start a new season; add `--continue` to pick up the saved one.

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
| **E** | X | Use: logbook, lamp, fog horn, clockwork (hold), rowboat, water bucket |
| **F** | B | Whack a creature, or shove a friend |
| **Q** | Y | Yell (scares seagulls away) |
| **B** (hold) | LB (hold) | Push to talk (voice chat) |
| **V** | R3 (click right stick) | Switch between first and third person view |
| **Tab** (hold) | D-pad up (hold) | Show the full status: money, wrecks, lamp and the whole crew (after the season: the results) |
| **T** or **Enter** | | Chat |
| **1 / 2 / 3** | D-pad left / up / right | Buy an upgrade in the dawn shop |
| **Esc** | Start | Pause menu: the crew (voice volume, mute, remove), invite friends, controls and settings (the game keeps running for everyone else) |
| **R** | Back | Sign the logbook: you're ready (the host's signature starts the night) |

### Before the night: the lobby

Every game starts in the **keeper's cottage at dusk**. The **crew board** on the wall lists everyone in their raincoat color,
with a tick for each keeper who is ready. To get ready, **sign the logbook** on the table below it (or press **R**).
Your name appears on the page. Sign again to cross it out. When the host signs, the night starts for everyone.
The host can start without waiting for every tick; the board just shows who is still getting ready.

If you're hosting, a small **Invite friends** card shows your address in the lobby. **Esc** shows it again with a **Copy** button.
In the pause menu the host can also **remove** a player (click Remove, then Sure?). A removed player can't come back into that game.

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

### The end of the season: the results

When the season is won, or the crew gets fired, everyone sees the **season results**: nights kept, ships saved and
wrecked, money earned, the giant crab, and a table of **what each keeper did**: oil poured, glass fixed, clockwork fixed,
fires put out, creatures whacked, foghorn blasts, salvage brought in, falls into the sea and shoves.
Everyone also gets a **title** for the thing they stood out at (Lamplighter, Crab Basher, Sea Dog, Troublemaker...).
**Look around** (or **Tab**) hides the results, and **Tab** shows them again. The host starts a new season from there
(**Start a new season**, or **R**). The numbers are kept by name, so a friend who drops out and comes back keeps theirs,
and they're part of the season save.

![The season results: the crew's totals and what each keeper did](docs/season_results.jpg)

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

**One look for everything.** The world is painted in the same soft toy style as the plush keepers: the photo textures
are read very blurred (their colors stay, the grain, rust and scratches go), with a matte finish and a soft rim of light
on the edges. The island's grass and rock are painted colors too.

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
- **Fell in the sea?** Swim to the cove (the current helps you) and walk up the ramp. You can come at it from any side:
  the ramp slopes gently into deep water, and floating junk in your way gets squeezed past.
- The storm gets worse during the night and wind gusts push you around outside. Standing still with your feet on the
  ground, you hold your place against normal wind; only strong gusts move you a little. Careful on the gallery!

### Dawn

Survive until 6 AM and you get paid. Gulls come back and circle the lighthouse. Then everyone can spend the shared money
in the **dawn shop** (keys 1, 2, 3): bigger oil tank, cleaner wick, wider beams, thicker glass, more supply drops,
a faster lens, a bigger horn, sea legs, a toolbox (frees a jammed clockwork faster) and long oars (faster rowing).
Everyone signs the logbook again when they're ready, and the host's signature starts the next night (**R** works too).

### Continue another day

The season is **saved at every dawn** (and again after each purchase in the shop), on the host's computer.
Next time, click **Play Solo** or **Host a Game**: the game asks whether to **continue the season** (you're back at
that dawn, with your money, upgrades and the shop's offers) or **start a new one**. Friends just join as usual.
The menu shows the saved season under the three big buttons.

- Leaving in the middle of a night is fine: you continue from the dawn before it.
- Getting fired or winning the season ends it (with the results screen), and its save is deleted.
- A new season replaces the saved one once it reaches its first dawn (until then, the old one is still there).
- The save is a small file, `season.json`, in Godot's user folder for the game
  (Windows: `%APPDATA%\Godot\app_userdata\Lighthouse Night`).

### Voice chat

Voice chat works over the same connection as the game, so there's nothing extra to set up.
Your voice comes from your keeper: friends hear you **louder up close and muffled through walls**, and a speaker icon in the
crew list shows who is talking. In **Esc → Settings → Sound & Voice** choose **Push to talk** (hold **B** / **LB**, the default),
**Open mic** (with a mic gate slider and a mic test meter), or **Off**. The voices volume slider sets how loud friends are.
Too loud, too quiet or too much background noise from one friend? **Esc → Crew** has a **volume slider (0–200%)** and a
**mute button for each person**. Only you hear the change.

### Settings for weaker PCs

**Esc → Settings → Graphics** has **Quality** (Low / Medium / High), **Resolution** (renders at 50–100% and scales up),
**Fullscreen** and **VSync**. Low turns off lamp shadows, glow and most of the rain. Use it (and a lower resolution) on older laptops.

| | |
|---|---|
| ![The lobby at dusk: the crew board in the cottage, with ready ticks](docs/lobby.jpg) | ![Sign the keeper's logbook to get ready (the host's signature starts the night)](docs/logbook.jpg) |
| ![Join a game: games on your network, recent servers, or type an address](docs/join.jpg) | ![The pause menu: voice volume and mute for each person, Remove, and the invite again](docs/pause_crew.jpg) |
| ![The lighthouse in the storm](docs/storm.jpg) | ![Third person view (V)](docs/third_person.jpg) |
| ![The island from the west at sunrise: the bluff, the cottage, the tower](docs/island.jpg) | ![The lantern, the gallery and the dome](docs/tower.jpg) |
| ![The tower door, the keeper's cottage and the fog signal house](docs/entrance.jpg) | ![Up the spiral stair: three turns to the watch room](docs/spiral_stairs.jpg) |
| ![The keeper's cottage: oil store, salvage corner, bunks](docs/cottage.jpg) | ![The watch room and the clockwork that turns the lens](docs/watch_room.jpg) |
| ![The Fresnel lens, a crab on the gallery](docs/lamp_room.jpg) | ![Fog: sound the horn in the fog signal house](docs/fog_horn.jpg) |
| ![Dawn and the shop](docs/dawn_shop.jpg) | ![Next time: continue the saved season, or start a new one](docs/continue.jpg) |
| ![The pause menu: the crew, invite friends, and settings (rebind keys and controller buttons)](docs/pause.jpg) | ![The rowboat at the jetty](docs/rowboat.jpg) |
| ![A supply buoy and its marker, seen from the gallery](docs/supply_buoy.jpg) | ![An eel rising by the jetty, next to the rowboat](docs/eel.jpg) |
| ![The giant crab on the gallery (boss night)](docs/giant_crab.jpg) | ![A lightning fire in the cottage](docs/fire.jpg) |
| ![A rogue wave flooded the tower and jammed the clockwork](docs/flood.jpg) | |

## Playing with friends (free)

One person clicks **Host a Game**, everyone else clicks **Join a Game**. Up to 8 keepers can play.

| Situation | What to do |
|---|---|
| **Same Wi-Fi / LAN** | Nothing to type: the host's game shows up by itself under **Games on your network** in the join window. Click it. |
| **Over the internet** | The host's game asks the router to open its port by itself (**UPnP**; most home routers allow it). The host presses **Esc** and finds the address under **Invite friends**, with a **Copy** button. Friends paste it into the join field. |
| **The router won't open the port** | Everyone installs a free virtual-LAN app such as [Tailscale](https://tailscale.com) or [ZeroTier](https://www.zerotier.com) and joins the same network. Friends then join with the host's Tailscale/ZeroTier address (for Tailscale that's a `100.x.x.x` address; the invite panel shows it too). Or forward **UDP port 7777** on the router to the host's PC by hand. |

- The join field takes an address with or without a port: `192.168.1.20`, `203.0.113.5:7800`, a host name, or `[IPv6]:port`.
- **Recent** lists the last 5 games you joined. Click one to join it again (× forgets it).
- **Main menu → Advanced** has the port (7777 by default), the automatic router setup and the local network
  announcement (it answers on UDP port 7787, on your local network only).
- If two players have the same name, the second one gets a number ("Keeper 2").

When joining doesn't work, the game says why:

| Message | What it means |
|---|---|
| *Different game versions* | The host and you have different versions (both are shown). Everyone needs the same version. |
| *The crew is full* | The game already has 8 keepers. Try again when someone leaves. |
| *No answer from ...* | The host's game isn't running, the address is wrong, or (over the internet) the port isn't open. |
| *Couldn't find ...* | The host name doesn't exist. Check for typos. |
| *The host closed the game* / *Lost the connection* | The host left on purpose, or the connection broke. |

Allow the game through the host's firewall (Windows shows a popup the first time you host. Click "Allow").

## Sharing the game as a real program

1. In Godot: **Editor → Manage Export Templates → Download and Install** (free, one time).
2. **Project → Export… → Add…** and pick Windows, Linux and/or macOS → **Export Project**.
3. Send the exported files to your friends or upload them to [itch.io](https://itch.io) (free hosting).

The in-game **Credits** screen already shows every credit and license the assets ask for, so an exported build is covered.
When you share a new build, raise the version in **Project → Project Settings → Application → Config → Version**
(it's shown on the title screen). Friends with an older build then get a clear "different game versions" message instead of a broken game.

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
  hud.tscn       Clock, oil and glass bars, warnings, dawn shop cards, crew list, chat, season results, pause menu
scripts/
  game.gd        The rules: the night, fuel, ships, fog, creatures, money, the shop
  player.gd      Walking, swimming, wind (and keeping your footing), carrying, using stations, whacking, head bob and camera shake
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
  season_save.gd Saves the season at dawn (user://season.json) and reads it back for Continue
  crew_stats.gd  What each keeper did this season, and their titles, for the results screen
  network.gd     Autoload: host/join (ENet), the join handshake (version, full crew, unique names), ready marks, kick,
                 recent servers, invite addresses, chat, saved settings
  discovery.gd   Finds games on the same Wi-Fi/LAN (small UDP broadcasts) and answers for the host
  port_opener.gd Asks the router to open the host's port (UPnP), in a background thread
  crew_board.gd  The crew board and the logbook pages in the cottage
  sfx.gd         Autoload: sound effects (recorded sounds in assets/audio, plus a few voices made in code)
  music.gd       Autoload: music that cross-fades between calm and danger at night
  settings.gd    Autoload: volumes, mouse and stick sensitivity, graphics quality, voice chat mode (saved between launches)
  controls.gd    Autoload: controller support, key rebinding, and the key names shown in hints
  voice.gd       Autoload: voice chat (microphone capture, compression, sending; player.gd plays it in 3D)
  toy_style.gd   Autoload: gives every textured model and wall the toy look (shaders/toy*.gdshader)
  hud.gd         On-screen UI
  main.gd        The title menu and the join window; menu_backdrop.gd shows the island behind it,
                 keeper_preview.gd your keeper in your color
shaders/         The toy look (toy.gdshaderinc), the island ground, the lighthouse stripes, the sea and the light beams
assets/          Models, textures, sounds, music, fonts and the plush character (see CREDITS.md)
ui/              The UI theme (colors, fonts, buttons) and icons
tools/           Python scripts that generate game.tscn, the UI scenes and theme, the credits and the audio files
```

Some files are **generated** so their layout stays readable in one place. Edit the script, then run it again from this folder:
`python3 tools/make_game_scene.py` (the island and tower), `python3 tools/make_ui.py` (theme, HUD and menu),
`python3 tools/make_credits.py` (CREDITS.md and the in-game credits).

**Network model:** a joiner first says hello (game, version, name, color). The host answers yes or no with a reason,
and only then does the joiner get the level (Godot's SceneMultiplayer authentication). The **host** runs the rules, the creatures, the ships and all item physics, and sends a short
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
- **New look for the world:** how soft and flat the textures get is set at the top of `scripts/toy_style.gd`; the
  grass and rock colors are at the top of `shaders/terrain.gdshader`. To keep one model's original look, give its node
  the meta `toy_keep`.
- **Your own character:** the keeper is the Godot mascot plush, which is great for a prototype. For a game you sell, swap in an
  original character (the Godot logo is a trademark): replace `assets/characters/godot_plush/` and the `Skin` node in `scenes/player.tscn`.
- **What to build next:** see the build order in [DESIGN.md](DESIGN.md).
