# Lighthouse Night: Game Design

**One line:** A co-op survival game for 1–8 friends. Keep an old lighthouse burning through a monster-filled storm,
one night at a time, so passing ships don't hit the reef.

**Target:** Steam, $3.99–$4.99 (sales at $2.99), 1–8 players, online co-op, 3–10+ hours of replay value.

---

## 1. Why this can be a paid game (and not just a 10-minute idea)

Successful cheap co-op games don't have a lot of *handmade* content. They have **systems that combine differently every run**,
plus enough unlocks to make you want "one more night". Lighthouse Night gets its depth from five layers:

| Layer | What it adds | Example |
|---|---|---|
| **Jobs** | Several things need doing at once, so the team has to split up | Fuel, horn, repairs, fighting, salvage |
| **Threats** | Different monsters need different answers | Climbers, oil thieves, a lamp-snuffer, a giant |
| **Weather** | Each night plays differently | Fog, gale, lightning, rogue waves, calm |
| **Run progression** | Choices between nights | Buy upgrades with money from ships and salvage |
| **Meta progression** | Reasons to come back | New lighthouses, keeper tools, cosmetics, a bestiary |

---

## 2. The core loop

**A run = a "season" of 7 nights.** Each night lasts about 5 minutes, and the 7th night has a boss.

1. **Night** (about 5 min): keep the lamp lit, guide ships past the reef, survive the creatures.
2. **Dawn** (shop): get paid for saved ships and salvage, buy upgrades, repair, see the forecast for the next night.
3. Repeat, harder, for a **season of 7 nights** that ends with the giant crab (boss night).
   Three shipwrecks in one night and **the Lighthouse Authority fires you** (the season starts over).

---

## 3. Jobs (the stations)

| Station | Where | What you do | Why it's fun |
|---|---|---|---|
| **The Lamp** | Top of the tower | Pour in oil, repair cracked glass (*planned:* clean salt off the lens) | Everyone's lives depend on it |
| **Oil runs** | The cottage oil store and the cove | Carry heavy oil cans across the island and up the spiral stair (three full turns) | Stairs + full hands + monsters = chaos |
| **Fog horn** | Fog signal house | Sound the horn when fog hides the light | Pure timing and teamwork ("NOW! BLOW IT NOW!") |
| **Salvage** | The cove and the sea | Fish crates out of the water for money | Greedy players get knocked in by eels |
| **Defense** | Everywhere | Shove creatures off the rocks and the tower | Slapstick combat |
| **Radio** *(planned)* | Watch room | Ships call in. Answer them for bonus pay or warnings | One player has to talk while everyone else panics |
| **Clockwork** ✅ | Watch room | When it jams the lens stops turning: hold E to free it and wind it up | Someone always gets stuck halfway up the tower |
| **Fire fighting** ✅ | Anywhere | Lightning starts fires: fill a bucket at the rain barrel or in the sea | Bucket chains up the stairs |
| **Rowboat** ✅ | Jetty | Row out to supply buoys and wrecks, haul the cargo home | Splits the crew: high risk, high reward |

---

## 4. Creatures (bestiary)

| Creature | Behavior | Counter | In prototype |
|---|---|---|---|
| **Brine Crab** | Climbs the rocks, then the tower, then smashes the lamp glass | Shove it off. The lamp beam scares it | ✅ |
| **Gull Thieves** | Snatch oil cans left outside and fly off with them | Yell, whack them or throw things at them | ✅ (night 2+) |
| **Hermit Crab** | Heavy; sits on the lamp glass and cracks it | Two keepers lift it together and throw it into the sea | ✅ (night 3+) |
| **Tide Eel** | Rears up by the jetty and knocks keepers into the sea (and out of the rowboat) | Whack it while it's up | ✅ (night 4+) |
| **The Giant Crab** *(boss, night 7)* | Wades in, climbs the tower and smashes the glass. Dawn waits until it's gone | The whole crew whacks it together to push it off, three times | ✅ |
| **Snuffer** | Invisible in the dark, puts out lanterns | Only visible in the beam | Planned |

---

## 5. Weather (night modifiers)

| Weather | Effect | In prototype |
|---|---|---|
| **Storm** (always, getting worse) | Rain, waves, wind gusts push keepers around | ✅ |
| **Fog bank** | The light is useless for ships. Only the horn works | ✅ |
| **Lightning** | Flashes and thunder; strikes start fires | ✅ (fires from night 4) |
| **Clockwork jam** | The lens stops turning until someone frees the clockwork | ✅ (night 3+) |
| **Gale** | Massive gusts. Loose items blow into the sea | Planned |
| **Rogue wave** | Alarm, then a wave knocks over everyone outside, sweeps things away, floods the tower and the houses and can jam the clockwork | ✅ (night 5+) |
| **Dead calm** | No wind, no rain... and twice as many creatures | Planned |

---

## 6. Upgrades (the shop at dawn)

Current set: **Big Tank, Clean Wick, Wide Lens, Thick Glass, Supply Contract, Fast Lens Motor, Sea Legs, Big Horn,
Toolbox (frees a jammed clockwork faster), Long Oars (faster rowing).**
The shop offers 3 random ones each dawn; prices go up each time you buy the same one.
Planned: flare gun, harpoon, an oil hoist up the stairwell, lightning rod, rope railing, second lamp mirror, ship radio.

## 7. Meta progression (between runs)

- **New lighthouses**, each with its own layout and twist:
  *Rock Point* (the starter), *Twin Towers* (two lamps, one crew), *The Ice Light* (slippery floors, seals), *Stilt Light* (in a swamp, the floor can collapse), *The Rig* (an abandoned offshore platform).
- **Keeper tools** you can start with (lantern upgrade, boathook, grappling hook).
- **Cosmetics**: hats, beards, raincoat colors, pipe, parrot. Earned by achievements ("Survive a night without the lamp").
- **Bestiary / logbook**: first encounters unlock pages. This is good for wishlists and screenshots.
- **Daily storm**: a fixed random seed per day, with a leaderboard for money earned.

## 8. Friendslop features (what makes clips go viral)

- ✅ **Proximity voice chat**: louder up close, muffled through walls, push to talk or open mic. It runs over the game's own
  connection now; with Steam lobbies it could move to Steam's voice system.
- Shoving friends off the gallery, getting blown into the sea while carrying the last oil can.
- Physics: oil cans tumble down the stairwell, wreck salvage floats away on the current.
- The horn is deafening if you stand next to it.

## 9. Scope and what to build next (in order)

1. ✅ **Prototype**: one lighthouse, Brine Crabs, ships, fuel, glass, horn, fog, storm, the shop, a 3-strike rule.
2. ✅ **Content pass 1**: a season of 7 nights with the giant crab on night 7, gulls, hermit crabs, eels, the clockwork,
   lightning fires, rogue waves, the rowboat with supply buoys and wreck sites. *Still open:* gale nights, the radio.
3. **Feel pass**: ✅ real models, sounds and music (free assets, see CREDITS.md), ✅ animated keepers and crabs,
   ✅ new UI with a settings menu, ✅ third person view, ✅ proximity voice, ✅ controller support and key rebinding,
   ✅ graphics quality settings, ✅ dawn gulls and creaking wood, ✅ an accurate light station (a slender tower with one
   spiral stair, a watch room with the lens clockwork, a lantern with a Fresnel lens, a keeper's cottage and a fog signal
   house), ✅ one art style for everything (the world is painted in the plush keepers' soft toy look instead of
   photo textures), ✅ smaller keepers, a wider spiral stair, and keepers keep their footing in the wind.
   Still to do: an original keeper character (the Godot plush is a stand-in); when it comes, keep it soft and toy-like
   so it matches the world (see scripts/toy_style.gd).
3b. ✅ **Multiplayer flow pass**: a clearer title screen (Play Solo / Host / Join, your keeper in your color, the version number),
   a join window with games on your network and recent servers, automatic port opening (UPnP) and an invite panel with Copy,
   clear connection messages (version, full, timed out, not found), unique names, a lobby in the cottage with a crew board,
   ready marks and the keeper's logbook, kick for the host, and per-person voice volume and mute.
   ✅ The season is saved at every dawn and can be continued from the menu (Play Solo / Host ask: continue or new).
   ✅ An end-of-season screen: the season's totals, what each keeper did, and a title for each keeper.
4. **Steam pass**: Steam lobbies (invites through Steam, no addresses at all), achievements, the store page, a trailer from the funniest clips.
5. **Content pass 2**: a second and third lighthouse, cosmetics, daily storm.

**Costs:** Godot is free. Publishing on Steam costs a one-time **$100** per game.
Everything else can stay free: the art, sounds and music come from CC0 / CC BY / MIT / OFL assets that allow
commercial use (credits are in CREDITS.md and on the in-game Credits screen). Budget for an original keeper character
(a freelance 3D artist, or keep it simple and model one yourself) before the Steam release.
