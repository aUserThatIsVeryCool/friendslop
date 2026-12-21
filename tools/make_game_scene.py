"""Generates scenes/game.tscn: the island, the tower, the weather and the night.

Run from the project folder (where project.godot is):  python3 tools/make_game_scene.py scenes/game.tscn
(The scene is generated so the layout stays in one readable place. Edit this file,
not game.tscn, then run it again.)
"""
import math, random, sys

OUT = sys.argv[1] if len(sys.argv) > 1 else "scenes/game.tscn"
random.seed(7)

ext = []      # (type, path, id)
subs = []     # text blocks
nodes = []    # text blocks
_sub_id = [0]
_ext_cache = {}


def v3(x, y, z):
    return "Vector3(%s, %s, %s)" % (fmt(x), fmt(y), fmt(z))


def col(r, g, b, a=1.0):
    return "Color(%s, %s, %s, %s)" % (fmt(r), fmt(g), fmt(b), fmt(a))


def fmt(x):
    if isinstance(x, str):
        return x
    s = ("%.4f" % x).rstrip("0").rstrip(".")
    if s in ("-0", ""):
        s = "0"
    return s


def ext_res(kind, path):
    if path in _ext_cache:
        return _ext_cache[path]
    rid = "%d_%s" % (len(ext) + 1, path.split("/")[-1].split(".")[0])
    ext.append((kind, path, rid))
    _ext_cache[path] = 'ExtResource("%s")' % rid
    return _ext_cache[path]


def sub(kind, **props):
    _sub_id[0] += 1
    sid = "%s_%d" % (kind.lower(), _sub_id[0])
    lines = ['[sub_resource type="%s" id="%s"]' % (kind, sid)]
    for k, v in props.items():
        lines.append("%s = %s" % (k.replace("__", "/"), v))
    subs.append("\n".join(lines))
    return 'SubResource("%s")' % sid


def node(name, kind, parent=".", groups=None, **props):
    header = '[node name="%s" type="%s"' % (name, kind)
    if parent is not None:
        header += ' parent="%s"' % parent
    if groups:
        header += " groups=[%s]" % ", ".join('"%s"' % g for g in groups)
    header += "]"
    lines = [header]
    for k, v in props.items():
        lines.append("%s = %s" % (k.replace("__", "/"), v))
    nodes.append("\n".join(lines))


def instance(name, res, parent=".", **props):
    lines = ['[node name="%s" parent="%s" instance=%s]' % (name, parent, res)]
    for k, v in props.items():
        lines.append("%s = %s" % (k.replace("__", "/"), v))
    nodes.append("\n".join(lines))


def model(name, asset, parent=".", pos=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    """Places a Poly Haven model (assets/models/<asset>/<asset>_1k.gltf)."""
    res = ext_res("PackedScene", "res://assets/models/%s/%s_1k.gltf" % (asset, asset))
    s = scale if isinstance(scale, tuple) else (scale, scale, scale)
    instance(name, res, parent, position=v3(*pos), rotation_degrees=v3(*rot), scale=v3(*s))


def mat(r, g, b, a=1.0, rough=0.8, metal=0.0, emission=None, energy=1.0, transparent=False, unshaded=False):
    props = {"albedo_color": col(r, g, b, a), "roughness": fmt(rough)}
    if metal:
        props["metallic"] = fmt(metal)
    if transparent:
        props["transparency"] = "1"
    if unshaded:
        props["shading_mode"] = "0"
    if emission:
        props["emission_enabled"] = "true"
        props["emission"] = col(*emission)
        props["emission_energy_multiplier"] = fmt(energy)
    return sub("StandardMaterial3D", **props)


def tex(texture, part):
    return ext_res("Texture2D", "res://assets/textures/%s/%s_%s_1k.jpg" % (texture, texture, part))


def pbr(texture, scale=0.5, tint=(1, 1, 1), metal=0.0, world=True):
    """A Poly Haven texture set, projected from the world so it fits any shape
    (world=False: projected along the object's own axes, e.g. for a tilted roof)."""
    props = {
        "albedo_color": col(*tint),
        "albedo_texture": tex(texture, "diff"),
        "orm_texture": tex(texture, "arm"),
        "normal_enabled": "true",
        "normal_texture": tex(texture, "nor_gl"),
        "uv1_scale": v3(scale, scale, scale),
        "uv1_triplanar": "true",
        "uv1_world_triplanar": "true" if world else "false",
        "texture_filter": "5",  # linear, mipmaps, anisotropic
    }
    if metal:
        props["metallic"] = fmt(metal)
    return sub("ORMMaterial3D", **props)


# --- Resources -----------------------------------------------------------------------------------
GAME_SCRIPT = ext_res("Script", "res://scripts/game.gd")
HUD_SCENE = ext_res("PackedScene", "res://scenes/hud.tscn")
WEATHER_SCRIPT = ext_res("Script", "res://scripts/weather.gd")
LAMP_SCRIPT = ext_res("Script", "res://scripts/lamp.gd")
BOBBER_SCRIPT = ext_res("Script", "res://scripts/bobber.gd")
SEA_SHADER = ext_res("Shader", "res://shaders/sea.gdshader")
BEAM_SHADER = ext_res("Shader", "res://shaders/beam.gdshader")
STRIPES_SHADER = ext_res("Shader", "res://shaders/stripes.gdshader")
TERRAIN_SHADER = ext_res("Shader", "res://shaders/terrain.gdshader")
LABEL_FONT = ext_res("FontFile", "res://assets/fonts/Lilita_One/LilitaOne-Regular.ttf")
HAZARDS_SCRIPT = ext_res("Script", "res://scripts/hazards.gd")
SITES_SCRIPT = ext_res("Script", "res://scripts/sites.gd")
ROWBOAT_SCENE = ext_res("PackedScene", "res://scenes/rowboat.tscn")
STAIRS_SCRIPT = ext_res("Script", "res://scripts/stairs.gd")
FLICKER_SCRIPT = ext_res("Script", "res://scripts/flicker.gd")
ISLAND_SCRIPT = ext_res("Script", "res://scripts/island.gd")
CLOCKWORK_SCRIPT = ext_res("Script", "res://scripts/clockwork.gd")
CREW_BOARD_SCRIPT = ext_res("Script", "res://scripts/crew_board.gd")

terrain = sub("ShaderMaterial", shader=TERRAIN_SHADER,
              shader_parameter__rock_albedo=tex("low_tide_rocks", "diff"),
              shader_parameter__rock_arm=tex("low_tide_rocks", "arm"),
              shader_parameter__grass_albedo=tex("aerial_grass_rock", "diff"),
              shader_parameter__grass_arm=tex("aerial_grass_rock", "arm"))
reef_rock = pbr("low_tide_rocks", 0.5, (0.55, 0.55, 0.6))
plaster = pbr("painted_plaster_wall", 0.45, (0.74, 0.66, 0.56))
floor_wood = pbr("old_wood_floor", 0.5)
planks = pbr("old_planks_02", 0.6, (0.85, 0.8, 0.75))
dark_planks = pbr("old_planks_02", 0.8, (0.45, 0.38, 0.32))
grate = pbr("metal_grate_rusty", 0.7, (0.62, 0.62, 0.64), metal=0.6)
rusty = pbr("green_metal_rust", 0.6, (0.35, 0.4, 0.38), metal=0.5)
roof_paint = pbr("green_metal_rust", 0.6, (0.95, 0.25, 0.2), metal=0.3)
iron = mat(0.16, 0.17, 0.18, rough=0.5, metal=0.7)
brass = mat(0.85, 0.65, 0.25, rough=0.3, metal=0.9)
glass = mat(0.75, 0.88, 1.0, 0.12, rough=0.05, metal=0.2, transparent=True)
stripes = sub("ShaderMaterial", shader=STRIPES_SHADER,
              shader_parameter__plaster_albedo=tex("painted_plaster_wall", "diff"),
              shader_parameter__plaster_arm=tex("painted_plaster_wall", "arm"), shader_parameter__stripe_height="3.9",
              shader_parameter__stripe_offset="3.1")
storage_paint = mat(0.95, 0.75, 0.2, rough=0.8)
ruin_stone = pbr("plastered_stone_wall", 0.4, (0.55, 0.55, 0.57))


def warm_light(name, parent, pos, energy=1.0, rng=5.0, shadow=False, flicker=False):
    props = dict(position=v3(*pos), light_color=col(1.0, 0.75, 0.45), light_energy=fmt(energy), omni_range=fmt(rng))
    if shadow:
        props["shadow_enabled"] = "true"
    if flicker:
        props["script"] = FLICKER_SCRIPT
    node(name, "OmniLight3D", parent=parent, **props)


# --- Root ------------------------------------------------------------------------------------------
node("Game", "Node3D", parent=None, script=GAME_SCRIPT)

# --- Weather (sky, moon, rain, sounds) ---------------------------------------------------------------
sky_mat = sub("ProceduralSkyMaterial",
              sky_top_color=col(0.01, 0.015, 0.035), sky_horizon_color=col(0.05, 0.07, 0.11),
              ground_bottom_color=col(0.01, 0.015, 0.035), ground_horizon_color=col(0.05, 0.07, 0.11),
              sun_angle_max="1.0")
sky = sub("Sky", sky_material=sky_mat)
env = sub("Environment", background_mode="2", sky=sky,
          ambient_light_source="2", ambient_light_color=col(0.32, 0.38, 0.55), ambient_light_energy="0.5",
          tonemap_mode="3", tonemap_exposure="1.1",
          ssao_enabled="true", ssao_radius="0.8", ssao_intensity="1.5",
          glow_enabled="true", glow_intensity="0.7", glow_bloom="0.04",
          fog_enabled="true", fog_light_color=col(0.05, 0.07, 0.1), fog_density="0.01", fog_sky_affect="0.7")
node("Weather", "Node3D", script=WEATHER_SCRIPT)
node("WorldEnvironment", "WorldEnvironment", parent="Weather", environment=env)
node("Moon", "DirectionalLight3D", parent="Weather", position=v3(0, 30, 0), rotation_degrees=v3(-40, -30, 0),
     light_color=col(0.55, 0.65, 0.9), light_energy="0.12", shadow_enabled="true",
     directional_shadow_max_distance="80.0")
rain_process = sub("ParticleProcessMaterial", particle_flag_align_y="true", emission_shape="3",
                   emission_box_extents=v3(18, 1, 18), direction=v3(0, -1, 0), spread="2.0",
                   initial_velocity_min="14.0", initial_velocity_max="18.0", gravity=v3(0, -40, 0))
rain_mat = sub("StandardMaterial3D", transparency="1", shading_mode="0", albedo_color=col(0.7, 0.8, 1.0, 0.35))
rain_mesh = sub("BoxMesh", material=rain_mat, size=v3(0.012, 0.55, 0.012))
node("Rain", "GPUParticles3D", parent="Weather", position=v3(0, 12, 0), amount="2000", lifetime="0.9",
     local_coords="false", visibility_aabb="AABB(-30, -40, -30, 60, 50, 60)",
     process_material=rain_process, draw_pass_1=rain_mesh)
node("WindSound", "AudioStreamPlayer", parent="Weather")
node("RainSound", "AudioStreamPlayer", parent="Weather")

# --- Sea -----------------------------------------------------------------------------------------------
sea_mat = sub("ShaderMaterial", render_priority="0", shader=SEA_SHADER)
sea_mesh = sub("PlaneMesh", material=sea_mat, size="Vector2(300, 300)", subdivide_width="150", subdivide_depth="150")
node("Sea", "MeshInstance3D", mesh=sea_mesh, cast_shadow="0",
     custom_aabb="AABB(-150, -3, -150, 300, 6, 300)")

# --- Island ---------------------------------------------------------------------------------------------
# The ground is built in code from scripts/layout.gd (island.gd): a flat yard around the tower, hills,
# cliffs and the cove ramp. Things under Island/OnGround are set onto the ground (their y = height above it).
node("Island", "Node3D", script=ISLAND_SCRIPT, ground_material=terrain)
node("OnGround", "Node3D", parent="Island")


def building_distance(x, z):
    """Same as Layout.building_distance(): how far a point is from the cottage or the fog signal house."""
    best = 1e9
    for (cx, cz), (hx, hz) in (((-9.0, 3.0), (3.0, 4.5)), ((10.5, 1.5), (1.8, 2.0))):
        best = min(best, math.hypot(max(abs(x - cx) - hx, 0.0), max(abs(z - cz) - hz, 0.0)))
    return best


def shore_r(a):
    """Same as Layout.shore_radius() (angle in radians, 0 = the cove side)."""
    a = math.atan2(math.sin(a), math.cos(a))
    bay = math.exp(-((a / 0.8) ** 2))
    wobble = 0.9 * math.sin(3 * a + 0.7) + 0.6 * math.sin(5 * a + 2.1) + 0.35 * math.sin(9 * a + 0.3)
    return 21.3 - 7.0 * bay + wobble * (1 - bay)


node("Decor", "Node3D")
# Boulders around the shore (scanned rocks from Poly Haven, scaled up).
for i in range(34):
    a = (i / 34.0) * math.tau + random.uniform(-0.05, 0.05)
    if abs(math.atan2(math.sin(a), math.cos(a))) < 0.32:
        continue  # the cove
    r = shore_r(a) + random.uniform(-0.3, 1.6)
    y = random.uniform(-0.8, 1.6)
    if random.random() < 0.7:
        asset, s = "rock_07", random.uniform(7.0, 11.0)
    else:
        asset, s = "rock_09", random.uniform(16.0, 24.0)
    model("Boulder%d" % i, asset, "Decor", pos=(math.sin(a) * r, y, math.cos(a) * r),
          rot=(random.uniform(-25, 25), random.uniform(0, 360), random.uniform(-25, 25)), scale=s)
# The reef: jagged rocks further out (the thing ships must not hit).
reef_mesh = sub("CylinderMesh", material=reef_rock, top_radius="0.1", bottom_radius="1.2", height="3.0", radial_segments="7", rings="2")
for i in range(48):
    a = random.uniform(0, math.tau)
    if abs(math.atan2(math.sin(a), math.cos(a))) < 0.5:
        continue
    r = random.uniform(30.0, 36.0)
    s = random.uniform(0.6, 1.6)
    node("Reef%d" % i, "MeshInstance3D", parent="Decor", position=v3(math.sin(a) * r, random.uniform(-0.8, 0.2), math.cos(a) * r),
         rotation_degrees=v3(random.uniform(-15, 15), random.uniform(0, 360), random.uniform(-15, 15)),
         scale=v3(s, s * random.uniform(0.7, 1.4), s), mesh=reef_mesh)
# Buoys bobbing past the reef, each with a blinking red light.
for i, angle in enumerate([50, 165, 290]):
    a = math.radians(angle)
    node("Buoy%d" % i, "Node3D", parent="Decor", position=v3(math.sin(a) * 41, 0, math.cos(a) * 41), script=BOBBER_SCRIPT,
         metadata__blink="true")
    model("Model", "ocean_buoy", "Decor/Buoy%d" % i, pos=(0, -0.2, 0), scale=1.2)
    node("Light", "OmniLight3D", parent="Decor/Buoy%d" % i, position=v3(0, 2.3, 0), light_color=col(1.0, 0.2, 0.15),
         light_energy="2.0", omni_range="7.0")
# A little wooden jetty next to the cove.
plank = sub("BoxMesh", material=planks, size=v3(1.6, 0.12, 7.0))
post = sub("CylinderMesh", material=dark_planks, top_radius="0.1", bottom_radius="0.1", height="3.4")
# The deck sits 3 cm above the ground, so the grass never shows through it.
node("Jetty", "StaticBody3D", parent="Decor", position=v3(3.4, 2.47, 16.0))
node("Deck", "MeshInstance3D", parent="Decor/Jetty", mesh=plank)
node("Shape", "CollisionShape3D", parent="Decor/Jetty", shape=sub("BoxShape3D", size=v3(1.6, 0.12, 7.0)))
for i, z in enumerate([-3.2, -1.0, 1.2, 3.3]):
    for j, x in enumerate([-0.7, 0.7]):
        node("Post%d%d" % (i, j), "MeshInstance3D", parent="Decor/Jetty", position=v3(x, -1.6, z), mesh=post)
model("Lantern", "wooden_lantern_01", "Decor/Jetty", pos=(0.7, 0.07, 3.3), scale=0.9)
warm_light("LanternLight", "Decor/Jetty", (0.7, 0.35, 3.3), 1.6, 8.0)
model("Barrel", "Barrel_01", "Decor/Jetty", pos=(-0.45, 0.06, -2.6), rot=(0, 30, 0))
model("Bucket", "wooden_bucket_01", "Decor/Jetty", pos=(0.4, 0.06, -2.9), rot=(0, 70, 0))
# A signpost at the top of the cove ramp.
node("CoveSign", "Node3D", parent="Decor", position=v3(2.9, 2.5, 9.4), rotation_degrees=v3(0, 200, 0))
node("Post", "MeshInstance3D", parent="Decor/CoveSign", position=v3(0, 0.75, 0),
     mesh=sub("CylinderMesh", material=dark_planks, top_radius="0.06", bottom_radius="0.07", height="1.5"))
node("Board", "MeshInstance3D", parent="Decor/CoveSign", position=v3(0, 1.35, 0.06),
     mesh=sub("BoxMesh", material=dark_planks, size=v3(1.2, 0.42, 0.04)))
node("Text", "Label3D", parent="Decor/CoveSign/Board", position=v3(0, 0, 0.025), pixel_size="0.0032", shaded="true",
     font=LABEL_FONT, font_size="36", outline_size="0", modulate=col(0.95, 0.88, 0.7), text='"THE COVE\\nflotsam washes up here"')
# Barrels and a lantern by the tower door. The barrels catch rain water: fill buckets here.
node("DoorBarrels", "StaticBody3D", parent="Decor", position=v3(1.5, 2.5, 5.6), metadata__station='"rain_barrel"')
model("BarrelA", "Barrel_01", "Decor/DoorBarrels", rot=(0, 20, 0))
model("BarrelB", "Barrel_01", "Decor/DoorBarrels", pos=(0.62, 0, -0.25), rot=(0, 75, 0))
node("Shape", "CollisionShape3D", parent="Decor/DoorBarrels", position=v3(0.3, 0.45, -0.12),
     shape=sub("BoxShape3D", size=v3(1.2, 0.9, 0.65)))
model("DoorLantern", "wooden_lantern_01", "Decor", pos=(-1.3, 2.5, 5.6), rot=(0, 25, 0), scale=0.9)
warm_light("DoorLight", "Decor", (-1.3, 3.0, 5.85), 1.2, 6.0)

# --- Out on the island (set onto the ground by island.gd: y here = height above the ground) ---
LAND = "Island/OnGround"
# Lamp posts lighting the way down to the cove and the jetty.
lamp_pole = sub("CylinderMesh", material=dark_planks, top_radius="0.07", bottom_radius="0.09", height="2.6")
for i, (x, z) in enumerate(((-3.3, 9.8), (4.7, 12.0), (-4.4, 7.6))):
    post_path = LAND + "/LampPost%d" % i
    node("LampPost%d" % i, "StaticBody3D", parent=LAND, position=v3(x, 0, z))
    node("Pole", "MeshInstance3D", parent=post_path, position=v3(0, 1.3, 0), mesh=lamp_pole)
    node("Arm", "MeshInstance3D", parent=post_path, position=v3(0.25, 2.5, 0),
         mesh=sub("BoxMesh", material=dark_planks, size=v3(0.6, 0.08, 0.08)))
    model("Lantern", "wooden_lantern_01", post_path, pos=(0.5, 1.95, 0), scale=0.6)
    warm_light("Light", post_path, (0.5, 2.2, 0), 1.3, 7.0, flicker=True)
    node("Shape", "CollisionShape3D", parent=post_path, position=v3(0, 1.3, 0),
         shape=sub("CylinderShape3D", radius="0.12", height="2.6"))
# A rope fence along the top of the cove.
fence_post = sub("CylinderMesh", material=dark_planks, top_radius="0.06", bottom_radius="0.07", height="1.1")
rope = sub("CylinderMesh", material=mat(0.55, 0.45, 0.3, rough=1.0), top_radius="0.025", bottom_radius="0.025", height="1.0")
for side, zs in ((-3.6, (9.4, 10.8, 12.2, 13.6)), (3.6, (9.4, 10.8, 12.0))):
    for i, z in enumerate(zs):
        name = "Fence%s%d" % ("L" if side < 0 else "R", i)
        node(name, "MeshInstance3D", parent=LAND, position=v3(side, 0.5, z), mesh=fence_post)
        if i + 1 < len(zs):
            length = zs[i + 1] - z
            node(name + "Rope", "MeshInstance3D", parent=LAND, position=v3(side, 0.85, z + length / 2),
                 rotation_degrees=v3(90, 0, 0), scale=v3(1, length, 1), mesh=rope)

# Stepping stones from the tower door to the keeper's cottage and to the fog signal house.
path_stone = sub("CylinderMesh", material=pbr("monastery_stone_floor", 0.6, (0.7, 0.7, 0.72)), top_radius="0.36", bottom_radius="0.4",
                 height="0.08", radial_segments="9")
for name, start, bend, end in (("ToCottage", (-1.8, 4.9), (-4.2, 5.0), (-6.6, 3.0)), ("ToFogHouse", (2.7, 4.4), (5.6, 4.1), (8.2, 1.6))):
    for i in range(7):
        t = (i + 0.5) / 7.0
        x = (1 - t) ** 2 * start[0] + 2 * (1 - t) * t * bend[0] + t * t * end[0]
        z = (1 - t) ** 2 * start[1] + 2 * (1 - t) * t * bend[1] + t * t * end[1]
        node("%s%d" % (name, i), "MeshInstance3D", parent=LAND, position=v3(x, 0.02, z), rotation_degrees=v3(0, random.uniform(0, 360), 0),
             mesh=path_stone, cast_shadow="0")

# The bluff: the ruins of the old watch post, a flagpole and a bench looking out to sea.
node("Ruin", "CSGCombiner3D", parent=LAND, position=v3(-11.8, -0.4, -9.0), rotation_degrees=v3(0, 25, 0), use_collision="true")
for i, (size, pos) in enumerate((((4.2, 2.8, 0.45), (0, 1.4, -1.9)), ((0.45, 2.1, 3.8), (-1.9, 1.05, 0.0)),
                                 ((0.45, 3.1, 2.1), (1.9, 1.55, -0.95)), ((1.3, 1.5, 0.45), (-1.35, 0.75, 1.9)),
                                 ((0.9, 0.9, 0.45), (1.6, 0.45, 1.9)))):
    node("Wall%d" % i, "CSGBox3D", parent=LAND + "/Ruin", position=v3(*pos), size=v3(*size), material=ruin_stone)
node("Window", "CSGBox3D", parent=LAND + "/Ruin", position=v3(0.4, 1.8, -1.9), operation="2", size=v3(0.8, 0.7, 0.8), material=ruin_stone)
# A lantern on the low front wall, so the ruin shows up at night from the tower.
model("Lantern", "wooden_lantern_01", LAND + "/Ruin", pos=(-1.35, 1.5, 1.9), rot=(0, 30, 0), scale=0.7)
warm_light("Light", LAND + "/Ruin", (-1.35, 1.95, 2.2), 1.2, 7.0, flicker=True)
node("Flagpole", "MeshInstance3D", parent=LAND, position=v3(-8.6, 2.5, -12.6),
     mesh=sub("CylinderMesh", material=iron, top_radius="0.04", bottom_radius="0.06", height="5.0"))
node("Flag", "MeshInstance3D", parent=LAND + "/Flagpole", position=v3(0.55, 2.05, 0),
     mesh=sub("BoxMesh", material=mat(0.75, 0.15, 0.12, rough=0.9), size=v3(1.0, 0.65, 0.02)))
node("Bench", "StaticBody3D", parent=LAND, position=v3(-15.2, 0, -4.6), rotation_degrees=v3(0, -60, 0))
node("Seat", "MeshInstance3D", parent=LAND + "/Bench", position=v3(0, 0.45, 0), mesh=sub("BoxMesh", material=planks, size=v3(1.6, 0.08, 0.45)))
for i, x in enumerate((-0.65, 0.65)):
    node("Leg%d" % i, "MeshInstance3D", parent=LAND + "/Bench", position=v3(x, 0.2, 0), mesh=sub("BoxMesh", material=dark_planks, size=v3(0.1, 0.45, 0.4)))
node("Shape", "CollisionShape3D", parent=LAND + "/Bench", position=v3(0, 0.25, 0), shape=sub("BoxShape3D", size=v3(1.6, 0.5, 0.45)))

# The knoll: an old tool shed with a woodpile.
node("Shed", "StaticBody3D", parent=LAND, position=v3(13.4, -0.2, -6.2), rotation_degrees=v3(0, 112, 0))
node("Walls", "MeshInstance3D", parent=LAND + "/Shed", position=v3(0, 1.1, 0), mesh=sub("BoxMesh", material=planks, size=v3(2.6, 2.2, 2.0)))
node("Roof", "MeshInstance3D", parent=LAND + "/Shed", position=v3(0, 2.32, 0), rotation_degrees=v3(12, 0, 0),
     mesh=sub("BoxMesh", material=roof_paint, size=v3(3.0, 0.1, 2.5)))
node("Door", "MeshInstance3D", parent=LAND + "/Shed", position=v3(0.3, 0.95, 1.01), mesh=sub("BoxMesh", material=dark_planks, size=v3(0.9, 1.8, 0.04)))
node("Shape", "CollisionShape3D", parent=LAND + "/Shed", position=v3(0, 1.1, 0), shape=sub("BoxShape3D", size=v3(2.6, 2.2, 2.0)))
log_mesh = sub("CylinderMesh", material=dark_planks, top_radius="0.13", bottom_radius="0.13", height="1.2", radial_segments="10")
for i, (x, y) in enumerate(((-0.3, 0.13), (0.0, 0.13), (0.3, 0.13), (-0.15, 0.37), (0.15, 0.37), (0.0, 0.6))):
    node("Log%d" % i, "MeshInstance3D", parent=LAND + "/Shed", position=v3(x - 1.9, y, 0.2), rotation_degrees=v3(90, 0, 0), mesh=log_mesh)
model("Barrel", "Barrel_01", LAND + "/Shed", pos=(1.7, 0, 0.9), rot=(0, 40, 0))
model("Lantern", "wooden_lantern_01", LAND + "/Shed", pos=(-1.9, 0.73, 0.25), rot=(0, -20, 0), scale=0.6)
warm_light("Light", LAND + "/Shed", (-1.9, 1.15, 0.6), 1.0, 6.0, flicker=True)

# Rocks scattered over the grass (not in the yard or on the way to the cove).
for i in range(18):
    while True:
        a = random.uniform(-math.pi, math.pi)
        r = random.uniform(10.5, shore_r(a) - 1.5)
        if abs(a) > math.radians(45) and building_distance(math.sin(a) * r, math.cos(a) * r) > 2.5:
            break
    s = random.uniform(1.2, 2.6)
    model("Stone%d" % i, "rock_07", LAND, pos=(math.sin(a) * r, -0.15, math.cos(a) * r),
          rot=(random.uniform(-10, 10), random.uniform(0, 360), random.uniform(-10, 10)), scale=s)

# An old wreck on the rocks by the west shore, from long before your time.
WRECK_ANGLE = math.radians(-95)
wreck_r = shore_r(WRECK_ANGLE) + 4.5
model("OldWreck", "dutch_ship_medium", "Decor", pos=(math.sin(WRECK_ANGLE) * wreck_r, -1.6, math.cos(WRECK_ANGLE) * wreck_r),
      rot=(8, 15, 24), scale=0.6)

# --- The tower -------------------------------------------------------------------------------------------
# A real lighthouse: a slender, tapered stone tower with thick walls on a granite base, one iron
# spiral stair around an open well, the watch room with the clockwork, and on top the lantern
# (12 iron-framed glass panes, the lens, a dome) with the gallery around it.
# These numbers must match scripts/layout.gd. Angles: 0 = the door side (+Z), 90 = +X.
TOWER_RB, TOWER_RT = 3.8, 2.9
WALL_B, WALL_T = 0.6, 0.5
GROUND_Y, WATCH_Y, TOP_Y = 2.5, 23.5, 26.5
PLINTH_R = 4.15
GLASS_R, GALLERY_R, LANTERN_TOP = 2.4, 3.8, 30.0
LAMP_Y = 28.3
LENS_R = 0.75
HELIX_FROM, HELIX_TO = 40.0, 1120.0  # Layout.STAIRS[0]: three turns from the ground floor to the watch room
COS15 = math.cos(math.radians(15))


def tower_t(y):
    return min(max((y - GROUND_Y) / (TOP_Y - GROUND_Y), 0.0), 1.0)


def tower_r(y):
    return TOWER_RB + (TOWER_RT - TOWER_RB) * tower_t(y)


def inner_r(y):
    return tower_r(y) - (WALL_B + (WALL_T - WALL_B) * tower_t(y))


def helix_y(angle):
    """Height of the spiral stair at an angle along it (degrees, more than 360 = a later turn)."""
    return GROUND_Y + (angle - HELIX_FROM) / (HELIX_TO - HELIX_FROM) * (WATCH_Y - GROUND_Y)


def polar(angle, radius, y):
    a = math.radians(angle)
    return (math.sin(a) * radius, y, math.cos(a) * radius)


_bar_meshes = {}


def bar(name, parent, p0, p1, w, h, material):
    """A straight bar (a box) from p0 to p1."""
    dx, dy, dz = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
    length = math.sqrt(dx * dx + dy * dy + dz * dz)
    key = (round(w, 3), round(h, 3), round(length, 3), material)
    if key not in _bar_meshes:
        _bar_meshes[key] = sub("BoxMesh", material=material, size=v3(w, h, length))
    yaw = math.degrees(math.atan2(dx, dz))
    pitch = -math.degrees(math.asin(max(-1.0, min(1.0, dy / length))))
    node(name, "MeshInstance3D", parent=parent, position=v3((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, (p0[2] + p1[2]) / 2),
         rotation_degrees=v3(pitch, yaw, 0), mesh=_bar_meshes[key])


def board(name, parent, pos, yaw, text, width=1.3, size=40, color=(0.95, 0.88, 0.7)):
    """A painted wooden sign board, facing along its local +Z."""
    node(name, "MeshInstance3D", parent=parent, position=v3(*pos), rotation_degrees=v3(0, yaw, 0),
         mesh=sub("BoxMesh", material=dark_planks, size=v3(width, 0.36, 0.04)))
    node("Text", "Label3D", parent=parent + "/" + name, position=v3(0, 0, 0.025), pixel_size="0.0035", shaded="true",
         font=LABEL_FONT, font_size=str(size), outline_size="0", modulate=col(*color), text='"%s"' % text)


def wall_sign(name, parent, angle, y, text, width=1.3, size=40):
    """A sign on the tower's inside wall, facing into the room."""
    board(name, parent, polar(angle, inner_r(y) - 0.03, y), angle + 180, text, width, size)


# Window glass has two faces: from outside it glows warm with the lamps inside; from inside it is
# dark night glass that only shows reflections.
window_glass_out = mat(0.75, 0.82, 0.85, 0.5, rough=0.05, metal=0.2, transparent=True, emission=(1.0, 0.72, 0.4), energy=0.35)
window_glass_in = mat(0.05, 0.07, 0.1, 0.8, rough=0.04, metal=0.6, transparent=True)
granite = pbr("monastery_stone_floor", 0.55, (0.62, 0.62, 0.64))
stone_floor = pbr("monastery_stone_floor", 0.6, (0.8, 0.78, 0.74))
whitewash = pbr("painted_plaster_wall", 0.5, (0.97, 0.96, 0.93))
lantern_iron = mat(0.06, 0.065, 0.07, rough=0.45, metal=0.7)
dome_paint = mat(0.45, 0.08, 0.07, rough=0.55, metal=0.4)
copper = mat(0.25, 0.42, 0.36, rough=0.5, metal=0.6)

node("Tower", "Node3D")
# The shell stops just under the gallery deck, so its top edge cannot flicker through the deck.
SHELL_TOP = TOP_Y - 0.05
HEIGHT = SHELL_TOP - GROUND_Y
CENTER_Y = (SHELL_TOP + GROUND_Y) / 2
in_slope = (inner_r(TOP_Y) - inner_r(GROUND_Y)) / (TOP_Y - GROUND_Y)
outer_mesh = sub("CylinderMesh", top_radius=fmt(tower_r(SHELL_TOP)), bottom_radius=fmt(TOWER_RB), height=fmt(HEIGHT), radial_segments="64", rings="1")
inner_mesh = sub("CylinderMesh", top_radius=fmt(inner_r(SHELL_TOP) + in_slope * 0.2), bottom_radius=fmt(inner_r(GROUND_Y) - in_slope * 0.2),
                 height=fmt(HEIGHT + 0.4), radial_segments="64", rings="1")
node("Shell", "CSGCombiner3D", parent="Tower", use_collision="true")
node("Outer", "CSGMesh3D", parent="Tower/Shell", position=v3(0, CENTER_Y, 0), mesh=outer_mesh, material=stripes)
# The granite base course around the foot of the tower.
node("Plinth", "CSGCylinder3D", parent="Tower/Shell", position=v3(0, GROUND_Y + 0.05, 0), radius=fmt(PLINTH_R), height="1.1",
     sides="64", material=granite)
node("PlinthCap", "CSGCylinder3D", parent="Tower/Shell", position=v3(0, GROUND_Y + 0.66, 0), radius=fmt(PLINTH_R - 0.14), height="0.12",
     sides="64", material=granite)
node("Inner", "CSGMesh3D", parent="Tower/Shell", position=v3(0, CENTER_Y, 0), operation="2", mesh=inner_mesh, material=plaster)
# The doorway: square below, round-arched on top.
DOOR_Z = tower_r(3.6) - 0.3
node("Door", "CSGBox3D", parent="Tower/Shell", position=v3(0, 3.6, DOOR_Z), operation="2", size=v3(1.2, 2.5, 2.2), material=plaster)
node("DoorArch", "CSGCylinder3D", parent="Tower/Shell", position=v3(0, 4.85, DOOR_Z), rotation_degrees=v3(90, 0, 0), operation="2",
     radius="0.6", height="2.2", sides="24", material=plaster)
# Small, deep-set windows: on the ground floor, along the stair (each about 1.5 m above the step
# below it, so the climb has a view), and in the watch room.
WINDOWS = [(180, GROUND_Y + 1.6), (300, GROUND_Y + 1.6)]
for along in (160, 280, 400, 520, 640, 760, 880):
    WINDOWS.append((along % 360, round(helix_y(along) + 1.55, 2)))
WINDOWS += [(250, WATCH_Y + 1.5), (330, WATCH_Y + 1.5), (20, WATCH_Y + 1.5)]
for i, (angle, y) in enumerate(WINDOWS):
    node("Window%d" % i, "CSGBox3D", parent="Tower/Shell", position=v3(*polar(angle, tower_r(y) - 0.3, y)),
         rotation_degrees=v3(0, angle, 0), operation="2", size=v3(0.6, 1.0, 1.6), material=plaster)
# The windows: glass with a cross bar, a stone sill and a hood over each.
node("Windows", "Node3D", parent="Tower")
pane_out = sub("QuadMesh", material=window_glass_out, size="Vector2(0.6, 1)")
pane_in = sub("QuadMesh", material=window_glass_in, size="Vector2(0.6, 1)")
sill = sub("BoxMesh", material=granite, size=v3(0.82, 0.08, 0.24))
hood = sub("BoxMesh", material=granite, size=v3(0.86, 0.1, 0.18))
muntin_v = sub("BoxMesh", material=lantern_iron, size=v3(0.04, 1.0, 0.04))
muntin_h = sub("BoxMesh", material=lantern_iron, size=v3(0.6, 0.04, 0.04))
for i, (angle, y) in enumerate(WINDOWS):
    w = "Tower/Windows/W%d" % i
    node("W%d" % i, "Node3D", parent="Tower/Windows", position=v3(*polar(angle, tower_r(y), y)), rotation_degrees=v3(0, angle, 0))
    node("Glass", "MeshInstance3D", parent=w, position=v3(0, 0, -0.3), mesh=pane_out, cast_shadow="0")
    node("GlassIn", "MeshInstance3D", parent=w, position=v3(0, 0, -0.31), rotation_degrees=v3(0, 180, 0), mesh=pane_in, cast_shadow="0")
    node("Upright", "MeshInstance3D", parent=w, position=v3(0, 0, -0.29), mesh=muntin_v)
    node("Bar", "MeshInstance3D", parent=w, position=v3(0, 0.1, -0.29), mesh=muntin_h)
    node("Sill", "MeshInstance3D", parent=w, position=v3(0, -0.54, 0.02), mesh=sill)
    node("Hood", "MeshInstance3D", parent=w, position=v3(0, 0.56, 0.0), mesh=hood)
# The entrance: pilasters, a cornice, a pediment with the year, and the double doors standing open.
node("Entrance", "Node3D", parent="Tower", position=v3(0, GROUND_Y, tower_r(3.5)))
pilaster = sub("BoxMesh", material=whitewash, size=v3(0.3, 3.2, 0.26))
for side, x in (("L", -0.82), ("R", 0.82)):
    node("Pilaster" + side, "MeshInstance3D", parent="Tower/Entrance", position=v3(x, 1.6, 0.06), mesh=pilaster)
    node("Leaf" + side, "MeshInstance3D", parent="Tower/Entrance", position=v3(x * 1.13, 1.12, 0.5), rotation_degrees=v3(0, 90, 0),
         mesh=sub("BoxMesh", material=mat(0.12, 0.22, 0.16, rough=0.7), size=v3(0.62, 2.24, 0.06)))
node("Cornice", "MeshInstance3D", parent="Tower/Entrance", position=v3(0, 3.3, 0.1), mesh=sub("BoxMesh", material=whitewash, size=v3(2.1, 0.22, 0.36)))
node("Pediment", "MeshInstance3D", parent="Tower/Entrance", position=v3(0, 3.68, 0.06),
     mesh=sub("PrismMesh", material=whitewash, size=v3(2.0, 0.55, 0.3)))
node("Year", "Label3D", parent="Tower/Entrance", position=v3(0, 3.58, 0.22), pixel_size="0.0035", shaded="true", font=LABEL_FONT,
     font_size="44", outline_size="0", modulate=col(0.35, 0.33, 0.3), text='"1871"')
node("Step", "MeshInstance3D", parent="Tower/Entrance", position=v3(0, -0.06, 0.55), mesh=sub("BoxMesh", material=granite, size=v3(1.9, 0.14, 0.7)))
# A moulded ring at the top of the tower, and stone corbels carrying the gallery.
node("TopMoulding", "MeshInstance3D", parent="Tower", position=v3(0, TOP_Y - 1.15, 0),
     mesh=sub("TorusMesh", material=whitewash, inner_radius=fmt(tower_r(TOP_Y - 1.15) - 0.12), outer_radius=fmt(tower_r(TOP_Y - 1.15) + 0.12),
              rings="64", ring_segments="8"))
# A flared stone soffit behind the corbels, so the gaps between them read as solid masonry.
node("Soffit", "MeshInstance3D", parent="Tower", position=v3(0, TOP_Y - 0.6, 0),
     mesh=sub("CylinderMesh", material=whitewash, top_radius=fmt(tower_r(TOP_Y - 0.3) + 0.45), bottom_radius=fmt(tower_r(TOP_Y - 0.9) - 0.02),
              height="0.6", radial_segments="64", rings="1", cap_top="false", cap_bottom="false"))
corbel = sub("PrismMesh", material=whitewash, left_to_right="1.0", size=v3(0.95, 0.85, 0.26))
for i in range(24):
    a = i / 24.0 * 360.0
    node("Corbel%d" % i, "MeshInstance3D", parent="Tower", position=v3(*polar(a, tower_r(TOP_Y - 0.7) - 0.05 + 0.475, TOP_Y - 0.3 - 0.425)),
         rotation_degrees=v3(0, a - 90, 180), mesh=corbel)

# Floors: stone flags on the ground floor, boards in the watch room, the iron deck of the lantern and
# the gallery on top. scripts/stairs.gd cuts the stairwells.
node("GroundFloor", "MeshInstance3D", parent="Tower", position=v3(0, GROUND_Y + 0.01, 0),
     mesh=sub("CylinderMesh", material=stone_floor, top_radius=fmt(inner_r(GROUND_Y)), bottom_radius=fmt(inner_r(GROUND_Y)),
              height="0.02", radial_segments="48"))
node("WatchFloor", "CSGCombiner3D", parent="Tower", use_collision="true")
node("Boards", "CSGCylinder3D", parent="Tower/WatchFloor", position=v3(0, WATCH_Y - 0.125, 0), radius=fmt(inner_r(WATCH_Y) + 0.1),
     height="0.25", sides="48", material=floor_wood)
node("Gallery", "CSGCombiner3D", parent="Tower", use_collision="true")
node("Deck", "CSGCylinder3D", parent="Tower/Gallery", position=v3(0, TOP_Y - 0.15, 0), radius=fmt(GALLERY_R), height="0.3", sides="64", material=grate)
# The stairs (built in code from Layout.STAIRS).
node("Stairs", "Node3D", parent="Tower", script=STAIRS_SCRIPT)

# The gallery railing: a solid iron parapet you can tumble over (careful in the wind!), stanchions and rails.
node("Railing", "CSGCombiner3D", parent="Tower", use_collision="true")
node("Band", "CSGCylinder3D", parent="Tower/Railing", position=v3(0, TOP_Y + 0.275, 0), radius=fmt(GALLERY_R), height="0.55", sides="64", material=lantern_iron)
node("Cut", "CSGCylinder3D", parent="Tower/Railing", position=v3(0, TOP_Y + 0.275, 0), operation="2", radius=fmt(GALLERY_R - 0.06), height="0.7", sides="64", material=lantern_iron)
for i, (y, thick) in enumerate(((TOP_Y + 0.8, 0.025), (TOP_Y + 1.05, 0.04))):
    node("Rail%d" % i, "MeshInstance3D", parent="Tower", position=v3(0, y, 0),
         mesh=sub("TorusMesh", material=lantern_iron, inner_radius=fmt(GALLERY_R - 0.03 - thick), outer_radius=fmt(GALLERY_R - 0.03 + thick), rings="64", ring_segments="6"))
stanchion = sub("CylinderMesh", material=lantern_iron, top_radius="0.025", bottom_radius="0.035", height="1.05")
for i in range(32):
    a = i / 32.0 * 360.0
    node("Stanchion%d" % i, "MeshInstance3D", parent="Tower", position=v3(*polar(a, GALLERY_R - 0.03, TOP_Y + 0.525)), mesh=stanchion)

# The lantern: an iron parapet, 12 glass panes with iron uprights and diagonal bars, a door out to the
# gallery (toward the cove), the cornice, the dome with its ventilator ball and the lightning rod.
# (A 12-sided CSG cylinder has a corner at angle 0; turned by 15 degrees, a flat pane faces the door side.)
node("Lantern", "CSGCombiner3D", parent="Tower", use_collision="true", rotation_degrees=v3(0, 15, 0))
node("Parapet", "CSGCylinder3D", parent="Tower/Lantern", position=v3(0, TOP_Y + 0.45, 0), radius=fmt(2.43 / COS15), height="0.9",
     sides="12", material=lantern_iron)
node("Glazing", "CSGCylinder3D", parent="Tower/Lantern", position=v3(0, (TOP_Y + 0.9 + LANTERN_TOP) / 2, 0), radius=fmt(GLASS_R / COS15),
     height=fmt(LANTERN_TOP - TOP_Y - 0.9), sides="12", material=glass)
node("Hollow", "CSGCylinder3D", parent="Tower/Lantern", position=v3(0, (TOP_Y + LANTERN_TOP) / 2, 0), operation="2", radius=fmt(2.34 / COS15),
     height=fmt(LANTERN_TOP - TOP_Y + 0.4), sides="12", material=glass)
node("Door", "CSGBox3D", parent="Tower/Lantern", position=v3(*polar(-15, GLASS_R, TOP_Y + 0.975)), rotation_degrees=v3(0, -15, 0),
     operation="2", size=v3(1.0, 1.95, 0.6), material=lantern_iron)
node("LanternFrame", "Node3D", parent="Tower")
LF = "Tower/LanternFrame"
GLASS_BOTTOM = TOP_Y + 0.9
for k in range(12):
    corner_a, corner_b = 15 + 30 * k, 45 + 30 * k
    rv = 2.43 / COS15
    bar("Upright%d" % k, LF, polar(corner_a, rv, GLASS_BOTTOM - 0.9), polar(corner_a, rv, LANTERN_TOP), 0.08, 0.08, lantern_iron)
    if k != 11:  # (not across the door)
        bar("Sill%d" % k, LF, polar(corner_a, rv, GLASS_BOTTOM), polar(corner_b, rv, GLASS_BOTTOM), 0.07, 0.07, lantern_iron)
    bar("Head%d" % k, LF, polar(corner_a, rv, LANTERN_TOP - 0.04), polar(corner_b, rv, LANTERN_TOP - 0.04), 0.07, 0.07, lantern_iron)
    if k == 11:
        continue  # the door
    # Diagonal bars crossing on every pane (the classic diamond-paned lantern).
    bar("DiagA%d" % k, LF, polar(corner_a, rv, GLASS_BOTTOM), polar(corner_b, rv, LANTERN_TOP), 0.035, 0.035, lantern_iron)
    bar("DiagB%d" % k, LF, polar(corner_b, rv, GLASS_BOTTOM), polar(corner_a, rv, LANTERN_TOP), 0.035, 0.035, lantern_iron)
# The lantern door stands open, folded back against the next pane.
node("LanternDoor", "MeshInstance3D", parent="Tower", position=v3(*polar(30, 2.5, TOP_Y + 0.975)), rotation_degrees=v3(0, 30, 0),
     mesh=sub("BoxMesh", material=lantern_iron, size=v3(0.95, 1.9, 0.05)))
node("Cornice", "MeshInstance3D", parent="Tower", position=v3(0, LANTERN_TOP + 0.1, 0), rotation_degrees=v3(0, 15, 0),
     mesh=sub("CylinderMesh", material=lantern_iron, top_radius=fmt(2.55 / COS15), bottom_radius=fmt(2.5 / COS15), height="0.2", radial_segments="12"))
node("Dome", "MeshInstance3D", parent="Tower", position=v3(0, LANTERN_TOP + 0.2, 0),
     mesh=sub("SphereMesh", material=dome_paint, radius="2.5", height="1.8", is_hemisphere="true", radial_segments="48", rings="12"))
node("DomeRail", "MeshInstance3D", parent="Tower", position=v3(0, LANTERN_TOP + 0.38, 0),
     mesh=sub("TorusMesh", material=lantern_iron, inner_radius="2.47", outer_radius="2.53", rings="48", ring_segments="6"))
node("VentNeck", "MeshInstance3D", parent="Tower", position=v3(0, LANTERN_TOP + 2.15, 0),
     mesh=sub("CylinderMesh", material=lantern_iron, top_radius="0.16", bottom_radius="0.24", height="0.4"))
node("VentBall", "MeshInstance3D", parent="Tower", position=v3(0, LANTERN_TOP + 2.65, 0),
     mesh=sub("SphereMesh", material=copper, radius="0.4", height="0.8"))
node("LightningRod", "MeshInstance3D", parent="Tower", position=v3(0, LANTERN_TOP + 3.75, 0),
     mesh=sub("CylinderMesh", material=lantern_iron, top_radius="0.012", bottom_radius="0.03", height="1.8"))
node("RodTip", "MeshInstance3D", parent="Tower", position=v3(0, LANTERN_TOP + 4.66, 0), mesh=sub("SphereMesh", material=copper, radius="0.05", height="0.1"))

# The lens on its pedestal (press E here). The pedestal and the burner stay put; the lens turns
# (see lamp.gd): a drum of glass prisms in a brass frame, with a bull's-eye panel on each side
# where the beams come out.
node("LampStand", "StaticBody3D", parent="Tower", position=v3(0, TOP_Y, 0), metadata__station='"lamp"')
node("Shape", "CollisionShape3D", parent="Tower/LampStand", position=v3(0, 1.42, 0), shape=sub("CylinderShape3D", radius="0.8", height="2.85"))
node("Pedestal", "MeshInstance3D", parent="Tower/LampStand", position=v3(0, 0.42, 0),
     mesh=sub("CylinderMesh", material=lantern_iron, top_radius="0.3", bottom_radius="0.36", height="0.84", radial_segments="16"))
node("PedestalFoot", "MeshInstance3D", parent="Tower/LampStand", position=v3(0, 0.07, 0),
     mesh=sub("CylinderMesh", material=lantern_iron, top_radius="0.42", bottom_radius="0.5", height="0.14", radial_segments="16"))
node("Table", "MeshInstance3D", parent="Tower/LampStand", position=v3(0, 0.85, 0),
     mesh=sub("CylinderMesh", material=brass, top_radius="0.82", bottom_radius="0.7", height="0.1", radial_segments="32"))
bulb_mat = mat(1.0, 0.9, 0.6, emission=(1.0, 0.75, 0.35), energy=7.0)
beam_mat = sub("ShaderMaterial", render_priority="1", shader=BEAM_SHADER, shader_parameter__intensity="0.55")
beam_mesh = sub("CylinderMesh", material=beam_mat, top_radius="0.25", bottom_radius="5.0", height="45.0",
                radial_segments="24", rings="1", cap_top="false", cap_bottom="false")
node("Lamp", "Node3D", parent="Tower", position=v3(0, LAMP_Y, 0), script=LAMP_SCRIPT)
node("Bulb", "MeshInstance3D", parent="Tower/Lamp", mesh=sub("SphereMesh", material=bulb_mat, radius="0.1", height="0.34"))
node("Burner", "MeshInstance3D", parent="Tower/Lamp", position=v3(0, -0.32, 0),
     mesh=sub("CylinderMesh", material=brass, top_radius="0.06", bottom_radius="0.09", height="0.3", radial_segments="12"))
node("Chimney", "MeshInstance3D", parent="Tower/Lamp", position=v3(0, 0.5 + (LANTERN_TOP - LAMP_Y - 0.5) / 2, 0),
     mesh=sub("CylinderMesh", material=brass, top_radius="0.05", bottom_radius="0.07", height=fmt(LANTERN_TOP - LAMP_Y - 0.5), radial_segments="10"))
node("Lens", "Node3D", parent="Tower/Lamp")
LENS = "Tower/Lamp/Lens"
lens_glass = mat(0.86, 0.95, 1.0, 0.2, rough=0.02, metal=0.3, transparent=True)
prism_glass = mat(0.9, 0.97, 1.0, 0.45, rough=0.02, metal=0.4, transparent=True, emission=(1.0, 0.85, 0.6), energy=0.25)
node("LensBody", "MeshInstance3D", parent=LENS, cast_shadow="0",
     mesh=sub("CylinderMesh", material=lens_glass, top_radius=fmt(LENS_R), bottom_radius=fmt(LENS_R), height="2.0", radial_segments="24"))
prism = sub("TorusMesh", material=prism_glass, inner_radius=fmt(LENS_R - 0.06), outer_radius=fmt(LENS_R + 0.05), rings="32", ring_segments="4")
for i, y in enumerate((-0.92, -0.78, -0.64, -0.5, 0.5, 0.64, 0.78, 0.92)):
    node("Prism%d" % i, "MeshInstance3D", parent=LENS, position=v3(0, y, 0), mesh=prism, cast_shadow="0")
frame_ring = sub("TorusMesh", material=brass, inner_radius=fmt(LENS_R - 0.03), outer_radius=fmt(LENS_R + 0.06), rings="32", ring_segments="6")
for i, y in enumerate((-1.0, -0.36, 0.36, 1.0)):
    node("Ring%d" % i, "MeshInstance3D", parent=LENS, position=v3(0, y, 0), mesh=frame_ring)
strut = sub("BoxMesh", material=brass, size=v3(0.035, 2.0, 0.035))
for i in range(8):
    node("Strut%d" % i, "MeshInstance3D", parent=LENS, position=v3(*polar(22.5 + i * 45.0, LENS_R + 0.04, 0)), mesh=strut)
node("CapTop", "MeshInstance3D", parent=LENS, position=v3(0, 1.12, 0),
     mesh=sub("CylinderMesh", material=brass, top_radius="0.25", bottom_radius=fmt(LENS_R + 0.05), height="0.24", radial_segments="24"))
node("CapBottom", "MeshInstance3D", parent=LENS, position=v3(0, -1.12, 0),
     mesh=sub("CylinderMesh", material=brass, top_radius=fmt(LENS_R + 0.05), bottom_radius="0.3", height="0.24", radial_segments="24"))
bulls_eye = sub("CylinderMesh", material=prism_glass, top_radius="0.34", bottom_radius="0.34", height="0.05", radial_segments="24")
for side, z in (("A", -1.0), ("B", 1.0)):
    node("BullsEye" + side, "MeshInstance3D", parent=LENS, position=v3(0, 0, z * (LENS_R + 0.02)), rotation_degrees=v3(90, 0, 0), mesh=bulls_eye, cast_shadow="0")
    for j, r in enumerate((0.12, 0.21, 0.3)):
        node("Ring%s%d" % (side, j), "MeshInstance3D", parent=LENS, position=v3(0, 0, z * (LENS_R + 0.045)), rotation_degrees=v3(90, 0, 0),
             mesh=sub("TorusMesh", material=brass, inner_radius=fmt(r - 0.012), outer_radius=fmt(r + 0.012), rings="24", ring_segments="4"))
node("BeamA", "MeshInstance3D", parent=LENS, position=v3(0, 0, -22.5), rotation_degrees=v3(90, 0, 0), mesh=beam_mesh, cast_shadow="0")
node("BeamB", "MeshInstance3D", parent=LENS, position=v3(0, 0, 22.5), rotation_degrees=v3(-90, 0, 0), mesh=beam_mesh, cast_shadow="0")
node("SpotA", "SpotLight3D", parent=LENS, light_color=col(1.0, 0.85, 0.55), light_energy="12.0", spot_range="70.0", spot_angle="7.0")
node("SpotB", "SpotLight3D", parent=LENS, rotation_degrees=v3(0, 180, 0), light_color=col(1.0, 0.85, 0.55),
     light_energy="12.0", spot_range="70.0", spot_angle="7.0")
node("Glow", "OmniLight3D", parent="Tower/Lamp", light_color=col(1.0, 0.8, 0.5), light_energy="2.5", omni_range="10.0")

# --- The ground floor of the tower: fire buckets, odds and ends, the bottom of the clockwork's weight ---
model("LifeRing", "lifebuoy", "Tower", pos=polar(210, inner_r(4.2) - 0.05, 4.2), rot=(0, 210 + 180, 0), scale=0.9)
for i, (angle, size, y) in enumerate(((176, (0.8, 0.6, 0.7), 0.3), (186, (0.7, 0.5, 0.6), 0.25), (180, (0.6, 0.45, 0.55), 0.825))):
    node("Box%d" % i, "StaticBody3D", parent="Tower", position=v3(*polar(angle, 2.6, GROUND_Y + y)), rotation_degrees=v3(0, angle + 7 * i, 0))
    node("Mesh", "MeshInstance3D", parent="Tower/Box%d" % i, mesh=sub("BoxMesh", material=planks, size=v3(*size)))
    node("Shape", "CollisionShape3D", parent="Tower/Box%d" % i, shape=sub("BoxShape3D", size=v3(*size)))

# --- The watch room: the clockwork that turns the lens, a telescope, a stool ---
# The clockwork (scripts/clockwork.gd turns its wheels and lowers the weight down the well).
# It jams sometimes: hold E to free it and wind it up again.
node("Clockwork", "StaticBody3D", parent="Tower", position=v3(0, WATCH_Y, 0), metadata__station='"clockwork"', script=CLOCKWORK_SCRIPT)
CW = "Tower/Clockwork"
node("Shape", "CollisionShape3D", parent=CW, position=v3(0, 0.6, 0), shape=sub("BoxShape3D", size=v3(0.9, 1.2, 0.9)))
node("Base", "MeshInstance3D", parent=CW, position=v3(0, 0.05, 0), mesh=sub("BoxMesh", material=lantern_iron, size=v3(0.9, 0.1, 0.9)))
node("Top", "MeshInstance3D", parent=CW, position=v3(0, 1.12, 0), mesh=sub("BoxMesh", material=lantern_iron, size=v3(0.9, 0.06, 0.9)))
post = sub("BoxMesh", material=lantern_iron, size=v3(0.07, 1.04, 0.07))
for i, (x, z) in enumerate(((-0.4, -0.4), (0.4, -0.4), (-0.4, 0.4), (0.4, 0.4))):
    node("Post%d" % i, "MeshInstance3D", parent=CW, position=v3(x, 0.6, z), mesh=post)
gear_big = sub("CylinderMesh", material=brass, top_radius="0.3", bottom_radius="0.3", height="0.035", radial_segments="28")
gear_small = sub("CylinderMesh", material=brass, top_radius="0.15", bottom_radius="0.15", height="0.035", radial_segments="16")
spoke = sub("BoxMesh", material=lantern_iron, size=v3(0.04, 0.05, 0.5))
# Wheels: [name, position, size, speed]. They turn around the X axis.
for name, pos, mesh, speed in (("WheelA", (-0.18, 0.62, 0.0), gear_big, 0.6), ("WheelB", (0.16, 0.78, 0.0), gear_small, -1.2),
                               ("WheelC", (0.05, 0.48, -0.18), gear_small, 1.8)):
    node(name, "Node3D", parent=CW, position=v3(*pos), metadata__spin=fmt(speed))
    node("Disc", "MeshInstance3D", parent=CW + "/" + name, rotation_degrees=v3(0, 0, 90), mesh=mesh)
    node("Spoke", "MeshInstance3D", parent=CW + "/" + name, mesh=spoke, scale=v3(1, 1, 0.55 if mesh == gear_small else 1.0))
    node("Spoke2", "MeshInstance3D", parent=CW + "/" + name, rotation_degrees=v3(90, 0, 0), mesh=spoke,
         scale=v3(1, 1, 0.55 if mesh == gear_small else 1.0))
node("Drum", "Node3D", parent=CW, position=v3(0.0, 0.3, 0.2), metadata__spin="0.4")
node("Barrel", "MeshInstance3D", parent=CW + "/Drum", rotation_degrees=v3(0, 0, 90),
     mesh=sub("CylinderMesh", material=dark_planks, top_radius="0.12", bottom_radius="0.12", height="0.6", radial_segments="14"))
# The governor (the spinning balls on top keep the speed steady) and the shaft up to the lens.
node("Governor", "Node3D", parent=CW, position=v3(0, 1.15, 0))
node("Spindle", "MeshInstance3D", parent=CW + "/Governor", position=v3(0, 0.2, 0),
     mesh=sub("CylinderMesh", material=lantern_iron, top_radius="0.025", bottom_radius="0.025", height="0.4"))
for side, x in (("L", -0.16), ("R", 0.16)):
    node("Ball" + side, "MeshInstance3D", parent=CW + "/Governor", position=v3(x, 0.28, 0), mesh=sub("SphereMesh", material=brass, radius="0.06", height="0.12"))
    bar("Arm" + side, CW + "/Governor", (0, 0.38, 0), (x, 0.28, 0), 0.02, 0.02, lantern_iron)
node("Shaft", "MeshInstance3D", parent=CW, position=v3(0.25, 1.15 + (TOP_Y - WATCH_Y - 1.15) / 2, 0.25),
     mesh=sub("CylinderMesh", material=lantern_iron, top_radius="0.03", bottom_radius="0.03", height=fmt(TOP_Y - WATCH_Y - 1.15)))
node("Crank", "Node3D", parent=CW, position=v3(0.47, 0.3, 0.2), metadata__spin="0.0")
bar("Arm", CW + "/Crank", (0, 0, 0), (0, 0.22, 0), 0.04, 0.04, lantern_iron)
node("Handle", "MeshInstance3D", parent=CW + "/Crank", position=v3(0.07, 0.22, 0), rotation_degrees=v3(0, 0, 90),
     mesh=sub("CylinderMesh", material=dark_planks, top_radius="0.025", bottom_radius="0.025", height="0.14"))
node("Plate", "Label3D", parent=CW, position=v3(0, 0.95, 0.455), pixel_size="0.0025", shaded="true", font=LABEL_FONT, font_size="36",
     outline_size="0", modulate=col(0.85, 0.65, 0.25), text='"CLOCKWORK"')
# The weight hangs down the open well on its cable (clockwork.gd moves it).
node("Weight", "Node3D", parent=CW, position=v3(0, -1.5, 0.2))
node("Block", "MeshInstance3D", parent=CW + "/Weight", position=v3(0, -0.45, 0),
     mesh=sub("CylinderMesh", material=lantern_iron, top_radius="0.16", bottom_radius="0.16", height="0.9", radial_segments="12"))
node("Cable", "MeshInstance3D", parent=CW + "/Weight", position=v3(0, 0.5, 0),
     mesh=sub("CylinderMesh", material=mat(0.5, 0.45, 0.35, rough=0.9), top_radius="0.012", bottom_radius="0.012", height="1.0", radial_segments="6"))
# A telescope by the west window, a stool and a logbook shelf.
node("Telescope", "Node3D", parent="Tower", position=v3(*polar(250, 1.95, WATCH_Y)), rotation_degrees=v3(0, 250 + 180, 0))
for i in range(3):
    leg_a = i / 3.0 * 360.0
    node("Leg%d" % i, "MeshInstance3D", parent="Tower/Telescope", position=v3(*polar(leg_a, 0.18, 0.62)),
         rotation_degrees=v3(-14 * math.cos(math.radians(leg_a)), 0, 14 * math.sin(math.radians(leg_a))),
         mesh=sub("CylinderMesh", material=dark_planks, top_radius="0.025", bottom_radius="0.03", height="1.3"))
node("Tube", "MeshInstance3D", parent="Tower/Telescope", position=v3(0, 1.35, -0.2), rotation_degrees=v3(80, 0, 0),
     mesh=sub("CylinderMesh", material=brass, top_radius="0.06", bottom_radius="0.09", height="1.1", radial_segments="12"))
node("WatchStool", "StaticBody3D", parent="Tower", position=v3(*polar(228, 1.75, WATCH_Y)))
model("Model", "painted_wooden_stool", "Tower/WatchStool", rot=(0, 70, 0))
node("Shape", "CollisionShape3D", parent="Tower/WatchStool", position=v3(0, 0.29, 0), shape=sub("CylinderShape3D", radius="0.2", height="0.58"))
node("LogShelf", "MeshInstance3D", parent="Tower", position=v3(*polar(232, inner_r(WATCH_Y + 1.4) - 0.15, WATCH_Y + 1.4)),
     rotation_degrees=v3(0, 232 + 180, 0), mesh=sub("BoxMesh", material=dark_planks, size=v3(0.7, 0.05, 0.28)))
node("Logbook", "MeshInstance3D", parent="Tower/LogShelf", position=v3(-0.1, 0.06, 0.02), rotation_degrees=v3(0, 12, 0),
     mesh=sub("BoxMesh", material=mat(0.35, 0.12, 0.08, rough=0.8), size=v3(0.24, 0.06, 0.18)))

# --- Lights in the tower ---
# Oil lanterns on little wall shelves along the stair, about 2 m above the steps, between the windows.
SCONCES = [(along % 360, round(helix_y(along) + 2.1, 2)) for along in (100, 220, 340, 460, 580, 700, 820, 940, 1060)]
SCONCES += [(330, GROUND_Y + 2.0), (290, WATCH_Y + 1.7)]
for i, (angle, y) in enumerate(SCONCES):
    shelf = "Tower/Sconce%d" % i
    node("Sconce%d" % i, "Node3D", parent="Tower", position=v3(*polar(angle, inner_r(y) - 0.2, y)), rotation_degrees=v3(0, angle + 180, 0))
    node("Shelf", "MeshInstance3D", parent=shelf, position=v3(0, -0.03, 0.04), mesh=sub("BoxMesh", material=dark_planks, size=v3(0.42, 0.06, 0.36)))
    model("Lantern", "wooden_lantern_01", shelf, scale=0.55)
    warm_light("Light", shelf, (0, 0.35, 0.25), 0.8, 5.0, flicker=True)
warm_light("GroundLight", "Tower", (0, GROUND_Y + 3.2, 0), 1.0, 7.0, shadow=True)
warm_light("WatchLight", "Tower", (0, WATCH_Y + 2.3, 0), 0.8, 5.5)


# --- The keeper's cottage -----------------------------------------------------------------------------------
# Next to the tower, like on real light stations: the keepers live here, and here are the oil store
# and the salvage corner. Whitewashed walls, a tiled roof, a stove and a chimney.
# Must match Layout.COTTAGE_CENTER / COTTAGE_HALF. Local coordinates: the door is in the +X wall (facing the tower).
COTTAGE = (-9.0, 3.0)
CH = (3.0, 4.5)
BW = 0.3  # Layout.BUILDING_WALL
roof_tiles = pbr("clay_roof_tiles_02", 0.7, (0.8, 0.62, 0.55), world=False)
wall_paint = pbr("painted_plaster_wall", 0.5, (0.96, 0.95, 0.91))


def lit_window(parent, name, pos, yaw, width=0.9, height=1.0):
    """Glass (glowing warm from outside, dark from inside), a cross bar, a sill."""
    node(name, "Node3D", parent=parent, position=v3(*pos), rotation_degrees=v3(0, yaw, 0))
    size = "Vector2(%s, %s)" % (fmt(width), fmt(height))
    node("Glass", "MeshInstance3D", parent=parent + "/" + name, position=v3(0, 0, 0.005), mesh=sub("QuadMesh", material=window_glass_out, size=size),
         cast_shadow="0")
    node("GlassIn", "MeshInstance3D", parent=parent + "/" + name, position=v3(0, 0, -0.005), rotation_degrees=v3(0, 180, 0),
         mesh=sub("QuadMesh", material=window_glass_in, size=size), cast_shadow="0")
    node("Upright", "MeshInstance3D", parent=parent + "/" + name, position=v3(0, 0, 0.02),
         mesh=sub("BoxMesh", material=dark_planks, size=v3(0.05, height, 0.04)))
    node("Bar", "MeshInstance3D", parent=parent + "/" + name, position=v3(0, 0, 0.02), mesh=sub("BoxMesh", material=dark_planks, size=v3(width, 0.05, 0.04)))
    node("Sill", "MeshInstance3D", parent=parent + "/" + name, position=v3(0, -height / 2 - 0.04, 0.12),
         mesh=sub("BoxMesh", material=dark_planks, size=v3(width + 0.2, 0.06, 0.2)))


def gable_roof(parent, half_x, half_z, wall_h, rise, overhang, material):
    """A pitched roof, ridge along Z, and the triangular gable walls under it."""
    run = half_x + overhang
    slope = math.atan2(rise, half_x)
    eave_y = wall_h - overhang * math.tan(slope)
    length = math.hypot(run, wall_h + rise - eave_y)
    for side, sx in (("L", -1), ("R", 1)):
        node("Roof" + side, "MeshInstance3D", parent=parent, position=v3(sx * run / 2, (eave_y + wall_h + rise) / 2 + 0.06, 0),
             rotation_degrees=v3(0, 0, -sx * math.degrees(slope)), mesh=sub("BoxMesh", material=material, size=v3(length, 0.12, half_z * 2 + overhang * 2)))
    node("Ridge", "MeshInstance3D", parent=parent, position=v3(0, wall_h + rise + 0.12, 0),
         mesh=sub("BoxMesh", material=dark_planks, size=v3(0.28, 0.14, half_z * 2 + overhang * 2 + 0.05)))
    for side, sz in (("N", -1), ("S", 1)):
        node("Gable" + side, "MeshInstance3D", parent=parent, position=v3(0, wall_h + rise / 2, sz * (half_z - BW / 2)),
             mesh=sub("PrismMesh", material=wall_paint, size=v3(half_x * 2, rise, BW)))


node("Cottage", "Node3D", position=v3(COTTAGE[0], GROUND_Y, COTTAGE[1]))
CT = "Cottage"
node("Walls", "CSGCombiner3D", parent=CT, use_collision="true")
node("Outer", "CSGBox3D", parent=CT + "/Walls", position=v3(0, 1.5, 0), size=v3(CH[0] * 2, 3.0, CH[1] * 2), material=wall_paint)
node("Inner", "CSGBox3D", parent=CT + "/Walls", position=v3(0, 1.5, 0), operation="2", size=v3(CH[0] * 2 - BW * 2, 3.4, CH[1] * 2 - BW * 2), material=plaster)
# A wide double door: the oil store and the salvage corner are in here, so things get carried in and out.
node("Door", "CSGBox3D", parent=CT + "/Walls", position=v3(CH[0], 1.1, 0), operation="2", size=v3(0.8, 2.2, 1.6), material=plaster)
COTTAGE_WINDOWS = [((CH[0], 1.65, -2.6), 90), ((CH[0], 1.65, 2.6), 90), ((-CH[0], 1.65, -2.0), -90), ((-CH[0], 1.65, 2.0), -90),
                   ((0.4, 1.65, -CH[1]), 180), ((-1.0, 1.65, CH[1]), 0)]
for i, (pos, yaw) in enumerate(COTTAGE_WINDOWS):
    node("Window%d" % i, "CSGBox3D", parent=CT + "/Walls", position=v3(*pos), rotation_degrees=v3(0, yaw, 0), operation="2",
         size=v3(0.9, 1.0, 0.8), material=plaster)
    lit_window(CT, "Glass%d" % i, pos, yaw)
quoin = sub("BoxMesh", material=granite, size=v3(0.34, 3.02, 0.34))
for i, (x, z) in enumerate(((-1, -1), (1, -1), (-1, 1), (1, 1))):
    node("Quoin%d" % i, "MeshInstance3D", parent=CT, position=v3(x * (CH[0] - 0.08), 1.5, z * (CH[1] - 0.08)), mesh=quoin)
node("Floor", "MeshInstance3D", parent=CT, position=v3(0, 0.02, 0), mesh=sub("BoxMesh", material=floor_wood, size=v3(CH[0] * 2 - BW * 2, 0.04, CH[1] * 2 - BW * 2)))
node("Ceiling", "MeshInstance3D", parent=CT, position=v3(0, 2.98, 0), mesh=sub("BoxMesh", material=planks, size=v3(CH[0] * 2 - BW * 2, 0.05, CH[1] * 2 - BW * 2)))
for i in range(5):
    node("Beam%d" % i, "MeshInstance3D", parent=CT, position=v3(0, 2.86, -3.4 + i * 1.7),
         mesh=sub("BoxMesh", material=dark_planks, size=v3(CH[0] * 2 - BW * 2, 0.18, 0.16)))
gable_roof(CT, CH[0], CH[1], 3.0, 2.0, 0.4, roof_tiles)
# The door stands open against the inside wall; a sign outside says what is in here.
door_leaf = sub("BoxMesh", material=mat(0.12, 0.22, 0.16, rough=0.7), size=v3(0.05, 2.15, 0.78))
for side, sz in (("L", -1), ("R", 1)):
    node("DoorLeaf" + side, "MeshInstance3D", parent=CT, position=v3(CH[0] - BW - 0.05, 1.1, sz * 1.22), mesh=door_leaf)
node("DoorFrame", "MeshInstance3D", parent=CT, position=v3(CH[0] + 0.03, 2.28, 0), mesh=sub("BoxMesh", material=dark_planks, size=v3(0.08, 0.16, 1.85)))
board("Sign", CT, (CH[0] + 0.03, 2.62, 0), 90, "KEEPER'S COTTAGE\\nOIL STORE  -  SALVAGE", width=1.5, size=26)
node("Step", "MeshInstance3D", parent=CT, position=v3(CH[0] + 0.35, 0.05, 0), mesh=sub("BoxMesh", material=granite, size=v3(0.7, 0.12, 2.0)))
# The chimney (over the stove in the south-east corner), smoking.
node("Chimney", "MeshInstance3D", parent=CT, position=v3(1.9, 4.6, 3.7), mesh=sub("BoxMesh", material=granite, size=v3(0.6, 3.2, 0.6)))
node("ChimneyCap", "MeshInstance3D", parent=CT, position=v3(1.9, 6.25, 3.7), mesh=sub("BoxMesh", material=granite, size=v3(0.72, 0.12, 0.72)))
soft_dot = sub("GradientTexture2D", gradient=sub("Gradient", colors="PackedColorArray(1, 1, 1, 1, 1, 1, 1, 0)"), fill="1",
               fill_from="Vector2(0.5, 0.5)", fill_to="Vector2(1, 0.5)", width="64", height="64")
smoke_mat = sub("StandardMaterial3D", transparency="1", shading_mode="0", vertex_color_use_as_albedo="true", billboard_mode="3",
                billboard_keep_scale="true", albedo_color=col(0.45, 0.45, 0.5, 0.3), albedo_texture=soft_dot)
node("Smoke", "CPUParticles3D", parent=CT, position=v3(1.9, 6.4, 3.7), amount="14", lifetime="5.0",
     mesh=sub("QuadMesh", material=smoke_mat, size="Vector2(0.9, 0.9)"), direction=v3(0, 1, 0), spread="12.0",
     gravity=v3(0.5, 0.25, 0.2), initial_velocity_min="0.5", initial_velocity_max="0.9", scale_amount_min="0.8", scale_amount_max="2.0",
     color=col(1, 1, 1, 0.5))

# Inside: the oil store along the north wall, the salvage corner by the door, the stove, bunks and a table.
# Salvage corner: drop salvage here and it turns into money.
node("Storage", "Area3D", parent=CT, position=v3(1.55, 0.8, -2.85), collision_layer="0", collision_mask="4", monitorable="false")
node("Shape", "CollisionShape3D", parent=CT + "/Storage", shape=sub("BoxShape3D", size=v3(2.2, 1.6, 2.2)))
node("FloorPaint", "MeshInstance3D", parent=CT + "/Storage", position=v3(0, -0.755, 0),
     mesh=sub("BoxMesh", material=storage_paint, size=v3(2.2, 0.02, 2.2)), cast_shadow="0")
node("Inside", "MeshInstance3D", parent=CT + "/Storage", position=v3(0, -0.75, 0),
     mesh=sub("BoxMesh", material=mat(0.25, 0.2, 0.15), size=v3(2.0, 0.02, 2.0)), cast_shadow="0")
node("Paint", "Label3D", parent=CT + "/Storage", position=v3(0, -0.735, 0.1), rotation_degrees=v3(-90, 0, 0),
     pixel_size="0.006", shaded="true", font=LABEL_FONT, font_size="64", outline_size="0",
     modulate=col(0.95, 0.75, 0.2, 0.85), text='"SALVAGE"')
# The oil store: a rack against the north wall, with a sign.
node("OilRack", "StaticBody3D", parent=CT, position=v3(-1.5, 0.04, -CH[1] + BW + 0.3))
model("Model", "worn_metal_rack", CT + "/OilRack", scale=0.8)
node("Shape", "CollisionShape3D", parent=CT + "/OilRack", position=v3(0, 0.76, 0), shape=sub("BoxShape3D", size=v3(0.74, 1.52, 0.48)))
model("Bucket", "wooden_bucket_01", CT + "/OilRack", pos=(0.15, 0.62, 0), scale=0.7)
board("OilSign", CT, (-1.5, 2.1, -CH[1] + BW + 0.03), 0, "LAMP OIL")
# The stove in the south-east corner, glowing.
node("Stove", "StaticBody3D", parent=CT, position=v3(1.9, 0.04, 3.7))
node("Body", "MeshInstance3D", parent=CT + "/Stove", position=v3(0, 0.42, 0), mesh=sub("BoxMesh", material=lantern_iron, size=v3(0.75, 0.8, 0.6)))
node("Top", "MeshInstance3D", parent=CT + "/Stove", position=v3(0, 0.84, 0), mesh=sub("BoxMesh", material=lantern_iron, size=v3(0.85, 0.05, 0.7)))
node("Fire", "MeshInstance3D", parent=CT + "/Stove", position=v3(-0.38, 0.35, 0), mesh=sub("BoxMesh", material=mat(1.0, 0.5, 0.15, emission=(1.0, 0.45, 0.12), energy=3.0), size=v3(0.02, 0.22, 0.34)))
node("Pipe", "MeshInstance3D", parent=CT + "/Stove", position=v3(0, 1.9, 0),
     mesh=sub("CylinderMesh", material=lantern_iron, top_radius="0.08", bottom_radius="0.08", height="2.1", radial_segments="10"))
node("Shape", "CollisionShape3D", parent=CT + "/Stove", position=v3(0, 0.43, 0), shape=sub("BoxShape3D", size=v3(0.85, 0.86, 0.7)))
node("StoveLight", "OmniLight3D", parent=CT + "/Stove", position=v3(-0.7, 0.45, 0), light_color=col(1.0, 0.5, 0.2), light_energy="1.2",
     omni_range="3.5", script=FLICKER_SCRIPT)
# Bunks, a table with an oil lamp, a stool and a rug.
for name, pos, yaw in (("Bunk", (-2.2, 0.04, 2.6), 90), ("Bunk2", (-0.65, 0.04, 3.78), 0)):
    node(name, "StaticBody3D", parent=CT, position=v3(*pos), rotation_degrees=v3(0, yaw, 0))
    model("Model", "vintage_day_bed", CT + "/" + name, pos=(0, 0, 0.03), scale=0.85)
    node("Shape", "CollisionShape3D", parent=CT + "/" + name, position=v3(0, 0.25, 0), shape=sub("BoxShape3D", size=v3(1.68, 0.5, 0.72)))
node("Table", "StaticBody3D", parent=CT, position=v3(-1.6, 0.04, -0.6), rotation_degrees=v3(0, 90, 0))
model("Model", "WoodenTable_01", CT + "/Table", scale=(0.6, 1.35, 1.0))
node("Shape", "CollisionShape3D", parent=CT + "/Table", position=v3(0, 0.37, 0), shape=sub("BoxShape3D", size=v3(1.05, 0.74, 0.64)))
model("OilLamp", "vintage_oil_lamp", CT + "/Table", pos=(0.25, 0.74, -0.05), scale=0.45)
warm_light("OilLampLight", CT + "/Table", (0.25, 1.0, -0.05), 0.9, 5.0)

# The lobby: the crew board on the wall above the table and the keeper's logbook on the table.
# Between nights everyone signs the logbook when they are ready; the host signs it to start the night.
# crew_board.gd writes the names onto the board and the signatures into the book.
# Must match Layout.LOGBOOK_POS.
paper = mat(0.93, 0.89, 0.78, rough=0.95)
brass = mat(0.7, 0.55, 0.25, rough=0.35, metal=0.8)
node("CrewBoard", "Node3D", parent=CT, position=v3(-CH[0] + BW + 0.01, 1.72, -0.6), rotation_degrees=v3(0, 90, 0), script=CREW_BOARD_SCRIPT)
node("Frame", "MeshInstance3D", parent=CT + "/CrewBoard", position=v3(0, 0, 0.015), mesh=sub("BoxMesh", material=dark_planks, size=v3(1.3, 1.1, 0.03)))
node("Paper", "MeshInstance3D", parent=CT + "/CrewBoard", position=v3(0, -0.02, 0.033), cast_shadow="0",
     mesh=sub("BoxMesh", material=paper, size=v3(1.18, 0.98, 0.004)))
pin = sub("SphereMesh", material=brass, radius="0.012", height="0.024", radial_segments="8", rings="4")
for i, (x, y) in enumerate(((-0.55, 0.43), (0.55, 0.43), (-0.55, -0.47), (0.55, -0.47))):
    node("Pin%d" % i, "MeshInstance3D", parent=CT + "/CrewBoard", position=v3(x, y, 0.036), mesh=pin)
# The logbook lies open towards the room (a reader looks along the book's -Z, towards the wall).
LB = CT + "/Logbook"
node("Logbook", "StaticBody3D", parent=CT, position=v3(-1.6, 0.78, -0.32), rotation_degrees=v3(0, 90, 0), metadata__station='"logbook"')
node("Shape", "CollisionShape3D", parent=LB, position=v3(0, 0.07, 0), shape=sub("BoxShape3D", size=v3(0.5, 0.16, 0.36)))
node("Cover", "MeshInstance3D", parent=LB, position=v3(0, 0.01, 0), mesh=sub("BoxMesh", material=mat(0.3, 0.08, 0.06, rough=0.7), size=v3(0.47, 0.02, 0.33)))
page = sub("BoxMesh", material=paper, size=v3(0.215, 0.022, 0.3))
for side, sx in (("L", -1), ("R", 1)):
    node("Page" + side, "MeshInstance3D", parent=LB, position=v3(sx * 0.112, 0.031, 0), rotation_degrees=v3(0, 0, sx * 3), mesh=page)
rule = sub("BoxMesh", material=mat(0.55, 0.62, 0.75, rough=0.9), size=v3(0.18, 0.001, 0.002))
for i in range(9):
    node("Rule%d" % i, "MeshInstance3D", parent=LB, position=v3(0.112, 0.0435 + 0.0, -0.105 + i * 0.026), rotation_degrees=v3(0, 0, 3), mesh=rule,
         cast_shadow="0")
# The writing sits on the pages (children of the tilted pages, so it follows their slope).
node("Heading", "Label3D", parent=LB + "/PageL", position=v3(0, 0.0115, -0.1), rotation_degrees=v3(-90, 0, 0), pixel_size="0.0011", shaded="true",
     font=LABEL_FONT, font_size="28", outline_size="0", modulate=col(0.2, 0.12, 0.08), text='"KEEPER\'S LOG"')
node("NightLine", "Label3D", parent=LB + "/PageL", position=v3(0, 0.0115, -0.045), rotation_degrees=v3(-90, 0, 0), pixel_size="0.0011", shaded="true",
     font=LABEL_FONT, font_size="24", outline_size="0", modulate=col(0.35, 0.3, 0.26), text='"Night 1"')
node("Signatures", "Node3D", parent=LB + "/PageR", position=v3(0, 0.0115, 0), rotation_degrees=v3(-90, 0, 0))
node("Pen", "MeshInstance3D", parent=LB, position=v3(0.29, 0.012, 0.03), rotation_degrees=v3(90, 35, 0),
     mesh=sub("CylinderMesh", material=mat(0.08, 0.08, 0.1, rough=0.4, metal=0.3), top_radius="0.005", bottom_radius="0.006", height="0.17", radial_segments="8"))
node("Inkwell", "MeshInstance3D", parent=LB, position=v3(0.3, 0.025, -0.13),
     mesh=sub("CylinderMesh", material=mat(0.05, 0.06, 0.1, 0.9, rough=0.1, metal=0.2), top_radius="0.022", bottom_radius="0.03", height="0.05", radial_segments="12"))
node("Stool", "StaticBody3D", parent=CT, position=v3(-2.3, 0.04, -0.85))  # between the table and the wall
model("Model", "painted_wooden_stool", CT + "/Stool", rot=(0, 20, 0))
node("Shape", "CollisionShape3D", parent=CT + "/Stool", position=v3(0, 0.29, 0), shape=sub("CylinderShape3D", radius="0.2", height="0.58"))
node("Rug", "MeshInstance3D", parent=CT, position=v3(0.2, 0.046, 1.3), cast_shadow="0",
     mesh=sub("BoxMesh", size=v3(1.8, 0.012, 2.4), material=mat(0.42, 0.13, 0.1, rough=0.95)))
model("WallClock", "wall_clock", CT, pos=(-CH[0] + BW + 0.04, 2.0, 0.6), rot=(0, 90, 0), scale=1.5)
model("CeilingLantern", "wooden_lantern_01", CT, pos=(0.3, 2.3, 0.6), scale=0.7)
node("Hook", "MeshInstance3D", parent=CT, position=v3(0.3, 2.8, 0.6),
     mesh=sub("CylinderMesh", material=lantern_iron, top_radius="0.01", bottom_radius="0.01", height="0.36", radial_segments="6"))
warm_light("Light", CT, (0.3, 2.45, 0.6), 1.2, 8.0, shadow=True, flicker=True)

# --- The fog signal house -------------------------------------------------------------------------------------
# A small house on the east side with the fog horn machine: its two brass trumpets stick out to sea.
# Must match Layout.FOG_HOUSE_CENTER / FOG_HOUSE_HALF / HORN_POS. Local coordinates: the door is in the -X wall.
FOG = (10.5, 1.5)
FH = (1.8, 2.0)
node("FogHouse", "Node3D", position=v3(FOG[0], GROUND_Y, FOG[1]))
FT = "FogHouse"
node("Walls", "CSGCombiner3D", parent=FT, use_collision="true")
node("Outer", "CSGBox3D", parent=FT + "/Walls", position=v3(0, 1.4, 0), size=v3(FH[0] * 2, 2.8, FH[1] * 2), material=wall_paint)
node("Inner", "CSGBox3D", parent=FT + "/Walls", position=v3(0, 1.4, 0), operation="2", size=v3(FH[0] * 2 - BW * 2, 3.2, FH[1] * 2 - BW * 2), material=plaster)
node("Door", "CSGBox3D", parent=FT + "/Walls", position=v3(-FH[0], 1.1, 0), operation="2", size=v3(0.8, 2.2, 1.2), material=plaster)
for i, sz in enumerate((-1, 1)):
    node("Window%d" % i, "CSGBox3D", parent=FT + "/Walls", position=v3(0, 1.65, sz * FH[1]), operation="2", size=v3(0.8, 0.8, 0.8), material=plaster)
    lit_window(FT, "Glass%d" % i, (0, 1.65, sz * FH[1]), 0 if sz > 0 else 180, 0.8, 0.8)
for i, z in enumerate((-0.45, 0.45)):
    node("TrumpetHole%d" % i, "CSGCylinder3D", parent=FT + "/Walls", position=v3(FH[0], 0.95, z), rotation_degrees=v3(0, 0, 90),
         operation="2", radius="0.2", height="0.8", sides="16", material=plaster)
node("Floor", "MeshInstance3D", parent=FT, position=v3(0, 0.02, 0), mesh=sub("BoxMesh", material=stone_floor, size=v3(FH[0] * 2 - BW * 2, 0.04, FH[1] * 2 - BW * 2)))
node("Ceiling", "MeshInstance3D", parent=FT, position=v3(0, 2.78, 0), mesh=sub("BoxMesh", material=planks, size=v3(FH[0] * 2 - BW * 2, 0.05, FH[1] * 2 - BW * 2)))
gable_roof(FT, FH[0], FH[1], 2.8, 1.3, 0.3, roof_tiles)
node("DoorLeaf", "MeshInstance3D", parent=FT, position=v3(-FH[0] + BW + 0.05, 1.1, 1.15), mesh=sub("BoxMesh", material=mat(0.12, 0.22, 0.16, rough=0.7), size=v3(0.05, 2.15, 1.1)))
board("Sign", FT, (-FH[0] - 0.03, 2.5, 0), -90, "FOG SIGNAL", width=1.2, size=34)
node("Step", "MeshInstance3D", parent=FT, position=v3(-FH[0] - 0.35, 0.05, 0), mesh=sub("BoxMesh", material=granite, size=v3(0.7, 0.12, 1.6)))
# The horn machine (press E here): an air tank on a stand, a valve wheel, the pull lever, and the
# trumpets through the east wall.
node("Horn", "StaticBody3D", parent=FT, position=v3(0.55, 0.04, 0), metadata__station='"horn"')
HN = FT + "/Horn"
node("Shape", "CollisionShape3D", parent=HN, position=v3(0.1, 0.6, 0), shape=sub("BoxShape3D", size=v3(1.1, 1.2, 1.5)))
node("Stand", "MeshInstance3D", parent=HN, position=v3(0, 0.2, 0), mesh=sub("BoxMesh", material=dark_planks, size=v3(0.9, 0.4, 1.3)))
node("Tank", "MeshInstance3D", parent=HN, position=v3(0, 0.75, 0), rotation_degrees=v3(90, 0, 0),
     mesh=sub("CylinderMesh", material=rusty, top_radius="0.34", bottom_radius="0.34", height="1.2", radial_segments="20"))
for i, z in enumerate((-0.45, 0.45)):
    node("Pipe%d" % i, "MeshInstance3D", parent=HN, position=v3(0.42, 0.92, z), rotation_degrees=v3(0, 0, 90),
         mesh=sub("CylinderMesh", material=brass, top_radius="0.06", bottom_radius="0.06", height="0.5", radial_segments="10"))
    node("Trumpet%d" % i, "MeshInstance3D", parent=HN, position=v3(1.55, 0.92, z), rotation_degrees=v3(0, 0, -90),
         mesh=sub("CylinderMesh", material=brass, top_radius="0.36", bottom_radius="0.07", height="1.6", radial_segments="20"))
node("Wheel", "MeshInstance3D", parent=HN, position=v3(-0.1, 1.2, 0.0),
     mesh=sub("TorusMesh", material=mat(0.6, 0.1, 0.08, rough=0.5, metal=0.4), inner_radius="0.13", outer_radius="0.17", rings="20", ring_segments="6"))
node("Lever", "MeshInstance3D", parent=HN, position=v3(-0.42, 0.95, 0.35), rotation_degrees=v3(0, 0, 25),
     mesh=sub("CylinderMesh", material=lantern_iron, top_radius="0.03", bottom_radius="0.03", height="0.8"))
node("Knob", "MeshInstance3D", parent=HN, position=v3(-0.59, 1.31, 0.35), mesh=sub("SphereMesh", material=dark_planks, radius="0.06", height="0.12"))
model("Lantern", "wooden_lantern_01", FT, pos=(-1.2, 0.04, -1.4), rot=(0, 30, 0), scale=0.6)
warm_light("Light", FT, (-1.1, 0.5, -1.15), 1.0, 6.0, flicker=True)
warm_light("Ceiling", FT, (0, 2.4, 0), 0.6, 5.0)

# --- Spawn points ---------------------------------------------------------------------------------------------
# Oil cans in front of the oil rack in the cottage, a barrel beside them, fire buckets in the tower.
node("OilSpawns", "Node3D")
for i, x in enumerate((-2.35, -1.85, -1.35, -0.85, -0.35)):
    node("Oil%d" % i, "Marker3D", parent="OilSpawns", position=v3(COTTAGE[0] + x, GROUND_Y + 0.04, COTTAGE[1] - 3.35))
node("BarrelSpawn", "Marker3D", position=v3(COTTAGE[0] - 2.2, GROUND_Y + 0.04, COTTAGE[1] - 2.3))
node("BucketSpawns", "Node3D")
for i, angle in enumerate([320, 338]):
    node("Bucket%d" % i, "Marker3D", parent="BucketSpawns", position=v3(*polar(angle, 2.3, GROUND_Y)))

# --- Hazards, sites out at sea, the rowboat ------------------------------------------------------------
node("Hazards", "Node3D", script=HAZARDS_SCRIPT)
node("Sites", "Node3D", script=SITES_SCRIPT)
instance("Rowboat", ROWBOAT_SCENE, position=v3(5.4, 0, 17.5), rotation_degrees=v3(0, 180, 0))

for name in ("Players", "Props", "Creatures", "Ships"):
    node(name, "Node3D")
for name in ("Player", "Prop", "Creature", "Ship"):
    node(name + "Spawner", "MultiplayerSpawner", spawn_path='NodePath("../%ss")' % name)

node("SpectatorCamera", "Camera3D", position=v3(34, 24, 42), fov="70.0", far="500.0")
instance("HUD", HUD_SCENE)

# --- Write --------------------------------------------------------------------------------------------------
out = ['[gd_scene load_steps=%d format=3]' % (len(ext) + len(subs) + 1), ""]
for kind, path, rid in ext:
    out.append('[ext_resource type="%s" path="%s" id="%s"]' % (kind, path, rid))
out.append("")
for s in subs:
    out.append(s)
    out.append("")
for n in nodes:
    out.append(n)
    out.append("")
open(OUT, "w").write("\n".join(out))
print("nodes:", len(nodes), "subs:", len(subs), "external:", len(ext))
