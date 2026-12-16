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
3. Repeat, harder. Three shipwrecks in one night and **the Lighthouse Authority fires you** (the run ends).

---

## 3. Jobs (the stations)

| Station | Where | What you do | Why it's fun |
|---|---|---|---|
| **The Lamp** | Top of the tower | Pour in oil, repair cracked glass (*planned:* clean salt off the lens) | Everyone's lives depend on it |
| **Oil runs** | Storage and the cove | Carry heavy oil cans up the ladders | Ladders + full hands + monsters = chaos |
| **Fog horn** | Watch room | Sound the horn when fog hides the light | Pure timing and teamwork ("NOW! BLOW IT NOW!") |
| **Salvage** | The cove and the sea | Fish crates out of the water for money | Greedy players get grabbed by eels |
| **Defense** | Everywhere | Shove creatures off the rocks and the tower | Slapstick combat |
| **Radio** *(planned)* | Watch room | Ships call in. Answer them for bonus pay or warnings | One player has to talk while everyone else panics |
| **Generator** *(planned)* | Basement | Crank it during lightning storms or the lens motor stops | Someone always gets stuck in the basement |
| **Rowboat** *(planned)* | Dock | Row out to rescue sailors from wrecks | High risk, high reward |

---

## 4. Creatures (bestiary)

| Creature | Behavior | Counter | In prototype |
|---|---|---|---|
| **Brine Crab** | Climbs the rocks, then the tower, then smashes the lamp glass | Shove it off. The lamp beam scares it | ✅ |
| **Gull Thieves** | Snatch oil cans and drop them in the sea | Yell, throw things at them | Planned |
| **Tide Eel** | Grabs keepers standing near the water | Stay out of the shallows, a buddy pulls you free | Planned |
| **Snuffer** | Invisible in the dark, puts out lanterns | Only visible in the beam | Planned |
| **Hermit Crab Swarm** | Carries off salvage | Herd them with light | Planned |
| **The Deep One** *(boss, night 7)* | Giant tentacles shake the tower | Everyone together: horn + beam + flare guns | Planned |

---

## 5. Weather (night modifiers)

| Weather | Effect | In prototype |
|---|---|---|
| **Storm** (always, getting worse) | Rain, waves, wind gusts push keepers around | ✅ |
| **Fog bank** | The light is useless for ships. Only the horn works | ✅ |
| **Lightning** | Flashes and thunder. *Planned:* strikes knock out the generator | ✅ (visual) |
| **Gale** | Massive gusts. Loose items blow into the sea | Planned |
| **Rogue wave** | Washes over the lower rocks and sweeps things away | Planned |
| **Dead calm** | No wind, no rain... and twice as many creatures | Planned |

---

## 6. Upgrades (the shop at dawn)

Prototype set: **Big Tank, Clean Wick, Wide Lens, Thick Glass, Supply Contract, Fast Lens Motor, Sea Legs, Big Horn.**
The shop offers 3 random ones each dawn; prices go up each time you buy the same one.
Planned: flare gun, harpoon, oil pulley lift between floors, lightning rod, rope railing, second lamp mirror, ship radio.

## 7. Meta progression (between runs)

- **New lighthouses**, each with its own layout and twist:
  *Rock Point* (the starter), *Twin Towers* (two lamps, one crew), *The Ice Light* (slippery floors, seals), *Stilt Light* (in a swamp, the floor can collapse), *The Rig* (an abandoned offshore platform).
- **Keeper tools** you can start with (lantern upgrade, boathook, grappling hook).
- **Cosmetics**: hats, beards, raincoat colors, pipe, parrot. Earned by achievements ("Survive a night without the lamp").
- **Bestiary / logbook**: first encounters unlock pages. This is good for wishlists and screenshots.
- **Daily storm**: a fixed random seed per day, with a leaderboard for money earned.

## 8. Friendslop features (what makes clips go viral)

- **Proximity voice chat where the storm is loud**: you have to yell. *(Planned, Godot can capture the microphone)*
- Shoving friends off the gallery, getting blown into the sea while carrying the last oil can.
- Physics: oil cans tumble down the hatches, wreck salvage floats away on the current.
- The horn is deafening if you stand next to it.

## 9. Scope and what to build next (in order)

1. ✅ **Prototype** (this repo): one lighthouse, Brine Crabs, ships, fuel, glass, horn, fog, storm, the shop, a 3-strike rule.
   Nights are 4 minutes and simply repeat, getting harder each time (the 7-night season comes next).
2. **Content pass 1**: 2 more creatures, the generator, the rowboat, gale + rogue wave, the boss night, a run of 7 nights.
3. **Feel pass**: ✅ real models, sounds and music (free assets, see CREDITS.md), ✅ animated keepers and crabs,
   ✅ new UI with a settings menu, ✅ third person view. Still to do: an original keeper character (the Godot plush
   is a stand-in), proximity voice, controller support.
4. **Steam pass**: Steam lobbies (no more IP addresses), achievements, the store page, a trailer from the funniest clips.
5. **Content pass 2**: a second and third lighthouse, cosmetics, daily storm.

**Costs:** Godot is free. Publishing on Steam costs a one-time **$100** per game.
Everything else can stay free: the art, sounds and music come from CC0 / CC BY / MIT / OFL assets that allow
commercial use (credits are in CREDITS.md and on the in-game Credits screen). Budget for an original keeper character
(a freelance 3D artist, or keep it simple and model one yourself) before the Steam release.
