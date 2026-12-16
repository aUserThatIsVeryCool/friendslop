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


def pbr(texture, scale=0.5, tint=(1, 1, 1), metal=0.0):
    """A Poly Haven texture set, projected from the world so it fits any shape."""
    props = {
        "albedo_color": col(*tint),
        "albedo_texture": tex(texture, "diff"),
        "orm_texture": tex(texture, "arm"),
        "normal_enabled": "true",
        "normal_texture": tex(texture, "nor_gl"),
        "uv1_scale": v3(scale, scale, scale),
        "uv1_triplanar": "true",
        "uv1_world_triplanar": "true",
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

terrain = sub("ShaderMaterial", shader=TERRAIN_SHADER,
              shader_parameter__rock_albedo=tex("low_tide_rocks", "diff"),
              shader_parameter__rock_arm=tex("low_tide_rocks", "arm"),
              shader_parameter__grass_albedo=tex("aerial_grass_rock", "diff"),
              shader_parameter__grass_arm=tex("aerial_grass_rock", "arm"))
reef_rock = pbr("low_tide_rocks", 0.5, (0.55, 0.55, 0.6))
plaster = pbr("plastered_stone_wall", 0.45, (0.95, 0.9, 0.82))
floor_wood = pbr("old_wood_floor", 0.5)
planks = pbr("old_planks_02", 0.6, (0.85, 0.8, 0.75))
dark_planks = pbr("old_planks_02", 0.8, (0.45, 0.38, 0.32))
grate = pbr("metal_grate_rusty", 0.7, metal=0.6)
rusty = pbr("green_metal_rust", 0.6, (0.35, 0.4, 0.38), metal=0.5)
roof_paint = pbr("green_metal_rust", 0.6, (0.95, 0.25, 0.2), metal=0.3)
iron = mat(0.16, 0.17, 0.18, rough=0.5, metal=0.7)
brass = mat(0.85, 0.65, 0.25, rough=0.3, metal=0.9)
glass = mat(0.75, 0.88, 1.0, 0.12, rough=0.05, metal=0.2, transparent=True)
stripes = sub("ShaderMaterial", shader=STRIPES_SHADER,
              shader_parameter__plaster_albedo=tex("painted_plaster_wall", "diff"),
              shader_parameter__plaster_arm=tex("painted_plaster_wall", "arm"), shader_parameter__stripe_height="3.25")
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
node("Jetty", "StaticBody3D", parent="Decor", position=v3(3.4, 2.44, 16.0))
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
for i, (x, z) in enumerate(((-3.3, 9.8), (4.7, 12.0), (-6.0, 4.5))):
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
        if abs(a) > math.radians(45):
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
# These numbers must match scripts/layout.gd. Angles: 0 = the door side (+Z), 90 = +X.
TOWER_RB, TOWER_RT, WALL = 5.2, 4.2, 0.3
GROUND_Y, MID_Y, UP_Y, TOP_Y = 2.5, 9.0, 15.5, 22.0
HORN_ANGLE = 315  # Layout.HORN_POS
GLASS_R, GALLERY_R = 4.0, 5.6


def tower_r(y):
    return TOWER_RB + (TOWER_RT - TOWER_RB) * min(max((y - GROUND_Y) / (TOP_Y - GROUND_Y), 0.0), 1.0)


def inner_r(y):
    return tower_r(y) - WALL


def polar(angle, radius, y):
    a = math.radians(angle)
    return (math.sin(a) * radius, y, math.cos(a) * radius)


def wall_sign(name, parent, angle, y, text, width=1.3, size=40, color=(0.95, 0.88, 0.7)):
    """A painted wooden board on the inside wall, facing into the room."""
    node(name, "MeshInstance3D", parent=parent, position=v3(*polar(angle, inner_r(y) - 0.03, y)),
         rotation_degrees=v3(0, angle + 180, 0), mesh=sub("BoxMesh", material=dark_planks, size=v3(width, 0.36, 0.04)))
    node("Text", "Label3D", parent=parent + "/" + name, position=v3(0, 0, 0.025), pixel_size="0.0035", shaded="true",
         font=LABEL_FONT, font_size=str(size), outline_size="0", modulate=col(*color), text='"%s"' % text)


node("Tower", "Node3D")
# The shell stops just under the gallery deck, so its top edge cannot flicker through the deck.
SHELL_TOP = TOP_Y - 0.05
HEIGHT = SHELL_TOP - GROUND_Y
CENTER_Y = (SHELL_TOP + GROUND_Y) / 2
slope = (TOWER_RT - TOWER_RB) / (TOP_Y - GROUND_Y)
outer_mesh = sub("CylinderMesh", top_radius=fmt(tower_r(SHELL_TOP)), bottom_radius=fmt(TOWER_RB), height=fmt(HEIGHT), radial_segments="56", rings="1")
inner_mesh = sub("CylinderMesh", top_radius=fmt(inner_r(SHELL_TOP) + slope * 0.2), bottom_radius=fmt(inner_r(GROUND_Y) - slope * 0.2),
                 height=fmt(HEIGHT + 0.4), radial_segments="56", rings="1")
node("Shell", "CSGCombiner3D", parent="Tower", use_collision="true")
node("Outer", "CSGMesh3D", parent="Tower/Shell", position=v3(0, CENTER_Y, 0), mesh=outer_mesh, material=stripes)
node("Inner", "CSGMesh3D", parent="Tower/Shell", position=v3(0, CENTER_Y, 0), operation="2", mesh=inner_mesh, material=plaster)
node("Door", "CSGBox3D", parent="Tower/Shell", position=v3(0, 3.75, tower_r(3.75) - 0.15), operation="2", size=v3(1.6, 2.5, 2.0), material=plaster)
# The fog horn's trumpet points out of this window in the watch room.
node("HornWindow", "CSGBox3D", parent="Tower/Shell", position=v3(*polar(HORN_ANGLE, tower_r(UP_Y + 1.1) - 0.15, UP_Y + 1.1)),
     rotation_degrees=v3(0, HORN_ANGLE, 0), operation="2", size=v3(1.0, 1.0, 1.4), material=plaster)
# Windows: on each floor, and along the stairs. (Each is clear of the stairs that run past it.)
# (In the rooms at about head height, and along each stair at eye level for whoever walks up.)
WINDOWS = [(255, GROUND_Y + 1.8), (205, GROUND_Y + 1.8), (60, 5.1), (120, 7.0),  # ground floor, first stairs
           (165, MID_Y + 1.5), (100, MID_Y + 1.5), (30, MID_Y + 1.5), (300, 12.3), (350, 14.1),  # keepers' room, stairs
           (250, UP_Y + 1.5), (40, UP_Y + 1.5), (180, 19.95), (130, 18.3)]  # watch room, last stairs
for i, (angle, y) in enumerate(WINDOWS):
    node("Window%d" % i, "CSGBox3D", parent="Tower/Shell", position=v3(*polar(angle, tower_r(y) - 0.15, y)),
         rotation_degrees=v3(0, angle, 0), operation="2", size=v3(0.7, 1.0, 1.4), material=plaster)
# Door frame.
node("DoorFrame", "MeshInstance3D", parent="Tower", position=v3(0, 5.05, tower_r(5.05)),
     mesh=sub("BoxMesh", material=dark_planks, size=v3(1.9, 0.18, 0.4)))
# Wooden floor on the ground level (the island rock is underneath).
node("GroundFloor", "MeshInstance3D", parent="Tower", position=v3(0, 2.51, 0),
     mesh=sub("CylinderMesh", material=floor_wood, top_radius=fmt(inner_r(GROUND_Y)), bottom_radius=fmt(inner_r(GROUND_Y)),
              height="0.02", radial_segments="48"))

# The keepers' room floor, the watch room floor and the gallery deck. scripts/stairs.gd cuts the stairwells.
node("Floor2", "CSGCombiner3D", parent="Tower", use_collision="true")
node("Boards", "CSGCylinder3D", parent="Tower/Floor2", position=v3(0, MID_Y - 0.125, 0), radius=fmt(inner_r(MID_Y) + 0.1),
     height="0.25", sides="48", material=floor_wood)
node("Floor3", "CSGCombiner3D", parent="Tower", use_collision="true")
node("Boards", "CSGCylinder3D", parent="Tower/Floor3", position=v3(0, UP_Y - 0.125, 0), radius=fmt(inner_r(UP_Y) + 0.1),
     height="0.25", sides="48", material=floor_wood)
node("Gallery", "CSGCombiner3D", parent="Tower", use_collision="true")
node("Deck", "CSGCylinder3D", parent="Tower/Gallery", position=v3(0, TOP_Y - 0.15, 0), radius=fmt(GALLERY_R), height="0.3", sides="56", material=grate)
# The spiral stairs along the inside wall (built in code from Layout.STAIRS).
node("Stairs", "Node3D", parent="Tower", script=STAIRS_SCRIPT)
# Railing: a low wall you can jump over (careful in the wind!) plus posts and a top rail.
node("Railing", "CSGCombiner3D", parent="Tower", use_collision="true")
node("Band", "CSGCylinder3D", parent="Tower/Railing", position=v3(0, TOP_Y + 0.275, 0), radius=fmt(GALLERY_R), height="0.55", sides="56", material=rusty)
node("Cut", "CSGCylinder3D", parent="Tower/Railing", position=v3(0, TOP_Y + 0.275, 0), operation="2", radius=fmt(GALLERY_R - 0.08), height="0.7", sides="56", material=rusty)
node("TopRail", "MeshInstance3D", parent="Tower", position=v3(0, TOP_Y + 0.95, 0),
     mesh=sub("TorusMesh", material=iron, inner_radius=fmt(GALLERY_R - 0.08), outer_radius=fmt(GALLERY_R + 0.02), rings="64", ring_segments="6"))
rail_post = sub("CylinderMesh", material=iron, top_radius="0.035", bottom_radius="0.035", height="0.95")
for i in range(24):
    a = i / 24.0 * math.tau
    node("RailPost%d" % i, "MeshInstance3D", parent="Tower", position=v3(math.sin(a) * (GALLERY_R - 0.03), TOP_Y + 0.47, math.cos(a) * (GALLERY_R - 0.03)), mesh=rail_post)
# A ring of corbels under the gallery, like on a real lighthouse.
corbel = sub("BoxMesh", material=plaster, size=v3(0.35, 0.6, 0.9))
for i in range(28):
    a = i / 28.0 * 360.0
    node("Corbel%d" % i, "MeshInstance3D", parent="Tower", position=v3(*polar(a, TOWER_RT + 0.3, TOP_Y - 0.6)),
         rotation_degrees=v3(0, a, 0), mesh=corbel)

# Lamp room: glass walls with a door out to the gallery (toward the cove), and a red roof.
node("LampRoom", "CSGCombiner3D", parent="Tower", use_collision="true")
node("Glass", "CSGCylinder3D", parent="Tower/LampRoom", position=v3(0, TOP_Y + 1.2, 0), radius=fmt(GLASS_R), height="2.4", sides="32", material=glass)
node("Hollow", "CSGCylinder3D", parent="Tower/LampRoom", position=v3(0, TOP_Y + 1.2, 0), operation="2", radius=fmt(GLASS_R - 0.1), height="2.6", sides="32", material=glass)
node("GlassDoor", "CSGBox3D", parent="Tower/LampRoom", position=v3(0, TOP_Y + 1.05, GLASS_R - 0.05), operation="2", size=v3(1.2, 2.1, 1.0), material=glass)
frame = sub("BoxMesh", material=iron, size=v3(0.08, 2.4, 0.08))
for i in range(16):
    a = (i + 0.5) / 16.0 * math.tau
    if abs(math.atan2(math.sin(a), math.cos(a))) < 0.2:
        continue  # the door
    node("Frame%d" % i, "MeshInstance3D", parent="Tower", position=v3(math.sin(a) * (GLASS_R - 0.02), TOP_Y + 1.2, math.cos(a) * (GLASS_R - 0.02)), mesh=frame)
node("Roof", "MeshInstance3D", parent="Tower", position=v3(0, TOP_Y + 3.4, 0),
     mesh=sub("CylinderMesh", material=roof_paint, top_radius="0.15", bottom_radius=fmt(GLASS_R + 0.35), height="2.0", radial_segments="32"))
node("RoofBall", "MeshInstance3D", parent="Tower", position=v3(0, TOP_Y + 4.55, 0),
     mesh=sub("SphereMesh", material=iron, radius="0.25", height="0.5"))
node("RoofRim", "MeshInstance3D", parent="Tower", position=v3(0, TOP_Y + 2.42, 0),
     mesh=sub("CylinderMesh", material=iron, top_radius=fmt(GLASS_R + 0.2), bottom_radius=fmt(GLASS_R + 0.2), height="0.08", radial_segments="32"))

# The lamp: a brass stand (press E here) and the light itself.
node("LampStand", "StaticBody3D", parent="Tower", position=v3(0, TOP_Y + 0.5, 0), metadata__station='"lamp"')
node("Shape", "CollisionShape3D", parent="Tower/LampStand", shape=sub("CylinderShape3D", radius="0.55", height="1.0"))
node("Mesh", "MeshInstance3D", parent="Tower/LampStand",
     mesh=sub("CylinderMesh", material=brass, top_radius="0.35", bottom_radius="0.55", height="1.0", radial_segments="16"))
bulb_mat = mat(1.0, 0.9, 0.6, emission=(1.0, 0.75, 0.35), energy=7.0)
beam_mat = sub("ShaderMaterial", render_priority="1", shader=BEAM_SHADER, shader_parameter__intensity="0.55")
beam_mesh = sub("CylinderMesh", material=beam_mat, top_radius="0.25", bottom_radius="5.0", height="45.0",
                radial_segments="24", rings="1", cap_top="false", cap_bottom="false")
node("Lamp", "Node3D", parent="Tower", position=v3(0, TOP_Y + 1.1, 0), script=LAMP_SCRIPT)
node("Bulb", "MeshInstance3D", parent="Tower/Lamp", mesh=sub("SphereMesh", material=bulb_mat, radius="0.28", height="0.56"))
node("Lens", "Node3D", parent="Tower/Lamp")
node("LensBody", "MeshInstance3D", parent="Tower/Lamp/Lens",
     mesh=sub("CylinderMesh", material=mat(1.0, 0.85, 0.5, 0.35, rough=0.05, transparent=True),
              top_radius="0.45", bottom_radius="0.45", height="0.9", radial_segments="12"))
node("BeamA", "MeshInstance3D", parent="Tower/Lamp/Lens", position=v3(0, 0, -22.5), rotation_degrees=v3(90, 0, 0),
     mesh=beam_mesh, cast_shadow="0")
node("BeamB", "MeshInstance3D", parent="Tower/Lamp/Lens", position=v3(0, 0, 22.5), rotation_degrees=v3(-90, 0, 0),
     mesh=beam_mesh, cast_shadow="0")
node("SpotA", "SpotLight3D", parent="Tower/Lamp/Lens", light_color=col(1.0, 0.85, 0.55), light_energy="12.0",
     spot_range="70.0", spot_angle="7.0")
node("SpotB", "SpotLight3D", parent="Tower/Lamp/Lens", rotation_degrees=v3(0, 180, 0), light_color=col(1.0, 0.85, 0.55),
     light_energy="12.0", spot_range="70.0", spot_angle="7.0")
node("Glow", "OmniLight3D", parent="Tower/Lamp", light_color=col(1.0, 0.8, 0.5), light_energy="2.5", omni_range="10.0")

# --- Ground floor ---
# Storage corner by the door: drop salvage here and it turns into money.
STORAGE_ANGLE = 330
node("Storage", "Area3D", parent="Tower", position=v3(*polar(STORAGE_ANGLE, 3.35, 3.3)), rotation_degrees=v3(0, STORAGE_ANGLE, 0),
     collision_layer="0", collision_mask="4", monitorable="false")
node("Shape", "CollisionShape3D", parent="Tower/Storage", shape=sub("BoxShape3D", size=v3(2.2, 1.6, 2.2)))
node("FloorPaint", "MeshInstance3D", parent="Tower/Storage", position=v3(0, -0.775, 0),
     mesh=sub("BoxMesh", material=storage_paint, size=v3(2.2, 0.02, 2.2)), cast_shadow="0")
node("Inside", "MeshInstance3D", parent="Tower/Storage", position=v3(0, -0.77, 0),
     mesh=sub("BoxMesh", material=mat(0.25, 0.2, 0.15), size=v3(2.0, 0.02, 2.0)), cast_shadow="0")
node("Paint", "Label3D", parent="Tower/Storage", position=v3(0, -0.755, 0.1), rotation_degrees=v3(-90, 0, 0),
     pixel_size="0.006", shaded="true", font=LABEL_FONT, font_size="64", outline_size="0",
     modulate=col(0.95, 0.75, 0.2, 0.85), text='"SALVAGE"')
# Oil corner: a metal rack by the west wall, with a sign.
node("OilRack", "StaticBody3D", parent="Tower", position=v3(*polar(285, 4.45, 2.5)), rotation_degrees=v3(0, 285 + 180, 0))
model("Model", "worn_metal_rack", "Tower/OilRack", scale=0.8)
node("Shape", "CollisionShape3D", parent="Tower/OilRack", position=v3(0, 0.76, 0), shape=sub("BoxShape3D", size=v3(0.74, 1.52, 0.48)))
model("Bucket", "wooden_bucket_01", "Tower/OilRack", pos=(0.15, 0.62, 0), scale=0.7)
wall_sign("OilSign", "Tower", 285, 4.6, "LAMP OIL")
# The generator turns the lamp's lens. It lives under the stairs (it breaks down sometimes: hold E to fix it).
GEN_ANGLE = 200
node("Generator", "StaticBody3D", parent="Tower", position=v3(*polar(GEN_ANGLE, 4.0, 2.5)), rotation_degrees=v3(0, GEN_ANGLE, 0),
     metadata__station='"generator"')
model("Model", "portable_generator", "Tower/Generator", rot=(0, 180, 0), scale=1.15)
node("Shape", "CollisionShape3D", parent="Tower/Generator", position=v3(0, 0.34, 0),
     shape=sub("BoxShape3D", size=v3(0.95, 0.68, 0.66)))
model("LifeRing", "lifebuoy", "Tower", pos=polar(345, inner_r(5.0) - 0.05, 5.0), rot=(0, 345 + 180, 0), scale=0.9)
# Odds and ends stored in the open space under the first stairs.
for i, (angle, size, y) in enumerate(((176, (0.8, 0.6, 0.7), 0.3), (184, (0.7, 0.5, 0.6), 0.25),
                                      (178, (0.6, 0.45, 0.55), 0.825))):
    node("Box%d" % i, "StaticBody3D", parent="Tower", position=v3(*polar(angle, 4.25, GROUND_Y + y)),
         rotation_degrees=v3(0, angle + 7 * i, 0))
    node("Mesh", "MeshInstance3D", parent="Tower/Box%d" % i, mesh=sub("BoxMesh", material=planks, size=v3(*size)))
    node("Shape", "CollisionShape3D", parent="Tower/Box%d" % i, shape=sub("BoxShape3D", size=v3(*size)))

# --- The keepers' room (middle floor): bunks, a table, a rug ---
node("Table", "StaticBody3D", parent="Tower", position=v3(*polar(40, 1.9, MID_Y)), rotation_degrees=v3(0, 40, 0))
model("Model", "WoodenTable_01", "Tower/Table", scale=(0.6, 1.35, 1.0))
node("Shape", "CollisionShape3D", parent="Tower/Table", position=v3(0, 0.37, 0), shape=sub("BoxShape3D", size=v3(1.05, 0.74, 0.64)))
model("OilLamp", "vintage_oil_lamp", "Tower/Table", pos=(0.25, 0.74, -0.05), scale=0.45)
warm_light("OilLampLight", "Tower/Table", (0.25, 1.0, -0.05), 0.8, 4.5)
node("Stool", "StaticBody3D", parent="Tower", position=v3(*polar(68, 1.5, MID_Y)))
model("Model", "painted_wooden_stool", "Tower/Stool", rot=(0, 20, 0))
node("Shape", "CollisionShape3D", parent="Tower/Stool", position=v3(0, 0.29, 0), shape=sub("CylinderShape3D", radius="0.2", height="0.58"))
for i, angle in enumerate((132, 95)):
    bunk = "Bunk" if i == 0 else "Bunk%d" % (i + 1)
    node(bunk, "StaticBody3D", parent="Tower", position=v3(*polar(angle, 3.75, MID_Y)), rotation_degrees=v3(0, angle - 180, 0))
    model("Model", "vintage_day_bed", "Tower/" + bunk, pos=(0, 0, 0.03), scale=0.85)
    node("Shape", "CollisionShape3D", parent="Tower/" + bunk, position=v3(0, 0.25, 0), shape=sub("BoxShape3D", size=v3(1.68, 0.5, 0.72)))
node("Rug", "MeshInstance3D", parent="Tower", position=v3(*polar(40, 1.6, MID_Y + 0.006)), cast_shadow="0",
     mesh=sub("CylinderMesh", top_radius="1.35", bottom_radius="1.35", height="0.012", radial_segments="40",
              material=mat(0.42, 0.13, 0.1, rough=0.95)))
node("RugBorder", "MeshInstance3D", parent="Tower", position=v3(*polar(40, 1.6, MID_Y + 0.004)), cast_shadow="0",
     mesh=sub("CylinderMesh", top_radius="1.5", bottom_radius="1.5", height="0.008", radial_segments="40",
              material=mat(0.75, 0.55, 0.25, rough=0.95)))

# --- The watch room (upper floor): the fog horn, a telescope, the clock ---
# Fog horn by the north-west window (its trumpet points out of the window).
node("Horn", "StaticBody3D", parent="Tower", position=v3(*polar(HORN_ANGLE, 3.45, UP_Y + 0.7)), rotation_degrees=v3(0, HORN_ANGLE + 180, 0),
     metadata__station='"horn"')
node("Shape", "CollisionShape3D", parent="Tower/Horn", position=v3(0, 0.2, -0.2), shape=sub("BoxShape3D", size=v3(0.9, 1.0, 0.9)))
node("Box", "MeshInstance3D", parent="Tower/Horn", position=v3(0, 0, 0), mesh=sub("BoxMesh", material=rusty, size=v3(0.7, 0.5, 0.5)))
node("Trumpet", "MeshInstance3D", parent="Tower/Horn", position=v3(0, 0.4, -0.75), rotation_degrees=v3(90, 0, 0),
     mesh=sub("CylinderMesh", material=brass, top_radius="0.12", bottom_radius="0.42", height="1.1", radial_segments="16"))
node("Lever", "MeshInstance3D", parent="Tower/Horn", position=v3(0.25, 0.45, 0.1), rotation_degrees=v3(20, 0, 0),
     mesh=sub("CylinderMesh", material=dark_planks, top_radius="0.04", bottom_radius="0.04", height="0.5"))
node("HornStand", "MeshInstance3D", parent="Tower/Horn", position=v3(0, -0.47, 0),
     mesh=sub("BoxMesh", material=dark_planks, size=v3(0.8, 0.45, 0.6)))
wall_sign("HornSign", "Tower", 297, UP_Y + 1.8, "FOG HORN")
# A brass telescope on a tripod, looking out of the west window.
node("Telescope", "Node3D", parent="Tower", position=v3(*polar(250, 3.1, UP_Y)), rotation_degrees=v3(0, 250 + 180, 0))
for i in range(3):
    leg_a = i / 3.0 * 360.0
    node("Leg%d" % i, "MeshInstance3D", parent="Tower/Telescope", position=v3(*polar(leg_a, 0.18, 0.62)),
         rotation_degrees=v3(-14 * math.cos(math.radians(leg_a)), 0, 14 * math.sin(math.radians(leg_a))),
         mesh=sub("CylinderMesh", material=dark_planks, top_radius="0.025", bottom_radius="0.03", height="1.3"))
node("Tube", "MeshInstance3D", parent="Tower/Telescope", position=v3(0, 1.35, -0.2), rotation_degrees=v3(80, 0, 0),
     mesh=sub("CylinderMesh", material=brass, top_radius="0.06", bottom_radius="0.09", height="1.1", radial_segments="12"))
node("WatchStool", "StaticBody3D", parent="Tower", position=v3(*polar(238, 2.2, UP_Y)))
model("Model", "painted_wooden_stool", "Tower/WatchStool", rot=(0, 70, 0))
node("Shape", "CollisionShape3D", parent="Tower/WatchStool", position=v3(0, 0.29, 0), shape=sub("CylinderShape3D", radius="0.2", height="0.58"))
model("WallClock", "wall_clock", "Tower", pos=polar(342, inner_r(UP_Y + 1.8) - 0.04, UP_Y + 1.8), rot=(0, 342 + 180, 0), scale=1.5)
for i, (angle, size, y) in enumerate(((272, (0.7, 0.55, 0.6), 0.275), (280, (0.6, 0.5, 0.55), 0.25))):
    node("Crate%d" % i, "StaticBody3D", parent="Tower", position=v3(*polar(angle, 3.7, UP_Y + y)),
         rotation_degrees=v3(0, angle + 11 * i, 0))
    node("Mesh", "MeshInstance3D", parent="Tower/Crate%d" % i, mesh=sub("BoxMesh", material=planks, size=v3(*size)))
    node("Shape", "CollisionShape3D", parent="Tower/Crate%d" % i, shape=sub("BoxShape3D", size=v3(*size)))

# --- Lights ---
# Lanterns on little wall shelves, flickering. Placed where the stairs don't run along the wall.
for i, (angle, y) in enumerate(((305, GROUND_Y + 1.8), (16, GROUND_Y + 1.8), (148, MID_Y + 1.7), (218, MID_Y + 1.7),
                                (332, UP_Y + 1.7), (262, UP_Y + 1.5), (75, 7.6), (285, 13.4), (110, 19.4))):
    shelf = "Tower/Sconce%d" % i
    node("Sconce%d" % i, "Node3D", parent="Tower", position=v3(*polar(angle, inner_r(y) - 0.2, y)),
         rotation_degrees=v3(0, angle + 180, 0))
    node("Shelf", "MeshInstance3D", parent=shelf, position=v3(0, -0.03, 0.04),
         mesh=sub("BoxMesh", material=dark_planks, size=v3(0.42, 0.06, 0.36)))
    model("Lantern", "wooden_lantern_01", shelf, scale=0.55)
    warm_light("Light", shelf, (0, 0.35, 0.25), 0.7, 4.5, flicker=True)
warm_light("GroundLight", "Tower", (0, GROUND_Y + 4.0, 0), 1.2, 10.0, shadow=True)
warm_light("MiddleLight", "Tower", (0, MID_Y + 3.8, 0), 1.1, 9.5)
warm_light("UpperLight", "Tower", (0, UP_Y + 3.8, 0), 1.0, 9.0)

# --- Spawn points and spawned things ----------------------------------------------------------------------
node("OilSpawns", "Node3D")
for i, angle in enumerate([262, 273, 284, 295, 306]):
    node("Oil%d" % i, "Marker3D", parent="OilSpawns", position=v3(*polar(angle, 3.55, GROUND_Y)))
node("BarrelSpawn", "Marker3D", position=v3(*polar(245, 3.3, GROUND_Y)))
node("BucketSpawns", "Node3D")
for i, angle in enumerate([40, 53]):
    node("Bucket%d" % i, "Marker3D", parent="BucketSpawns", position=v3(*polar(angle, 3.0, GROUND_Y)))

# --- Hazards, sites out at sea, the rowboat ------------------------------------------------------------
node("Hazards", "Node3D", script=HAZARDS_SCRIPT)
node("Sites", "Node3D", script=SITES_SCRIPT)
instance("Rowboat", ROWBOAT_SCENE, position=v3(5.4, 0, 17.5), rotation_degrees=v3(0, 180, 0))

for name in ("Players", "Props", "Creatures", "Ships"):
    node(name, "Node3D")
for name in ("Player", "Prop", "Creature", "Ship"):
    node(name + "Spawner", "MultiplayerSpawner", spawn_path='NodePath("../%ss")' % name)

node("SpectatorCamera", "Camera3D", position=v3(36, 26, 44), fov="70.0", far="500.0")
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
