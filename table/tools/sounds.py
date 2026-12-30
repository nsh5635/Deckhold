"""Cuts, mixes and evens out the sounds of the game into audio/.

    python3 tools/sounds.py <folder with the raw sounds> [name ...]        needs ffmpeg and numpy

The raw folder holds `sfx/` and `music/` of the repository RealmBlitz (made with Higgsfield for the user's older game) and
`new/` with the two songs of the lobby, made with PixelLab. Never take intro_bgm, loading_bgm or battle_bgm from there:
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

# notes in Hz; nothing here may ring high and thin like a chime: the user wants it grand, or short and heavy
B1, D2, F2, F2S, G2, A2, B2 = 61.7, 73.4, 87.3, 92.5, 98.0, 110.0, 123.5
C3, D3, F3, F3S, G3, A3, B3, D4, F4S = 130.8, 146.8, 174.6, 185.0, 196.0, 220.0, 246.9, 293.7, 370.0

# name: layers of (file, from, seconds, speed, gain, when it begins); speed 0.5 is an octave lower and twice as long.
# In place of a file a sound made here (MAKERS): then (maker, Hz or several, seconds, how hard or bright 0 to 1, gain, when it begins)
BODY = ("sfx/hit", 0, 0.18, 0.6, 0.6, 0)  # the dull part of a blow, on the body
DEEP = ("sfx/boom", 0, 0.45, 1.5, 0.5, 0)
EFFECTS = {
    "tap": [("sfx/click", 0.125, 0.12, 0.55, 0.5, 0), ("drum", 175, 0.14, 0.4, 1, 0)],
    "coin": [("drum", 160, 0.2, 0.5, 1, 0), ("sfx/hit", 0, 0.18, 0.55, 0.6, 0), ("drum", 130, 0.26, 0.5, 0.8, 0.085)],
    "flip": [("sfx/wind", 0.3, 0.2, 1, 1, 0)],
    "rip": [("rip", 6000, 1.0, 0.5, 1, 0)],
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
    "spell1": [("sfx/hero_cast", 0.05, 0.4, 1.5, 0.7, 0), BODY],
    "spell2": [("sfx/skill", 0.05, 0.4, 1.7, 0.7, 0), BODY],
    "chain": [("sfx/crit1", 0, 0.1, 1.2, 0.8, 0), ("sfx/crit2", 0, 0.1, 1.1, 0.8, 0.07), ("sfx/crit1", 0, 0.3, 0.9, 1, 0.14), ("sfx/boom", 0, 0.4, 1.6, 0.6, 0.14)],
    "block": [("sfx/hit", 0, 0.18, 0.55, 1, 0), ("sfx/build", 0, 0.3, 0.8, 0.8, 0), ("drum", 95, 0.3, 0.7, 0.8, 0)],
    "burn": [("sfx/fire", 0.24, 0.4, 1.2, 1, 0)],
    "heal": [("choir", (D3, A3), 0.75, 0.2, 1, 0), ("drum", 75, 0.35, 0.2, 0.7, 0)],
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
    "bless": [("drum", 62, 0.8, 0.4, 1, 0), ("choir", (D3, A3, D4), 1.5, 0.5, 1, 0.03), ("horns", (D2, A2), 1.4, 0.3, 0.6, 0.05)],
    "raise": [("sfx/summon", 0.2, 1.5, 1, 1, 0)],
    "taken": [("drum", 62, 0.7, 0.8, 1, 0), ("horns", (D2, A2, D3), 0.42, 0.6, 0.8, 0), ("drum", 55, 1.1, 1, 1.3, 0.36), ("horns", (G2, D3, G3, B3), 1.45, 0.9, 1.1, 0.36), ("choir", (G3, D4), 1.4, 0.8, 0.6, 0.38)],
    "lost": [("drum", 58, 0.6, 0.6, 1, 0), ("horns", (F2, C3), 0.45, 0.4, 0.9, 0), ("drum", 46, 1.0, 0.6, 1.2, 0.4), ("horns", (D2 / 2, D2, A2), 1.1, 0.35, 1.1, 0.4)],
    "horn": [("sfx/hero", 0, 1.8, 1, 1, 0)],
    "bell": [("drum", 56, 0.95, 1, 1, 0), ("sfx/boom", 0, 0.8, 1, 0.5, 0)],
    "gather": [("sfx/wind", 0, 1.8, 0.95, 1, 0)],
    "burst": [("sfx/wind", 0, 0.5, 1.3, 0.5, 0), ("drum", 50, 1.2, 1, 1.4, 0.05), ("sfx/boom", 0, 1.3, 1, 0.8, 0.05), ("horns", (D2, A2, D3), 1.4, 0.7, 0.8, 0.07)],
    "rare": [("drum", 60, 0.9, 0.9, 1.2, 0), ("horns", (D2, A2, D3), 1.2, 0.6, 1, 0.02)],
    "epic": [("drum", 66, 0.5, 0.8, 0.9, 0), ("drum", 66, 0.5, 0.8, 1, 0.17), ("drum", 50, 1.3, 1, 1.4, 0.34), ("horns", (D2, A2, D3), 0.4, 0.6, 0.8, 0), ("horns", (B1, F2S, B2, D3), 1.7, 0.9, 1.1, 0.34), ("choir", (B2, F3S, B3), 1.7, 0.7, 0.8, 0.36)],
    "legend": [("drum", 70, 0.4, 0.8, 0.6, 0), ("drum", 70, 0.4, 0.8, 0.75, 0.13), ("drum", 70, 0.4, 0.8, 0.9, 0.26), ("horns", (B1, F2S, B2, D3), 0.62, 0.7, 0.9, 0), ("drum", 56, 0.8, 1, 1.1, 0.5), ("horns", (G2 / 2, G2, B2, D3), 0.68, 0.85, 1, 0.5), ("choir", (B2, D3, G3), 0.7, 0.7, 0.6, 0.5), ("drum", 44, 1.8, 1, 1.7, 1.1), ("sfx/boom", 0, 1.6, 0.7, 0.8, 1.1), ("horns", (D2, A2, D3, F3S, A3), 2.3, 1, 1.3, 1.1), ("choir", (D3, A3, D4, F4S), 2.3, 1, 1.1, 1.12)],
}
EFFECTS |= {  # what the castle of each people shoots, about once a second
    "shot_human": [("sfx/bow", 0, 0.34, 0.6, 1, 0), ("drum", 80, 0.3, 0.6, 0.8, 0), ("sfx/arrow", 0, 0.4, 0.7, 0.6, 0.1)],
    "shot_elf": [("sfx/bow", 0.4, 0.36, 1.15, 0.7, 0), ("rush", (500, 2600), 0.5, 0.5, 1, 0.03), ("choir", (A3, D4), 0.5, 0.4, 0.35, 0.03)],
    "shot_goblin": [("sfx/fire", 0.24, 0.7, 0.95, 1, 0), ("rush", (900, 250), 0.6, 0.9, 0.9, 0), ("sfx/boom", 0, 0.7, 1.3, 0.9, 0)],
    "shot_dark": [("rush", (180, 700), 0.35, 0.6, 0.5, 0), ("growl", 58, 0.75, 0.7, 1, 0), ("sfx/skill", 0.05, 0.6, 0.8, 0.8, 0.05), ("drum", 48, 0.5, 0.4, 0.8, 0.05)],
}
EFFECTS |= {
    "bond": [("drum", 58, 0.7, 0.9, 1, 0), ("horns", (D2, A2, D3), 0.9, 0.7, 0.9, 0.02), ("choir", (A2, D3), 0.9, 0.8, 0.6, 0.02)],  # a people stands together
    "hint": [("drum", 150, 0.22, 0.4, 0.8, 0), ("drum", 150, 0.3, 0.4, 1, 0.16)],  # like a heart: this card now
    "focus": [("rush", (700, 160), 0.45, 0.8, 0.5, 0), ("drum", 46, 0.7, 0.6, 1.2, 0.04), ("sfx/boom", 0, 0.7, 0.9, 0.6, 0.04)],
    "medal": [("drum", 64, 0.5, 0.8, 0.9, 0), ("horns", (D2, A2, D3), 0.3, 0.7, 0.8, 0), ("drum", 52, 1.1, 1, 1.2, 0.26), ("horns", (D2, A2, D3, F3S), 1.3, 0.9, 1.1, 0.26)],
    "castle": [("sfx/build", 0, 0.35, 0.55, 0.8, 0), ("drum", 52, 0.9, 0.9, 1.2, 0.03), ("horns", (D2, A2), 0.9, 0.4, 0.7, 0.05)],
}
# how much of a great hall is heard around it
HALL = {"bond": 0.3, "medal": 0.3, "castle": 0.3, "bless": 0.35, "taken": 0.3, "lost": 0.3, "bell": 0.25, "burst": 0.3, "rare": 0.3, "epic": 0.35, "legend": 0.4}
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
MUSIC = {"hall1": ("new/hall1", -20), "hall2": ("new/hall2", -20), "battle1": ("music/battle_1", -20), "battle2": ("music/battle_2", -20), "battle3": ("music/battle_4", -20),
         "win": ("sfx/win", -17), "lose": ("sfx/lose", -18)}


def read(raw: pathlib.Path, name: str) -> pathlib.Path:
    return next(p for p in (raw / (name + end) for end in (".wav", ".ogg", ".mp3")) if p.exists())


def samples(path: pathlib.Path, start: float, seconds: float, speed: float) -> np.ndarray:
    pcm = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-af", f"atrim={start}:{start + seconds},asetrate={RATE * speed},aresample={RATE}",
                          "-ac", "1", "-f", "f32le", "-"], check=True, capture_output=True).stdout
    return np.frombuffer(pcm, np.float32).astype(float)


def _band(x: np.ndarray, low: float, high: float) -> np.ndarray:
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    return np.fft.irfft(np.fft.rfft(x) / np.sqrt((1 + (low / np.maximum(f, 1)) ** 4) * (1 + (f / high) ** 4)), len(x))


def _even(x: np.ndarray) -> np.ndarray:
    return x * 0.5 / np.abs(x).max()


def drum(hz: float, seconds: float, hard: float) -> np.ndarray:
    """A great skin drum: the pitch falls after the stroke; overtones and the slap make it heard on a phone too"""
    t = np.arange(round(seconds * RATE)) / RATE
    dice = np.random.default_rng(round(hz))
    x = np.zeros(len(t))
    for ratio, strong, fast in ((1, 1, 3.2), (1.59, 0.55, 5), (2.14, 0.4, 7), (2.65, 0.28, 9), (3.5, 0.15, 13)):
        phase = 2 * np.pi * hz * ratio * (t + 0.022 * (1 - np.exp(-t / 0.035)))
        x += strong * np.sin(phase) * np.exp(-t * fast / max(seconds, 0.3))
    x = np.tanh(3 * x)
    x = x - 0.6 * _band(x, 1, 130)  # a phone cannot play the deepest part, so it must not carry the weight alone
    x += hard * 1.1 * _band(dice.normal(size=len(t)), 150, 1100) * np.exp(-t / 0.03) * 2
    return _even(x)


def _voices(notes: tuple, seconds: float, many: int, tone, wave: float) -> np.ndarray:
    """Several players or singers on each note, each a little off; tone(harmonics in Hz, their number, time 0 to 1) gives how strong each one is"""
    n = round(seconds * RATE)
    t = np.arange(n) / RATE
    dice = np.random.default_rng(round(sum(notes)))
    x = np.zeros(n)
    for note in notes:
        for _ in range(many):
            f0 = note * 2 ** (dice.normal(0, 7) / 1200)
            sway = 1 + wave * np.sin(2 * np.pi * dice.uniform(4.6, 5.8) * t + dice.uniform(0, 6)) * np.minimum(1, t / 0.4)
            phase = 2 * np.pi * np.cumsum(f0 * sway) / RATE
            late = dice.uniform(0, 0.025)
            for h in range(1, int(3400 / note) + 1):
                x += tone(f0 * h, h, np.maximum(0, t - late)) * np.sin(h * phase + dice.uniform(0, 6))
    return x


def horns(notes: tuple, seconds: float, bright: float) -> np.ndarray:
    """Low brass: the louder it gets, the more overtones it has"""
    def tone(hz: float, h: int, t: np.ndarray) -> np.ndarray:
        blow = np.minimum(1, t / 0.07) * (0.72 + 0.28 * np.exp(-t / 0.18)) * np.clip((seconds - t) / (0.45 * seconds), 0, 1)
        edge = 250 + 1300 * bright * blow
        return blow * h ** -0.55 * np.exp(-hz / edge)
    return _even(np.tanh(1.2 * _even(_voices(notes, seconds, 3, tone, 0.002)) * 2))


def choir(notes: tuple, seconds: float, wide: float) -> np.ndarray:
    """A low choir on OO (0) to AH (1)"""
    vowel = [(a + (b - a) * wide, c, w) for a, b, c, w in ((330, 720, 1, 110), (760, 1150, 0.5, 140), (2300, 2600, 0.07, 250))]

    def tone(hz: float, h: int, t: np.ndarray) -> np.ndarray:
        swell = np.minimum(1, t / min(0.22, seconds * 0.25)) * np.clip((seconds - t) / (0.5 * seconds), 0, 1)
        return swell * h ** -0.5 * (0.04 + sum(c / (1 + ((hz - mid) / w) ** 2) for mid, c, w in vowel))
    return _even(_voices(notes, seconds, 5, tone, 0.006))


def rush(hz: tuple, seconds: float, hard: float) -> np.ndarray:
    """Air that something tears through: noise around a pitch that moves"""
    n = round(seconds * RATE)
    size = 2048
    noise = np.random.default_rng(round(sum(hz))).normal(size=n + size)
    fade = np.hanning(size)
    f = np.fft.rfftfreq(size, 1 / RATE)
    x = np.zeros(n + size)
    for at in range(0, n, size // 4):
        mid = hz[0] * (hz[1] / hz[0]) ** (at / n)
        x[at:at + size] += np.fft.irfft(np.fft.rfft(noise[at:at + size] * fade) / (1 + ((f - mid) / (mid * 0.45)) ** 2), size) * fade
    k = np.linspace(0, 1, n)
    return _even(x[:n] * np.minimum(1, k / (0.3 - 0.25 * hard)) * (1 - k) ** 1.5)


def rip(high: float, seconds: float, hard: float) -> np.ndarray:
    """Foil and paper torn by fits and starts: thousands of small cracks over a hiss, no sound file is needed"""
    n = round(seconds * RATE)
    dice = np.random.default_rng(round(high))
    t = np.linspace(0, 1, n)
    pull = (0.35 + 0.65 * np.maximum(0, np.sin(2 * np.pi * (3 * t - 0.12))) ** 0.7) * np.minimum(1, t / 0.03) * np.minimum(1, (1 - t) / 0.05)
    cracks = np.zeros(n)
    at = np.flatnonzero(dice.uniform(size=n) < 1500 / RATE * pull)
    cracks[at] = dice.normal(size=len(at)) * dice.uniform(0.3, 1, len(at)) ** 3
    small = dice.normal(size=round(0.004 * RATE)) * np.exp(-np.linspace(0, 6, round(0.004 * RATE)))
    big = dice.normal(size=round(0.02 * RATE)) * np.exp(-np.linspace(0, 7, round(0.02 * RATE)))
    rough = np.convolve(cracks, small)[:n] + hard * np.convolve(cracks, big)[:n]
    return _even(_band(rough, 300, high)) + 0.12 * _even(_band(dice.normal(size=n), 1500, high)) * pull


def growl(hz: float, seconds: float, hard: float) -> np.ndarray:
    """Dark magic: low, torn waves that beat against each other and sink"""
    n = round(seconds * RATE)
    k = np.linspace(0, 1, n)
    x = np.zeros(n)
    for off in (1, 1.03, 1.498, 2.05):
        phase = np.cumsum(hz * off * (1.5 - 0.6 * k)) / RATE
        x += 2 * (phase % 1) - 1
    x = _band(np.tanh((1 + 2 * hard) * x / 2), 60, 700) * (1 + 0.5 * np.sin(2 * np.pi * 23 * k * seconds))
    return _even(x * np.minimum(1, k / 0.06) * (1 - k) ** 1.3)


MAKERS = {"drum": drum, "horns": horns, "choir": choir, "rush": rush, "growl": growl, "rip": rip}


def hall(x: np.ndarray, wet: float) -> np.ndarray:
    n = round(1.1 * RATE)
    room = _band(np.random.default_rng(7).normal(size=n), 120, 1800) * np.exp(-np.linspace(0, 6.5, n)) * np.minimum(1, np.arange(n) / 700)
    size = len(x) + n
    echo = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(room / np.sqrt((room ** 2).sum()), size), size)
    return np.pad(x, (0, n)) + wet * echo


def write(name: str, args: list, data: bytes | None = None) -> None:
    subprocess.run(["ffmpeg", "-v", "error", "-y", *args, "-map_metadata", "-1", "-c:a", "libvorbis", OUT / (name + ".ogg")], check=True, input=data)


def effect(raw: pathlib.Path, name: str, layers: list) -> None:
    parts = [((MAKERS[file](start, seconds, speed) if file in MAKERS else samples(read(raw, file), start, seconds, speed).copy()) * gain, round(at * RATE)) for file, start, seconds, speed, gain, at in layers]
    x = np.zeros(max(at + len(p) for p, at in parts))
    for p, at in parts:
        tail = min(len(p) // 2, round(0.5 * RATE))
        p[-tail:] *= np.linspace(1, 0, tail) ** 1.5
        x[at:at + len(p)] += p
    finish(name, hall(x, HALL[name]) if name in HALL else x)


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


# music that runs in a circle: it plays to the second time (s), then on from the first, which is `back` in data/sounds.json
CIRCLES = {"hall1": (7.57, 82.408), "hall2": (20.108, 85.647)}


def circle(path: pathlib.Path, back: float, end: float, change: float) -> bytes:
    """The last two seconds go over softly into what comes before `back`, so that the jump is not heard"""
    pcm = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-af", f"volume={change}dB", "-ac", "2", "-ar", str(RATE), "-f", "f32le", "-"], check=True, capture_output=True).stdout
    x = np.frombuffer(pcm, np.float32).reshape(-1, 2).copy()
    a, b, n = round(back * RATE), round(end * RATE), 2 * RATE
    k = np.linspace(0, np.pi / 2, n)[:, None]
    x[b - n:b] = x[b - n:b] * np.cos(k) + x[a - n:a] * np.sin(k)
    return x[:b].astype(np.float32).tobytes()


def tune(raw: pathlib.Path, name: str, file: str, loud: float) -> None:
    path = read(raw, file)
    told = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True).stderr
    now = float(told.split("Integrated loudness:")[1].split("I:")[1].split("LUFS")[0])
    if name in CIRCLES:
        write(name, ["-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-q:a", "1"], circle(path, *CIRCLES[name], loud - now))
        return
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
