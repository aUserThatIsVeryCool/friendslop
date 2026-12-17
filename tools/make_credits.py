"""Generates CREDITS.md and scripts/credits.gd (the in-game credits screen) from one list.

Run from the project folder (where project.godot is):  python3 tools/make_credits.py
Add new assets to SECTIONS below, then run it again.
"""

CC0 = ("CC0 1.0 (public domain)", "https://creativecommons.org/publicdomain/zero/1.0/")
CC_BY = ("CC BY 4.0", "https://creativecommons.org/licenses/by/4.0/")
OFL = ("SIL Open Font License 1.1", "https://openfontlicense.org")
MIT = ("MIT License", "https://opensource.org/license/mit")
PH = "https://polyhaven.com/a/"
OGA = "https://opengameart.org/content/"

# (what, used for, author, license, link)
SECTIONS = [
    ("Music", "Kevin MacLeod's music is CC BY 4.0: it may be used in commercial games as long as he is credited like this.", [
        ('"Netherworld Shanty"', "title screen", "Kevin MacLeod (incompetech.com)", CC_BY, "https://incompetech.com"),
        ('"Penumbra"', "calm night", "Kevin MacLeod (incompetech.com)", CC_BY, "https://incompetech.com"),
        ('"Darkling"', "danger at night", "Kevin MacLeod (incompetech.com)", CC_BY, "https://incompetech.com"),
        ('"Captain Scurvy"', "dawn", "Kevin MacLeod (incompetech.com)", CC_BY, "https://incompetech.com"),
        ('"Light Sting", "Der Kleber Sting", "Danse Macabre - Big Hit 1", "Loping Sting"', "short jingles",
         "Kevin MacLeod (incompetech.com)", CC_BY, "https://incompetech.com"),
    ]),
    ("Keeper character", "", [
        ("Godot Plush Character", "the keepers (tinted per player)", "Tibo (gtibo)", MIT,
         "https://github.com/gtibo/Godot-Plush-Character"),
    ]),
    ("3D models", "", [
        ("Brine Crab: Crab low poly animated 3d model", "the creatures", "methodical pixel", CC0,
         OGA + "crab-low-poly-animated-3d-model"),
        ("Dutch Ship Medium", "ships", "James Ray Cock, Rico Cilliers, Nicolò Zubbini", CC0, PH + "dutch_ship_medium"),
        ("Metal Jerrycan Green", "oil cans", "Ulan Cabanilla", CC0, PH + "metal_jerrycan_green"),
        ("Barrel 01", "oil barrels", "Jorge Camacho", CC0, PH + "Barrel_01"),
        ("Wooden Crate 02", "supply crates", "James Ray Cock, Jurita Burger", CC0, PH + "wooden_crate_02"),
        ("Seadogs Compass", "brass compass", "Benny Weimer", CC0, PH + "seadogs_compass"),
        ("Treasure Chest", "sea chest", "Rico Cilliers", CC0, PH + "treasure_chest"),
        ("Lifebuoy", "life rings", "Hank Kaamura", CC0, PH + "lifebuoy"),
        ("Fishermans Hat", "keeper hats", "PierreB3D", CC0, PH + "fishermans_hat"),
        ("Wooden Lantern 01", "keeper lanterns, jetty", "James Ray Cock", CC0, PH + "wooden_lantern_01"),
        ("Vintage Oil Lamp", "table lamp", "Monsta3D", CC0, PH + "vintage_oil_lamp"),
        ("Vintage Day Bed", "the bunk", "Aron Łyczek", CC0, PH + "vintage_day_bed"),
        ("Wooden Table 01", "table", "Ethan Place", CC0, PH + "WoodenTable_01"),
        ("Painted Wooden Stool", "stool", "Kirill Sannikov", CC0, PH + "painted_wooden_stool"),
        ("Worn Metal Rack", "oil shelf", "Luca B", CC0, PH + "worn_metal_rack"),
        ("Wall Clock", "clock", "PierreB3D", CC0, PH + "wall_clock"),
        ("Ocean Buoy", "buoys", "Mateusz Sadek", CC0, PH + "ocean_buoy"),
        ("Wooden Bucket 01", "buckets", "James Ray Cock", CC0, PH + "wooden_bucket_01"),
        ("Rock 07, Rock 09", "boulders", "Jenelle van Heerden", CC0, PH + "rock_07"),
        ("Lambis Shell", "hermit crab shell", "Kuutti Siitonen", CC0, PH + "lambis_shell"),
        ("Wooden Bucket 02", "water buckets", "James Ray Cock", CC0, PH + "wooden_bucket_02"),
        ("Lateral Sea Marker", "supply buoys", "James Ray Cock, Kuutti Siitonen", CC0, PH + "lateral_sea_marker"),
        ("Animated Animals Low Poly (Eagle, recoloured as a gull)", "seagulls", "Quaternius", CC0,
         OGA + "animated-animales-low-poly"),
    ]),
    ("Textures", "", [
        ("Low Tide Rocks", "island rock", "Dimitrios Savva", CC0, PH + "low_tide_rocks"),
        ("Aerial Grass Rock", "island grass", "Rob Tuytel", CC0, PH + "aerial_grass_rock"),
        ("Painted Plaster Wall", "tower paint, cottage walls", "Amal Kumar", CC0, PH + "painted_plaster_wall"),
        ("Plastered Stone Wall", "tower inside", "Rob Tuytel", CC0, PH + "plastered_stone_wall"),
        ("Old Wood Floor", "floors", "Guillaume Monsergent", CC0, PH + "old_wood_floor"),
        ("Old Planks 02", "jetty, doors", "Rob Tuytel", CC0, PH + "old_planks_02"),
        ("Metal Grate Rusty", "gallery deck", "Rob Tuytel, Dimitrios Savva", CC0, PH + "metal_grate_rusty"),
        ("Green Metal Rust", "iron stairs, railing", "Rob Tuytel", CC0, PH + "green_metal_rust"),
        ("Clay Roof Tiles 02", "cottage and fog house roofs", "Amal Kumar", CC0, PH + "clay_roof_tiles_02"),
        ("Monastery Stone Floor", "granite base, stone floors", "Amal Kumar", CC0, PH + "monastery_stone_floor"),
    ]),
    ("Sound effects", "", [
        ("Foghorn *4 BLASTS*", "fog horn", "SoundsExciting (Freesound)", CC0, "https://freesound.org/s/543897/"),
        ("100 CC0 SFX", "ship bell, hammer, pop, explosion, boss slam, clockwork jam", "rubberduck", CC0, OGA + "100-cc0-sfx"),
        ("100 CC0 SFX #2", "thunder, wooden and wet footsteps, clockwork whirr", "rubberduck", CC0, OGA + "100-cc0-sfx-2"),
        ("80 CC0 creature SFX", "crab screech, boss roar, eel hiss", "rubberduck", CC0, OGA + "80-cc0-creature-sfx"),
        ("40 CC0 water / splash / slime SFX", "splash, glug", "rubberduck", CC0, OGA + "40-cc0-water-splash-slime-sfx"),
        ("75 CC0 breaking / falling / hit SFX", "thud", "rubberduck", CC0, OGA + "75-cc0-breaking-falling-hit-sfx"),
        ("30 CC0 SFX loops", "wave alarm", "rubberduck", CC0, OGA + "30-cc0-sfx-loops"),
        ("Glass Break", "lamp glass crash", "TinyWorlds", CC0, OGA + "glass-break"),
        ("Battle at Sea", "shipwreck", "Thimras", CC0, OGA + "battle-at-sea"),
        ("50 RPG sound effects", "coins, footsteps on rock, latch", "Kenney", CC0, OGA + "50-rpg-sound-effects"),
        ("Interface Sounds", "menu clicks, clockwork ticks", "Kenney", CC0, OGA + "interface-sounds"),
        ("Beach Ocean Waves (from Freesound: jasinski)", "sea", "qubodup", CC0, OGA + "beach-ocean-waves"),
        ("Water Waves (from Freesound: transitking)", "sea", "qubodup", CC0, OGA + "water-waves"),
        ("Wind Whoosh Loop", "wind, gusts", "SketchMan3", CC0, OGA + "wind-whoosh-loop"),
        ("amb rain loop 1", "rain", "Kresiek The Furry", CC0, OGA + "amb-rain-loop-1"),
        ("Seagulls", "gull calls", "Joker313 (Freesound)", CC0, "https://freesound.org/s/683400/"),
        ("Seagull", "gull calls", "poodaddy69 (Freesound)", CC0, "https://freesound.org/s/496203/"),
        ("Seagulls", "dawn gulls", "Vurca (Freesound)", CC0, "https://freesound.org/s/318092/"),
        ("Seagulls", "scared gulls", "nigelcoop (Freesound)", CC0, "https://freesound.org/s/73497/"),
        ("Log fire", "fire", "TheWoodlandNomad (Freesound)", CC0, "https://freesound.org/s/363092/"),
        ("Steam", "doused fire", "Ekrcoaster (Freesound)", CC0, "https://freesound.org/s/666290/"),
        ("50 RPG sound effects (creaks)", "creaking tower", "Kenney", CC0, OGA + "50-rpg-sound-effects"),
    ]),
    ("Fonts", "", [
        ("Lilita One", "headings", "Juan Montoreano", OFL, "https://fonts.google.com/specimen/Lilita+One"),
        ("Nunito", "text", "The Nunito Project Authors", OFL, "https://fonts.google.com/specimen/Nunito"),
    ]),
    ("Engine", "", [
        ("Godot Engine", "", "Juan Linietsky, Ariel Manzur and contributors", MIT, "https://godotengine.org/license"),
    ]),
]

# --- CREDITS.md --------------------------------------------------------------------------------------------
md = ["# Credits", "",
      "Lighthouse Night uses these free assets. Thank you to everyone who shares their work!", "",
      "The game's code, the island layout, the icons in `ui/icons/` and the voice sounds (made in code) were made for this game.",
      "License files that must ship with the game: `assets/characters/godot_plush/LICENSE.md` (MIT), "
      "`assets/fonts/*/OFL.txt` (OFL). The CC BY music needs the credit lines below somewhere players can see them: "
      "they are on the in-game Credits screen (`scripts/credits.gd`).", ""]
for title, note, items in SECTIONS:
    md += ["## " + title, ""]
    if note:
        md += [note, ""]
    md += ["| Asset | Used for | Author | License |", "|---|---|---|---|"]
    for what, use, author, lic, link in items:
        md.append("| [%s](%s) | %s | %s | [%s](%s) |" % (what.replace("|", "/"), link, use, author, lic[0], lic[1]))
    md.append("")
md += ["## Kevin MacLeod attribution (exact text)", ""]
for what, _use, _author, _lic, _link in SECTIONS[0][2]:
    md.append("- %s Kevin MacLeod (incompetech.com). Licensed under Creative Commons: By Attribution 4.0 License, "
              "http://creativecommons.org/licenses/by/4.0/" % what)
md.append("")
open("CREDITS.md", "w", encoding="utf-8").write("\n".join(md))
print("wrote CREDITS.md")

# --- scripts/credits.gd -----------------------------------------------------------------------------------
bb = ["[center][color=#ffcc6b][b]LIGHTHOUSE NIGHT[/b][/color]\nThank you to everyone who shares their work for free![/center]\n"]
for title, note, items in SECTIONS:
    bb.append("\n[color=#ffcc6b][b]%s[/b][/color]" % title.upper())
    if note:
        bb.append("[color=#a8b5cc]%s[/color]" % note)
    for what, use, author, lic, link in items:
        line = "[b]%s[/b] by %s  [color=#a8b5cc](%s)[/color]" % (what, author, lic[0])
        if title == "Music":
            line = "%s by Kevin MacLeod (incompetech.com)\n    [color=#a8b5cc]Licensed under Creative Commons: By Attribution 4.0 License, http://creativecommons.org/licenses/by/4.0/[/color]" % what
        bb.append(line)
bb.append("\n[color=#ffcc6b][b]LICENSE: GODOT PLUSH CHARACTER[/b][/color]")
bb.append("[color=#a8b5cc]%s[/color]" % open("assets/characters/godot_plush/LICENSE.md", encoding="utf-8").read().strip())
text = "\n".join(bb).replace("\\", "\\\\").replace('"', '\\"')
gd = ['class_name Credits',
      '## The in-game credits screen text (BBCode). Generated by tools/make_credits.py: edit that, not this.',
      '',
      'const TEXT := "%s"' % text.replace("\n", "\\n"),
      '']
open("scripts/credits.gd", "w", encoding="utf-8").write("\n".join(gd))
print("wrote scripts/credits.gd")
