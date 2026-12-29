"""Cuts, mixes and evens out the sounds of the game into audio/.

    python3 tools/sounds.py <folder with the raw sounds> [name ...]        needs ffmpeg and numpy

The raw folder holds `sfx/` and `music/` of the repository RealmBlitz (made with Higgsfield for the user's older game) and,
once they are there, `new/` with sounds made with PixelLab. Never take intro_bgm, loading_bgm or battle_bgm from there:
songs of the YouTube Audio Library whose licence nobody has checked. How loud each sound is in the game: data/sounds.json.
"""
import pathlib
import subprocess
import sys

import numpy as np

RATE = 44100
OUT = pathlib.Path(__file__).parent.parent / "audio"
PEAK = 10 ** (-1.5 / 20)
LOUD = 10 ** (-15 / 20)  # the loudest tenth of a second of every effect

# name: layers of (file, from, seconds, speed, gain, when it begins); speed 0.5 is an octave lower and twice as long
BODY = ("sfx/hit", 0, 0.18, 0.6, 0.6, 0)  # the dull part of a blow, on the body
DEEP = ("sfx/boom", 0, 0.45, 1.5, 0.5, 0)
EFFECTS = {
    "tap": [("sfx/click", 0.125, 0.12, 1, 1, 0)],
    "coin": [("sfx/coin", 0, 0.7, 1, 1, 0)],
    "flip": [("sfx/wind", 0.3, 0.2, 1, 1, 0)],
    "blade1": [("sfx/sword1", 0, 0.32, 1, 1, 0), BODY],
    "blade2": [("sfx/sword1", 0.82, 0.18, 1, 1, 0), BODY],
    "blade3": [("sfx/sword2", 0.37, 0.5, 1, 1, 0), BODY],
    "blade4": [("sfx/sword4", 0, 0.26, 1, 1, 0), BODY],
    "heavy1": [("sfx/crit1", 0, 0.5, 1, 1, 0), BODY, DEEP],
    "heavy2": [("sfx/crit2", 0, 0.5, 1, 1, 0), BODY, DEEP],
    "swing1": [("sfx/wind", 0.3, 0.22, 1.5, 1, 0)],
    "swing2": [("sfx/wind", 0.6, 0.24, 1.3, 1, 0)],
    "spear1": [("sfx/arrow", 0, 0.25, 0.75, 0.8, 0), BODY],
    "spear2": [("sfx/sword4", 0, 0.2, 0.8, 0.6, 0), ("sfx/hit", 0.335, 0.25, 0.7, 0.8, 0)],
    "club1": [("sfx/hit", 0, 0.18, 0.5, 1, 0), ("sfx/build", 0, 0.3, 0.9, 0.5, 0)],
    "club2": [("sfx/hit", 0.335, 0.3, 0.55, 1, 0), ("sfx/build", 0, 0.3, 0.75, 0.5, 0)],
    "claw1": [("sfx/sword2", 0.37, 0.16, 0.65, 0.6, 0), ("sfx/hit", 0, 0.18, 0.85, 0.8, 0.02)],
    "claw2": [("sfx/wind", 0.3, 0.12, 1.7, 0.6, 0), ("sfx/hit", 0.335, 0.2, 0.9, 0.8, 0.02)],
    "fist1": [("sfx/hit", 0, 0.18, 0.62, 1, 0)],
    "fist2": [("sfx/hit", 0.335, 0.3, 0.68, 1, 0)],
    "weight": [("sfx/boom", 0, 0.6, 1.25, 1, 0)],
    "magic1": [("sfx/skill", 0.05, 0.45, 1.3, 1, 0)],
    "magic2": [("sfx/hero_cast", 0.05, 0.5, 1.4, 1, 0)],
    "spell1": [("sfx/pet", 0.09, 0.5, 1.5, 0.7, 0), BODY],
    "spell2": [("sfx/skill", 0.05, 0.4, 1.7, 0.7, 0), BODY],
    "chain": [("sfx/forge_hammer", 0, 0.12, 1.9, 0.5, 0), ("sfx/forge_hammer", 0, 0.12, 2.1, 0.5, 0.07), ("sfx/forge_hammer", 0, 0.3, 1.7, 0.7, 0.14)],
    "block": [("sfx/forge_hammer", 0, 0.45, 1.25, 1, 0)],
    "burn": [("sfx/fire", 0.24, 0.4, 1.2, 1, 0)],
    "heal": [("sfx/pet", 0.09, 0.9, 1.35, 1, 0)],
    "thud": [("sfx/build", 0, 0.3, 0.6, 1, 0), ("sfx/hit", 0, 0.18, 0.5, 0.7, 0)],
    "bow1": [("sfx/bow", 0, 0.34, 1, 1, 0)],
    "bow2": [("sfx/bow", 0.4, 0.36, 1, 1, 0)],
    "arrow": [("sfx/arrow", 0, 0.4, 1, 1, 0), ("sfx/hit", 0, 0.18, 0.8, 0.5, 0.01)],
    "stone1": [("sfx/hit", 0, 0.18, 0.7, 1, 0)],
    "stone2": [("sfx/hit", 0.335, 0.3, 0.7, 1, 0)],
    "land": [("sfx/build", 0, 0.35, 0.8, 1, 0)],
    "march": [("sfx/spawn", 0, 0.65, 1, 1, 0)],
    "fall": [("sfx/death", 0.26, 0.7, 1, 1, 0)],
    "fire": [("sfx/fire", 0.24, 1.7, 1, 1, 0)],
    "thunder": [("sfx/boom", 0, 1.7, 1.15, 1, 0)],
    "boom": [("sfx/boom", 0, 1.4, 0.85, 1, 0)],
    "bless": [("sfx/pet", 0.09, 1.5, 1, 1, 0)],
    "raise": [("sfx/summon", 0.2, 1.5, 1, 1, 0)],
    "taken": [("sfx/forge_success", 0, 1.9, 1, 1, 0)],
    "lost": [("sfx/forge_fail", 0, 1.2, 0.85, 1, 0)],
    "horn": [("sfx/hero", 0, 1.8, 1, 1, 0)],
    "bell": [("sfx/forge_hammer", 0, 0.5, 0.42, 1, 0)],
    "gather": [("sfx/wind", 0, 1.8, 0.95, 1, 0)],
    "burst": [("sfx/wind", 0, 0.5, 1.3, 0.7, 0), ("sfx/boom", 0, 1.3, 1, 0.9, 0.04), ("sfx/pet", 0.09, 1.6, 1.2, 0.6, 0.1)],
    "rare": [("sfx/pet", 0.09, 1.0, 1.1, 1, 0)],
    "epic": [("sfx/skill", 0.05, 1.3, 1, 0.7, 0), ("sfx/pet", 0.09, 1.5, 0.9, 0.7, 0.05)],
    "legend": [("sfx/forge_hammer", 0, 0.5, 0.21, 1.0, 0), ("sfx/forge_hammer", 0, 0.5, 0.42, 0.4, 0), ("sfx/boom", 0, 1.6, 0.7, 0.55, 0), ("sfx/pet", 0.09, 1.8, 0.75, 0.6, 0.25)],
}
# the shout of a people that takes a land, made here out of nothing: how many throats, their pitch in Hz, the formants of the first and
# the last sound, seconds, how rough, how breathy, how often they shout
AH, EH, OH, OO = (760, 1250, 2600), (560, 1850, 2550), (480, 880, 2450), (330, 760, 2300)
CRIES = {
    "cry_human": (11, (125, 185), OH, AH, 1.15, 0.12, 0.10, 1),
    "cry_elf": (9, (270, 390), EH, AH, 1.25, 0.03, 0.22, 1),
    "cry_goblin": (10, (190, 320), EH, AH, 0.30, 0.55, 0.25, 3),
    "cry_dark": (8, (62, 98), OO, OH, 1.5, 0.40, 0.45, 1),
}
RISES = {"gather": 1.6}  # seconds until it is full
# name: file, what it measures afterwards (LUFS)
MUSIC = {"hall": ("music/battle_3", -20), "battle1": ("music/battle_1", -20), "battle2": ("music/battle_2", -20), "battle3": ("music/battle_4", -20),
         "win": ("sfx/win", -17), "lose": ("sfx/lose", -18)}


def read(raw: pathlib.Path, name: str) -> pathlib.Path:
    return next(p for p in (raw / (name + end) for end in (".wav", ".ogg", ".mp3")) if p.exists())


def samples(path: pathlib.Path, start: float, seconds: float, speed: float) -> np.ndarray:
    pcm = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-af", f"atrim={start}:{start + seconds},asetrate={RATE * speed},aresample={RATE}",
                          "-ac", "1", "-f", "f32le", "-"], check=True, capture_output=True).stdout
    return np.frombuffer(pcm, np.float32).astype(float)


def write(name: str, args: list, data: bytes | None = None) -> None:
    subprocess.run(["ffmpeg", "-v", "error", "-y", *args, "-map_metadata", "-1", "-c:a", "libvorbis", OUT / (name + ".ogg")], check=True, input=data)


def effect(raw: pathlib.Path, name: str, layers: list) -> None:
    parts = [(samples(read(raw, file), start, seconds, speed) * gain, round(at * RATE)) for file, start, seconds, speed, gain, at in layers]
    x = np.zeros(max(at + len(p) for p, at in parts))
    for p, at in parts:
        tail = min(len(p) // 2, round(0.5 * RATE))
        p[-tail:] *= np.linspace(1, 0, tail) ** 1.5
        x[at:at + len(p)] += p
    finish(name, x)


def finish(name: str, x: np.ndarray) -> None:
    rise = round(RISES.get(name, 0.003) * RATE)
    x[:rise] *= np.linspace(0, 1, rise) ** 1.5
    n = min(len(x), RATE // 10)
    loudest = np.sqrt(np.convolve(x ** 2, np.ones(n) / n, "valid").max())
    x *= LOUD / loudest
    over = np.abs(x) > PEAK * 0.6  # the sharpest peaks are rounded, not cut
    x[over] = np.sign(x[over]) * PEAK * (0.6 + 0.4 * np.tanh((np.abs(x[over]) / PEAK - 0.6) / 0.4))
    write(name, ["-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-q:a", "2"], x.astype(np.float32).tobytes())


def cry(name: str, throats: int, pitch: tuple, first: tuple, last: tuple, seconds: float, rough: float, breath: float, times: int) -> None:
    """A crowd: each throat is a row of pulses with a pitch that jumps up and sinks, through three moving formants"""
    dice = np.random.default_rng(sum(map(ord, name)))
    whole = np.zeros(round((seconds * times * 0.95 + 1.3) * RATE))
    n = round(seconds * RATE)
    k = np.linspace(0, 1, n)
    for time in range(times):
        for _ in range(throats):
            size = dice.uniform(0.92, 1.1)  # of the head: moves the formants
            f0 = dice.uniform(*pitch) * (0.8 + 0.45 * np.minimum(1, k / 0.18) - 0.38 * np.maximum(0, k - 0.35)) * (1 + 0.012 * np.sin(2 * np.pi * dice.uniform(4.5, 6.5) * k * seconds + dice.uniform(0, 6)))
            f0 *= 1 + rough * 0.12 * np.interp(k, np.linspace(0, 1, 60), dice.normal(size=60))
            phase = np.cumsum(f0) / RATE + dice.random()
            pulse = np.exp(-(phase % 1) * 9) - 0.11
            if rough > 0.3:  # a growl: every second pulse is weaker
                pulse *= 1 - rough * (np.floor(phase) % 2)
            x = pulse + breath * dice.normal(size=n)
            out = np.zeros(n)
            blocks = 24
            window = 2 * n // blocks
            fade = np.hanning(window)
            freq = np.fft.rfftfreq(window, 1 / RATE)
            for b in range(2 * blocks // 2 - 1):
                at = b * window // 2
                part = x[at:at + window]
                if len(part) < window:
                    break
                shift = min(1, (at / n) / 0.35)
                gain = 0.02 / (1 + (freq / 3000) ** 2)
                for (a, z), strong, wide in zip(zip(first, last), (1, 0.55, 0.28), (110, 150, 240)):
                    mid = (a + (z - a) * shift) * size
                    gain = gain + strong / (1 + ((freq - mid) / wide) ** 2)
                out[at:at + window] += np.fft.irfft(np.fft.rfft(part * fade) * gain, window)
            out *= np.minimum(1, k / 0.05) * (1 - k) ** 0.7 * dice.uniform(0.6, 1)
            start = round((time * seconds * 0.95 + dice.uniform(0, 0.09)) * RATE)
            whole[start:start + n] += out
    room = dice.normal(size=round(0.7 * RATE)) * np.exp(-np.linspace(0, 7, round(0.7 * RATE)))
    room[0] = 0
    echo = np.convolve(whole, room / np.sqrt((room ** 2).sum()))[:len(whole)]
    tone = np.fft.rfft(whole + 0.35 * echo)
    tone[:round(70 * len(whole) / RATE)] = 0  # nothing that a phone could not play
    finish(name, np.fft.irfft(tone, len(whole)))


def tune(raw: pathlib.Path, name: str, file: str, loud: float) -> None:
    path = read(raw, file)
    told = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True).stderr
    now = float(told.split("Integrated loudness:")[1].split("I:")[1].split("LUFS")[0])
    write(name, ["-i", path, "-vn", "-af", f"volume={loud - now}dB", "-q:a", "1"])


if __name__ == "__main__":
    source = pathlib.Path(sys.argv[1])
    OUT.mkdir(exist_ok=True)
    for key, value in EFFECTS.items():
        if len(sys.argv) < 3 or key in sys.argv[2:]:
            effect(source, key, value)
    for key, value in CRIES.items():
        if len(sys.argv) < 3 or key in sys.argv[2:]:
            cry(key, *value)
    for key, value in MUSIC.items():
        if len(sys.argv) < 3 or key in sys.argv[2:]:
            tune(source, key, *value)
