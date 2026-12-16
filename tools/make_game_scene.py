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
              shader_parameter__plaster_arm=tex("painted_plaster_wall", "arm"))
storage_paint = mat(0.95, 0.75, 0.2, rough=0.8)


def label(name, parent, pos, text, color, size=48):
    node(name, "Label3D", parent=parent, position=v3(*pos), pixel_size="0.004", billboard="1",
         font=LABEL_FONT, font_size=str(size), outline_size="14", outline_modulate=col(0.05, 0.06, 0.1),
         modulate=col(*color), text='"%s"' % text)


def warm_light(name, parent, pos, energy=1.0, rng=5.0, shadow=False):
    props = dict(position=v3(*pos), light_color=col(1.0, 0.75, 0.45), light_energy=fmt(energy), omni_range=fmt(rng))
    if shadow:
        props["shadow_enabled"] = "true"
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
node("Island", "CSGCombiner3D", use_collision="true")
node("Rock", "CSGCylinder3D", parent="Island", position=v3(0, -3.5, 0), radius="14.0", height="12.0", sides="40", material=terrain)
node("CoveChannel", "CSGBox3D", parent="Island", position=v3(0, 2, 15), operation="2", size=v3(5, 6, 12), material=terrain)
node("Ramp", "CSGBox3D", parent="Island", position=v3(0, 0.268, 13.907), rotation_degrees=v3(21.8, 0, 0),
     size=v3(5, 0.5, 10.77), material=terrain)

node("Decor", "Node3D")
# Boulders around the shore (scanned rocks from Poly Haven, scaled up).
for i in range(34):
    a = (i / 34.0) * math.tau + random.uniform(-0.05, 0.05)
    if abs(math.atan2(math.sin(a), math.cos(a))) < 0.32:
        continue  # the cove
    r = random.uniform(13.3, 15.2)
    y = random.uniform(-0.6, 1.9)
    if random.random() < 0.7:
        asset, s = "rock_07", random.uniform(7.0, 11.0)
    else:
        asset, s = "rock_09", random.uniform(16.0, 24.0)
    model("Boulder%d" % i, asset, "Decor", pos=(math.sin(a) * r, y, math.cos(a) * r),
          rot=(random.uniform(-25, 25), random.uniform(0, 360), random.uniform(-25, 25)), scale=s)
# The reef: jagged rocks further out (the thing ships must not hit).
reef_mesh = sub("CylinderMesh", material=reef_rock, top_radius="0.1", bottom_radius="1.2", height="3.0", radial_segments="7", rings="2")
for i in range(40):
    a = random.uniform(0, math.tau)
    if abs(math.atan2(math.sin(a), math.cos(a))) < 0.5:
        continue
    r = random.uniform(26.0, 31.0)
    s = random.uniform(0.6, 1.6)
    node("Reef%d" % i, "MeshInstance3D", parent="Decor", position=v3(math.sin(a) * r, random.uniform(-0.8, 0.2), math.cos(a) * r),
         rotation_degrees=v3(random.uniform(-15, 15), random.uniform(0, 360), random.uniform(-15, 15)),
         scale=v3(s, s * random.uniform(0.7, 1.4), s), mesh=reef_mesh)
# Buoys bobbing past the reef, each with a blinking red light.
for i, angle in enumerate([50, 165, 290]):
    a = math.radians(angle)
    node("Buoy%d" % i, "Node3D", parent="Decor", position=v3(math.sin(a) * 34, 0, math.cos(a) * 34), script=BOBBER_SCRIPT,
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
label("CoveSign", "Decor", (0, 4.3, 10.2), "THE COVE\\nthe sea current washes things up here", (0.8, 0.9, 1.0))
# Barrels and a lantern by the tower door. The barrels catch rain water: fill buckets here.
node("DoorBarrels", "StaticBody3D", parent="Decor", position=v3(1.9, 2.5, 3.6), metadata__station='"rain_barrel"')
model("BarrelA", "Barrel_01", "Decor/DoorBarrels", rot=(0, 20, 0))
model("BarrelB", "Barrel_01", "Decor/DoorBarrels", pos=(0.62, 0, -0.25), rot=(0, 75, 0))
node("Shape", "CollisionShape3D", parent="Decor/DoorBarrels", position=v3(0.3, 0.45, -0.12),
     shape=sub("BoxShape3D", size=v3(1.2, 0.9, 0.65)))
label("Label", "Decor/DoorBarrels", (0.3, 1.25, 0), "RAIN BARREL", (0.7, 0.85, 1.0), 32)
model("DoorLantern", "wooden_lantern_01", "Decor", pos=(-1.15, 2.5, 3.7), rot=(0, 25, 0), scale=0.9)
warm_light("DoorLight", "Decor", (-1.15, 3.0, 3.9), 1.2, 6.0)

# --- The tower -------------------------------------------------------------------------------------------
node("Tower", "Node3D")
outer_mesh = sub("CylinderMesh", top_radius="2.8", bottom_radius="3.6", height="9.0", radial_segments="32", rings="1")
inner_mesh = sub("CylinderMesh", top_radius="2.5", bottom_radius="3.3", height="9.4", radial_segments="32", rings="1")
node("Shell", "CSGCombiner3D", parent="Tower", use_collision="true")
node("Outer", "CSGMesh3D", parent="Tower/Shell", position=v3(0, 7, 0), mesh=outer_mesh, material=stripes)
node("Inner", "CSGMesh3D", parent="Tower/Shell", position=v3(0, 7, 0), operation="2", mesh=inner_mesh, material=plaster)
node("Door", "CSGBox3D", parent="Tower/Shell", position=v3(0, 3.75, 3.3), operation="2", size=v3(1.6, 2.5, 2.0), material=plaster)
node("HornWindow", "CSGBox3D", parent="Tower/Shell", position=v3(0, 8.1, -3.0), operation="2", size=v3(1.0, 1.0, 1.4), material=plaster)
for i, (angle, y) in enumerate([(90, 4.4), (270, 4.4), (90, 9.0), (270, 9.0), (215, 4.4), (145, 9.0)]):
    a = math.radians(angle)
    node("Window%d" % i, "CSGBox3D", parent="Tower/Shell", position=v3(math.sin(a) * 3.1, y, math.cos(a) * 3.1),
         rotation_degrees=v3(0, angle, 0), operation="2", size=v3(0.7, 1.0, 1.4), material=plaster)
# Door frame.
node("DoorFrame", "MeshInstance3D", parent="Tower", position=v3(0, 5.05, 3.45),
     mesh=sub("BoxMesh", material=dark_planks, size=v3(1.9, 0.18, 0.4)))
# Wooden floor on the ground level (the island rock is underneath).
node("GroundFloor", "MeshInstance3D", parent="Tower", position=v3(0, 2.51, 0),
     mesh=sub("CylinderMesh", material=floor_wood, top_radius="3.3", bottom_radius="3.3", height="0.02", radial_segments="32"))

# Middle floor (with a hatch) and the gallery up top (with a hatch).
node("Floor2", "CSGCombiner3D", parent="Tower", use_collision="true")
node("Boards", "CSGCylinder3D", parent="Tower/Floor2", position=v3(0, 6.875, 0), radius="2.95", height="0.25", sides="32", material=floor_wood)
node("Hatch", "CSGBox3D", parent="Tower/Floor2", position=v3(-2.2, 6.875, 0), operation="2", size=v3(1.3, 1.0, 1.3), material=dark_planks)
node("Gallery", "CSGCombiner3D", parent="Tower", use_collision="true")
node("Deck", "CSGCylinder3D", parent="Tower/Gallery", position=v3(0, 11.35, 0), radius="4.0", height="0.3", sides="40", material=grate)
node("Hatch", "CSGBox3D", parent="Tower/Gallery", position=v3(1.6, 11.35, 0), operation="2", size=v3(1.3, 1.0, 1.2), material=grate)
# Railing: a low wall you can jump over (careful in the wind!) plus posts and a top rail.
node("Railing", "CSGCombiner3D", parent="Tower", use_collision="true")
node("Band", "CSGCylinder3D", parent="Tower/Railing", position=v3(0, 11.775, 0), radius="4.0", height="0.55", sides="40", material=rusty)
node("Cut", "CSGCylinder3D", parent="Tower/Railing", position=v3(0, 11.775, 0), operation="2", radius="3.92", height="0.7", sides="40", material=rusty)
node("TopRail", "MeshInstance3D", parent="Tower", position=v3(0, 12.45, 0),
     mesh=sub("TorusMesh", material=iron, inner_radius="3.92", outer_radius="4.02", rings="48", ring_segments="6"))
rail_post = sub("CylinderMesh", material=iron, top_radius="0.035", bottom_radius="0.035", height="0.95")
for i in range(16):
    a = i / 16.0 * math.tau
    node("RailPost%d" % i, "MeshInstance3D", parent="Tower", position=v3(math.sin(a) * 3.97, 11.97, math.cos(a) * 3.97), mesh=rail_post)

# Lamp room: glass walls with a door to the gallery, and a red roof.
node("LampRoom", "CSGCombiner3D", parent="Tower", use_collision="true")
node("Glass", "CSGCylinder3D", parent="Tower/LampRoom", position=v3(0, 12.7, 0), radius="2.5", height="2.4", sides="24", material=glass)
node("Hollow", "CSGCylinder3D", parent="Tower/LampRoom", position=v3(0, 12.7, 0), operation="2", radius="2.4", height="2.6", sides="24", material=glass)
node("GlassDoor", "CSGBox3D", parent="Tower/LampRoom", position=v3(0, 12.55, 2.45), operation="2", size=v3(1.1, 2.1, 1.0), material=glass)
frame = sub("BoxMesh", material=iron, size=v3(0.08, 2.4, 0.08))
for i in range(12):
    a = (i + 0.5) / 12.0 * math.tau
    if abs(math.atan2(math.sin(a), math.cos(a))) < 0.3:
        continue
    node("Frame%d" % i, "MeshInstance3D", parent="Tower", position=v3(math.sin(a) * 2.48, 12.7, math.cos(a) * 2.48), mesh=frame)
node("Roof", "MeshInstance3D", parent="Tower", position=v3(0, 14.7, 0),
     mesh=sub("CylinderMesh", material=roof_paint, top_radius="0.15", bottom_radius="2.85", height="1.6", radial_segments="24"))
node("RoofBall", "MeshInstance3D", parent="Tower", position=v3(0, 15.65, 0),
     mesh=sub("SphereMesh", material=iron, radius="0.22", height="0.44"))
node("RoofRim", "MeshInstance3D", parent="Tower", position=v3(0, 13.92, 0),
     mesh=sub("CylinderMesh", material=iron, top_radius="2.7", bottom_radius="2.7", height="0.08", radial_segments="24"))

# The lamp: a brass stand (press E here) and the light itself.
node("LampStand", "StaticBody3D", parent="Tower", position=v3(0, 12.0, 0), metadata__station='"lamp"')
node("Shape", "CollisionShape3D", parent="Tower/LampStand", shape=sub("CylinderShape3D", radius="0.55", height="1.0"))
node("Mesh", "MeshInstance3D", parent="Tower/LampStand",
     mesh=sub("CylinderMesh", material=brass, top_radius="0.35", bottom_radius="0.55", height="1.0", radial_segments="16"))
bulb_mat = mat(1.0, 0.9, 0.6, emission=(1.0, 0.75, 0.35), energy=7.0)
beam_mat = sub("ShaderMaterial", render_priority="1", shader=BEAM_SHADER, shader_parameter__intensity="0.55")
beam_mesh = sub("CylinderMesh", material=beam_mat, top_radius="0.25", bottom_radius="5.0", height="45.0",
                radial_segments="24", rings="1", cap_top="false", cap_bottom="false")
node("Lamp", "Node3D", parent="Tower", position=v3(0, 12.6, 0), script=LAMP_SCRIPT)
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
     spot_range="60.0", spot_angle="7.0")
node("SpotB", "SpotLight3D", parent="Tower/Lamp/Lens", rotation_degrees=v3(0, 180, 0), light_color=col(1.0, 0.85, 0.55),
     light_energy="12.0", spot_range="60.0", spot_angle="7.0")
node("Glow", "OmniLight3D", parent="Tower/Lamp", light_color=col(1.0, 0.8, 0.5), light_energy="2.5", omni_range="9.0")

# Fog horn on the middle floor.
node("Horn", "StaticBody3D", parent="Tower", position=v3(0, 7.7, -2.0), metadata__station='"horn"')
node("Shape", "CollisionShape3D", parent="Tower/Horn", position=v3(0, 0.2, -0.2), shape=sub("BoxShape3D", size=v3(0.9, 1.0, 0.9)))
node("Box", "MeshInstance3D", parent="Tower/Horn", position=v3(0, 0, 0), mesh=sub("BoxMesh", material=rusty, size=v3(0.7, 0.5, 0.5)))
node("Trumpet", "MeshInstance3D", parent="Tower/Horn", position=v3(0, 0.4, -0.75), rotation_degrees=v3(90, 0, 0),
     mesh=sub("CylinderMesh", material=brass, top_radius="0.12", bottom_radius="0.42", height="1.1", radial_segments="16"))
node("Lever", "MeshInstance3D", parent="Tower/Horn", position=v3(0.25, 0.45, 0.1), rotation_degrees=v3(20, 0, 0),
     mesh=sub("CylinderMesh", material=dark_planks, top_radius="0.04", bottom_radius="0.04", height="0.5"))
label("Label", "Tower/Horn", (0, 1.1, 0.2), "FOG HORN", (1.0, 0.85, 0.5))

# Ladders: climb with W/S. exit_point = where you step off at the top.
ladder_rail = sub("BoxMesh", material=planks, size=v3(0.07, 1.0, 0.07))
ladder_rung = sub("BoxMesh", material=planks, size=v3(0.05, 0.05, 0.7))


def ladder(name, center, size, exit_point, rail_x, y_from, y_to):
    node(name, "Area3D", parent="Tower", groups=["ladders"], position=v3(*center), collision_layer="16",
         collision_mask="0", monitoring="false", metadata__exit_point=v3(*exit_point))
    node("Shape", "CollisionShape3D", parent="Tower/" + name, shape=sub("BoxShape3D", size=v3(*size)))
    height = y_to - y_from
    for side, z in (("L", -0.35), ("R", 0.35)):
        node("Rail" + side, "MeshInstance3D", parent="Tower/" + name,
             position=v3(rail_x - center[0], (y_from + y_to) / 2 - center[1], z), scale=v3(1, height, 1), mesh=ladder_rail)
    y = y_from + 0.3
    i = 0
    while y < y_to - 0.1:
        node("Rung%d" % i, "MeshInstance3D", parent="Tower/" + name, position=v3(rail_x - center[0], y - center[1], 0), mesh=ladder_rung)
        y += 0.35
        i += 1


ladder("Ladder1", (-2.2, 5.4, 0), (1.3, 5.8, 1.3), (-2.0, 7.0, 1.3), -2.72, 2.5, 7.9)
ladder("Ladder2", (1.6, 9.9, 0), (1.3, 5.8, 1.2), (1.5, 11.5, 1.25), 2.18, 7.0, 12.2)

# Storage room corner: drop salvage here and it turns into money.
node("Storage", "Area3D", parent="Tower", position=v3(1.6, 3.3, -1.4), collision_layer="0", collision_mask="4", monitorable="false")
node("Shape", "CollisionShape3D", parent="Tower/Storage", shape=sub("BoxShape3D", size=v3(2.0, 1.6, 2.0)))
node("FloorPaint", "MeshInstance3D", parent="Tower/Storage", position=v3(0, -0.775, 0),
     mesh=sub("BoxMesh", material=storage_paint, size=v3(2.0, 0.02, 2.0)), cast_shadow="0")
node("Inside", "MeshInstance3D", parent="Tower/Storage", position=v3(0, -0.77, 0),
     mesh=sub("BoxMesh", material=mat(0.25, 0.2, 0.15), size=v3(1.8, 0.02, 1.8)), cast_shadow="0")
label("Label", "Tower/Storage", (0, 1.0, 0), "STORAGE\\ndrop salvage here = $$$", (1.0, 0.85, 0.4))
# Oil corner: a metal rack by the wall.
rack_angle = math.degrees(math.atan2(-2.05, -1.8)) + 180.0
node("OilRack", "StaticBody3D", parent="Tower", position=v3(-2.05, 2.5, -1.8), rotation_degrees=v3(0, rack_angle, 0))
model("Model", "worn_metal_rack", "Tower/OilRack", scale=0.8)
node("Shape", "CollisionShape3D", parent="Tower/OilRack", position=v3(0, 0.76, 0), shape=sub("BoxShape3D", size=v3(0.74, 1.52, 0.48)))
model("Bucket", "wooden_bucket_01", "Tower/OilRack", pos=(0.15, 0.62, 0), scale=0.7)
label("OilLabel", "Tower", (-0.5, 4.4, -2.4), "LAMP OIL\\ncarry it up to the lamp", (1.0, 0.55, 0.4))
label("LampSign", "Tower", (0.0, 13.9, 0.0), "THE LAMP", (1.0, 0.9, 0.6), 40)
# The keepers' room on the middle floor.
node("Table", "StaticBody3D", parent="Tower", position=v3(1.2, 7.0, 1.4))
model("Model", "WoodenTable_01", "Tower/Table", scale=(0.6, 1.35, 1.0))
node("Shape", "CollisionShape3D", parent="Tower/Table", position=v3(0, 0.37, 0), shape=sub("BoxShape3D", size=v3(1.05, 0.74, 0.64)))
model("OilLamp", "vintage_oil_lamp", "Tower/Table", pos=(0.25, 0.74, -0.05), scale=0.45)
warm_light("OilLampLight", "Tower/Table", (0.25, 1.0, -0.05), 0.7, 3.5)
node("Stool", "StaticBody3D", parent="Tower", position=v3(0.45, 7.0, 2.05))
model("Model", "painted_wooden_stool", "Tower/Stool", rot=(0, 20, 0))
node("Shape", "CollisionShape3D", parent="Tower/Stool", position=v3(0, 0.29, 0), shape=sub("CylinderShape3D", radius="0.2", height="0.58"))
node("Bunk", "StaticBody3D", parent="Tower", position=v3(1.35, 7.0, -1.75), rotation_degrees=v3(0, -38, 0))
model("Model", "vintage_day_bed", "Tower/Bunk", pos=(0, 0, 0.03), scale=0.85)
node("Shape", "CollisionShape3D", parent="Tower/Bunk", position=v3(0, 0.25, 0), shape=sub("BoxShape3D", size=v3(1.68, 0.5, 0.72)))
clock_a = math.radians(235)
model("WallClock", "wall_clock", "Tower", pos=(math.sin(clock_a) * 2.66, 9.3, math.cos(clock_a) * 2.66),
      rot=(0, 235 + 180, 0), scale=1.5)
model("LifeRing", "lifebuoy", "Tower", pos=(math.sin(math.radians(300)) * 2.95, 5.0, math.cos(math.radians(300)) * 2.95),
      rot=(0, 300 + 180, 0), scale=0.9)
# The generator turns the lamp's lens (it breaks down sometimes: hold E to fix it).
gen_angle = math.degrees(math.atan2(2.15, 1.35))
node("Generator", "StaticBody3D", parent="Tower", position=v3(2.15, 2.5, 1.35), rotation_degrees=v3(0, gen_angle, 0),
     metadata__station='"generator"')
model("Model", "portable_generator", "Tower/Generator", rot=(0, 180, 0), scale=1.15)
node("Shape", "CollisionShape3D", parent="Tower/Generator", position=v3(0, 0.34, 0),
     shape=sub("BoxShape3D", size=v3(0.95, 0.68, 0.66)))
label("Label", "Tower/Generator", (0, 1.05, 0), "GENERATOR", (1.0, 0.85, 0.5), 32)
# Warm lights inside.
warm_light("GroundLight", "Tower", (0, 5.6, 0), 0.9, 6.5, shadow=True)
warm_light("MiddleLight", "Tower", (0.5, 10.2, 0.5), 1.0, 5.5)

# --- Spawn points and spawned things ----------------------------------------------------------------------
node("OilSpawns", "Node3D")
for i, (x, z) in enumerate([(-1.3, -2.1), (-0.7, -2.4), (-0.1, -2.55), (0.5, -2.45), (-1.0, -1.6)]):
    node("Oil%d" % i, "Marker3D", parent="OilSpawns", position=v3(x, 2.5, z))
node("BarrelSpawn", "Marker3D", position=v3(-0.2, 2.5, -1.4))
node("BucketSpawns", "Node3D")
for i, (x, z) in enumerate([(1.3, 2.5), (1.55, 2.0)]):
    node("Bucket%d" % i, "Marker3D", parent="BucketSpawns", position=v3(x, 2.5, z))

# --- Hazards, sites out at sea, the rowboat ------------------------------------------------------------
node("Hazards", "Node3D", script=HAZARDS_SCRIPT)
node("Sites", "Node3D", script=SITES_SCRIPT)
instance("Rowboat", ROWBOAT_SCENE, position=v3(5.4, 0, 17.5), rotation_degrees=v3(0, 180, 0))

for name in ("Players", "Props", "Creatures", "Ships"):
    node(name, "Node3D")
for name in ("Player", "Prop", "Creature", "Ship"):
    node(name + "Spawner", "MultiplayerSpawner", spawn_path='NodePath("../%ss")' % name)

node("SpectatorCamera", "Camera3D", position=v3(22, 16, 26), fov="70.0", far="500.0")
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
