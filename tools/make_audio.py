# Build the game's audio files from downloaded CC0 / CC-BY sources.
# usage: python3 -I make_audio.py <download_dir> <output_dir> [only these outputs, e.g. sfx/horn.ogg ...]
import os, subprocess, sys
import numpy as np

SRC, OUT = sys.argv[1], sys.argv[2]
ONLY = set(sys.argv[3:])
RATE = 44100


def load(path, channels):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(SRC, path), "-ac", str(channels),
                          "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    a = np.frombuffer(raw, np.float32).copy()
    return a.reshape(-1, channels)


def save(a, name, quality):
    if ONLY and name not in ONLY:
        return
    path = os.path.join(OUT, name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    ch = a.shape[1]
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", str(ch), "-i", "-",
                    "-c:a", "libvorbis", "-q:a", str(quality), path], input=a.astype(np.float32).tobytes(), check=True)
    print(f"{name:34s} {len(a)/RATE:6.2f}s {os.path.getsize(path)//1024:5d} KB")


def cut(a, start=0.0, dur=None):
    s = int(start * RATE)
    e = len(a) if dur is None else min(len(a), s + int(dur * RATE))
    return a[s:e].copy()


def fade(a, fin=0.0, fout=0.0):
    n = len(a)
    if fin > 0:
        k = min(n, int(fin * RATE))
        a[:k] *= np.linspace(0, 1, k)[:, None]
    if fout > 0:
        k = min(n, int(fout * RATE))
        a[n - k:] *= np.linspace(1, 0, k)[:, None]
    return a


def trim_silence(a, thresh_db=-50.0):
    level = np.max(np.abs(a), axis=1)
    idx = np.where(level > 10 ** (thresh_db / 20))[0]
    if len(idx) == 0:
        return a
    s = max(0, idx[0] - int(0.005 * RATE))
    e = min(len(a), idx[-1] + int(0.05 * RATE))
    return a[s:e].copy()


def norm(a, peak_db):
    p = np.max(np.abs(a))
    return a * (10 ** (peak_db / 20) / p) if p > 0 else a


def loopify(a, xfade):
    # Seamless loop: blend the tail into the head so the end flows into the start.
    k = int(xfade * RATE)
    body = a[k:].copy()
    t = np.linspace(0, 1, k)[:, None]
    body[-k:] = body[-k:] * np.sqrt(1 - t) + a[:k] * np.sqrt(t)
    return body


def mix_at(length, placements, channels):
    out = np.zeros((int(length * RATE), channels), np.float32)
    for clip, at in placements:
        s = int(at * RATE) % len(out)
        n = len(clip)
        first = min(n, len(out) - s)
        out[s:s + first] += clip[:first]
        if first < n:  # wrap around so the loop stays seamless
            out[:n - first] += clip[first:]
    return out


def one(src, name, peak=-1.0, start=0.0, dur=None, fin=0.0, fout=0.02, q=4, trim=True):
    a = cut(load(src, 1), start, dur)
    if trim:
        a = trim_silence(a)
    save(norm(fade(a, fin, fout), peak), name, q)


# ---------- one-shot effects (mono, played in 3D) ----------
one("fs/543897_3279490-hq.mp3", "sfx/horn.ogg", -1.0, start=0.15, dur=4.7, fin=0.05, fout=0.9, trim=False)
one("x_sfx_100_v2/sfx100v2_thunder_01.ogg", "sfx/thunder.ogg", -1.0, fout=0.6)
one("x_100-CC0-SFX_0/gong_02.ogg", "sfx/ship_bell.ogg", -2.0, fout=0.2)
one("x_water-splash-slime-sfx/splash_04.ogg", "sfx/splash.ogg", -2.0)
one("x_water-splash-slime-sfx/loop_bubbles_02.ogg", "sfx/glug.ogg", -4.0, dur=1.5, fin=0.05, fout=0.4, trim=False)
one("x_100-CC0-SFX_0/tools_05.ogg", "sfx/hammer.ogg", -3.0)
one("glass_breaking.wav", "sfx/crash.ogg", -1.0)
one("ship_destroyed_1.ogg", "sfx/wreck.ogg", -1.0, dur=9.0, fout=3.5, trim=False)
one("x_sfx_breaking_and_falling/bfh1_wood_hit_02.ogg", "sfx/thud.ogg", -3.0)
one("x_80-CC0-creature-SFX_0/bug_04.ogg", "sfx/screech.ogg", -3.0)
one("x_80-CC0-creature-SFX_0/hurt_03.ogg", "sfx/creature_hurt.ogg", -3.0)
one("x_RPGsounds_Kenney/OGG/handleCoins.ogg", "sfx/cash.ogg", -3.0)
one("x_100-CC0-SFX_0/plop_02.ogg", "sfx/pop.ogg", -4.0)
one("wind woosh loop.ogg", "sfx/gust.ogg", -2.0, start=0.5, dur=3.2, fin=1.0, fout=1.6, trim=False)
for i in range(1, 5):
    one(f"x_sfx_100_v2/sfx100v2_footstep_wood_0{i}.ogg", f"sfx/step_wood_{i}.ogg", -6.0)
for i in range(0, 4):
    one(f"x_RPGsounds_Kenney/OGG/footstep0{i}.ogg", f"sfx/step_ground_{i + 1}.ogg", -6.0)
for i in range(1, 4):
    one(f"x_sfx_100_v2/sfx100v2_footstep_wet_0{i}.ogg", f"sfx/step_wet_{i}.ogg", -8.0)

# ---------- interface (mono) ----------
one("x_kenney_interfaceSounds/Audio/click_002.ogg", "ui/click.ogg", -3.0, q=5)
one("x_kenney_interfaceSounds/Audio/tick_002.ogg", "ui/hover.ogg", -6.0, q=5)
one("x_kenney_interfaceSounds/Audio/confirmation_001.ogg", "ui/buy.ogg", -3.0, q=5)
one("x_kenney_interfaceSounds/Audio/error_004.ogg", "ui/error.ogg", -4.0, q=5)
one("x_kenney_interfaceSounds/Audio/pluck_001.ogg", "ui/chat.ogg", -6.0, q=5)

# ---------- ambience loops (stereo) ----------
rain = cut(load("amb_rain_loop_1.ogg", 2), 4.0, 42.0)
save(norm(loopify(rain, 2.0), -3.0), "ambience/rain_loop.ogg", 3)
wind = load("wind woosh loop.ogg", 2)
save(norm(loopify(wind, 0.8), -3.0), "ambience/wind_loop.ogg", 3)
waves = [f"wave_0{i}_cc0-18363__jasinski__alkaibeach.flac" for i in range(1, 5)] + \
        [f"wave_0{i}_cc0-11505__transitking__wavesound.flac" for i in range(1, 5)]
rng = np.random.default_rng(7)
places, t = [], 0.0
for rep in range(2):
    for w in rng.permutation(waves):
        clip = norm(load(w, 2), -6.0 + rng.uniform(-3, 0))
        places.append((fade(clip, 0.05, 0.4), t))
        t += rng.uniform(2.6, 3.6)
sea = mix_at(t, places, 2)
save(norm(sea, -3.0), "ambience/sea_loop.ogg", 3)

# ---------- music + stings (Kevin MacLeod, CC-BY 4.0) ----------
def music(src, name, dur=None, fout=0.0, q=3, peak=-1.0):
    a = cut(load("music/" + src, 2), 0.0, dur)
    save(norm(fade(a, 0.0, fout), peak), name, q)


music("Netherworld Shanty.mp3", "music/menu_netherworld_shanty.ogg", q=2)
music("Penumbra.mp3", "music/night_penumbra.ogg", dur=200.0, fout=6.0, q=2)
music("Darkling.mp3", "music/danger_darkling.ogg", q=2)
music("Captain Scurvy.mp3", "music/dawn_captain_scurvy.ogg", q=2)
music("Light Sting.mp3", "music/sting_dawn.ogg", q=3)
music("Der Kleber Sting.mp3", "music/sting_fired.ogg", q=3)
music("Danse Macabre - Big Hit 1.mp3", "music/sting_lamp_out.ogg", q=3)
music("Loping Sting.mp3", "music/sting_new_season.ogg", q=3)

# ---------- season update: gulls, fire, clockwork, waves, eels, boss, creaks ----------
# Freesound (CC0): gull calls by Joker313, poodaddy69, Vurca, nigelcoop; steam by Ekrcoaster;
# the fire loop is a crossfaded loop of "log fire" by TheWoodlandNomad. Everything else: CC0 packs above.
for i, (src, start, dur) in enumerate([("fs2/fs683400_Joker313.mp3", 0.95, 0.75), ("fs2/fs683400_Joker313.mp3", 2.65, 0.85),
                                       ("fs2/fs683400_Joker313.mp3", 3.55, 0.85), ("fs2/fs496203_poodaddy69.mp3", 0.45, 1.05)]):
    one(src, f"sfx/gull_{i + 1}.ogg", -3.0, start=start, dur=dur, fin=0.01, fout=0.12)
one("fs2/fs73497_nigelcoop.mp3", "sfx/gull_scared.ogg", -2.0, dur=2.2, fout=0.4)
one("fs2/fs318092_Vurca.mp3", "sfx/gull_long.ogg", -3.0, start=2.0, dur=6.0, fin=0.3, fout=1.5, trim=False)
one("fs2/fs666290_Ekrcoaster.mp3", "sfx/douse.ogg", -2.0, dur=2.6, fout=1.2)
one("x_water-splash-slime-sfx/loop_water_01.ogg", "sfx/fill.ogg", -6.0, dur=1.0, fin=0.05, fout=0.4, trim=False)
for i in range(1, 4):
    one(f"x_RPGsounds_Kenney/OGG/creak{i}.ogg", f"sfx/creak_{i}.ogg", -3.0)
# The clockwork jamming: a latch snapping and the machine grinding to a stop.
jam = mix_at(0.8, [(trim_silence(load("x_RPGsounds_Kenney/OGG/metalLatch.ogg", 1)), 0.0),
                   (trim_silence(load("x_100-CC0-SFX_0/machine_02.ogg", 1)) * 0.9, 0.06)], 1)
save(norm(fade(jam, 0.0, 0.15), -2.0), "sfx/clockwork_jam.ogg", 4)
one("x_100-CC0-SFX_0/explosion.ogg", "sfx/explosion.ogg", -1.0)
one("x_80-CC0-creature-SFX_0/roar_02.ogg", "sfx/boss_roar.ogg", -1.0)
one("x_100-CC0-SFX_0/slam_02.ogg", "sfx/boss_slam.ogg", -1.0)
one("x_80-CC0-creature-SFX_0/monster_02.ogg", "sfx/eel_hiss.ogg", -3.0)
one("x_water-splash-slime-sfx/splash_01.ogg", "sfx/big_splash.ogg", -1.0)
one("x_water-splash-slime-sfx/bubble_02.ogg", "sfx/bubbles.ogg", -5.0)
one("x_water-splash-slime-sfx/splash_12.ogg", "sfx/row.ogg", -8.0)
one("x_100-CC0-SFX_0/metal_05.ogg", "sfx/clang.ogg", -3.0)
one("x_100-CC0-SFX_0/tools_02.ogg", "sfx/scrape.ogg", -5.0)
one("x_sfx_100_v2/sfx100v2_air_02.ogg", "sfx/ignite.ogg", -3.0)
crash = norm(load("wave_01_cc0-18363__jasinski__alkaibeach.flac", 1), -2.0)
splash = norm(load("x_water-splash-slime-sfx/splash_02.ogg", 1), -4.0)
crash = mix_at(len(crash) / RATE, [(crash, 0.0), (splash, 0.0)], 1)
save(norm(fade(crash, 0.0, 0.8), -1.0), "sfx/wave_crash.ogg", 4)
fire = load("fs2/fire_woodlandnomad_363092_loop.wav", 1)
save(norm(fire, -3.0), "ambience/fire_loop.ogg", 3)
# The clockwork running: tick, tock (the same click, slower and lower) over a soft whirr of gears.
tick = trim_silence(load("x_kenney_interfaceSounds/Audio/tick_004.ogg", 1))
tock = np.interp(np.arange(0, len(tick), 0.75), np.arange(len(tick)), tick[:, 0])[:, None].astype(np.float32)
whirr = loopify(cut(load("x_sfx_100_v2/sfx100v2_loop_machine_02.ogg", 1), 1.0, 2.25), 0.25)
whirr = norm(whirr, -26.0)
clock = mix_at(2.0, [(tick, 0.0), (tock * 0.75, 0.5), (tick * 0.9, 1.0), (tock * 0.7, 1.5)], 1)
clock[:len(whirr)] += whirr[:len(clock)]
save(norm(clock, -3.0), "ambience/clockwork_loop.ogg", 4)
alarm = load("x_sfx_loops/alarm_01.ogg", 1)
save(norm(alarm, -3.0), "ambience/alarm_loop.ogg", 4)
