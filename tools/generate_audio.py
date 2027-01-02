"""Generates every sound in assets/audio/ (original to this project, standard library only).

Run from the project folder:  python tools/generate_audio.py
To use your own audio instead, overwrite a .wav and keep its name.
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"


def square(phase):
    return 1.0 if phase % 1.0 < 0.5 else -1.0


def triangle(phase):
    return 4.0 * abs((phase % 1.0) - 0.5) - 1.0


def sine(phase):
    return math.sin(2.0 * math.pi * phase)


def tone(shape, start_hz, end_hz, seconds, volume, decay, attack=0.004):
    """A pitch sweep with a quick fade in and an exponential fade out."""
    n = int(seconds * RATE)
    out, phase = [], 0.0
    for i in range(n):
        t = i / RATE
        phase += (start_hz + (end_hz - start_hz) * i / n) / RATE
        env = min(1.0, t / attack) * math.exp(-decay * t) * min(1.0, (n - i) / 200)
        out.append(shape(phase) * env * volume)
    return out


def noise(seconds, volume, decay, smooth, seed):
    """Filtered noise. smooth 0 = hiss, near 1 = dull thud."""
    rng = random.Random(seed)
    n = int(seconds * RATE)
    out, last = [], 0.0
    for i in range(n):
        last = last * smooth + rng.uniform(-1, 1) * (1.0 - smooth)
        env = min(1.0, i / 60) * math.exp(-decay * i / RATE) * min(1.0, (n - i) / 200)
        out.append(last * env * volume)
    return out


def mix(*parts):
    """parts are (start_seconds, samples)."""
    length = max(int(s * RATE) + len(p) for s, p in parts)
    out = [0.0] * length
    for start, samples in parts:
        offset = int(start * RATE)
        for i, value in enumerate(samples):
            out[offset + i] += value
    return out


def save(name, samples, peak):
    """Writes a mono 16-bit WAV, scaled so the loudest sample is `peak`."""
    scale = peak / max(abs(v) for v in samples)
    data = b"".join(struct.pack("<h", int(v * scale * 32767)) for v in samples)
    with wave.open(str(OUT / (name + ".wav")), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data)


# --- Sound effects ------------------------------------------------------------

def effects():
    save("chop", mix((0, noise(0.16, 1.0, 30, 0.6, 1)), (0, tone(triangle, 190, 90, 0.14, 0.7, 24))), 0.7)
    save("mine", mix((0, noise(0.07, 0.8, 60, 0.1, 2)), (0, tone(square, 1250, 1180, 0.16, 0.25, 26)),
                     (0.01, tone(sine, 2100, 2050, 0.18, 0.3, 20))), 0.55)
    save("eat", mix(*[(k * 0.11, noise(0.07, 1.0, 45, 0.45, 10 + k)) for k in range(3)]), 0.6)
    save("hurt", mix((0, tone(square, 320, 90, 0.22, 0.6, 9)), (0, noise(0.08, 0.6, 40, 0.5, 3))), 0.6)
    save("craft", mix(*[(k * 0.08, tone(triangle, hz, hz, 0.22, 0.6, 11))
                        for k, hz in enumerate([523.25, 659.25, 783.99, 1046.5])]), 0.6)
    save("chime", mix((0, tone(sine, 523.25, 523.25, 0.9, 0.7, 5)), (0, tone(sine, 1318.5, 1318.5, 0.6, 0.25, 9)),
                      (0, tone(sine, 2093.0, 2093.0, 0.3, 0.12, 16))), 0.55)   # a stone that rings
    save("splash", mix((0, noise(0.5, 1.0, 9, 0.72, 21)), (0.05, noise(0.3, 0.5, 14, 0.4, 22)),
                       *[(0.22 + k * 0.09, tone(sine, 300 + k * 90, 560 + k * 140, 0.09, 0.28, 22)) for k in range(4)]), 0.6)   # and bubbles
    save("bite", mix((0, tone(sine, 260, 620, 0.10, 0.8, 16)), (0.09, tone(sine, 320, 820, 0.12, 0.8, 14)), (0, noise(0.12, 0.4, 24, 0.6, 31))), 0.65)   # the float goes under
    save("growl", mix(*[(k * 0.05, tone(square, 96 - k * 3, 78 - k * 2, 0.09, 0.5, 14)) for k in range(9)], (0, noise(0.5, 0.5, 5, 0.85, 51))), 0.5)   # a wolf that means it
    save("boom", mix((0, tone(sine, 95, 30, 1.3, 1.0, 3)), (0, [v * 4 for v in noise(1.8, 1.0, 2.4, 0.97, 54)]), (0, noise(0.1, 0.8, 30, 0.3, 55))), 0.8)   # a star comes down
    save("whistle", mix((0, tone(sine, 1500, 2350, 0.16, 0.7, 5)), (0.18, tone(sine, 2350, 1750, 0.34, 0.7, 6)), (0, noise(0.3, 0.06, 8, 0.2, 52))), 0.5)



def loop(seconds, smooth, seed, swell):
    """Endless noise: the end fades into the beginning. swell 0..1: how much it comes and goes."""
    rng = random.Random(seed)
    n, over = int(seconds * RATE), RATE // 2
    low, out = 0.0, []
    for i in range(n + over):
        low = low * smooth + rng.uniform(-1, 1) * (1.0 - smooth)
        out.append(low)
    for i in range(over):
        t = i / over
        out[i] = out[i] * math.sqrt(t) + out[n + i] * math.sqrt(1.0 - t)
    return [v * (1.0 - swell * (0.5 + 0.5 * math.cos(2 * math.pi * 2 * i / n)) * 0.7) for i, v in enumerate(out[:n])]


def weather():
    rng = random.Random(77)
    drops = [(rng.uniform(0, 5.9), tone(sine, rng.uniform(1400, 3600), rng.uniform(900, 1400), 0.02, rng.uniform(0.02, 0.10), 120)) for _ in range(420)]
    save("rain", mix((0, loop(6.0, 0.35, 71, 0.15)), (0, [v * 2.0 for v in loop(6.0, 0.9, 72, 0.3)]), *drops)[:int(6.0 * RATE)], 0.5)
    save("wind", mix((0, [v * 4.0 for v in loop(8.0, 0.975, 73, 0.8)]), (0, [v * 0.5 for v in loop(8.0, 0.85, 74, 1.0)])), 0.5)
    save("thunder", mix((0, noise(0.12, 1.0, 26, 0.2, 75)), (0.03, noise(0.5, 1.2, 7, 0.9, 76)), (0.1, [v * 5 for v in noise(2.4, 1.0, 1.7, 0.985, 78)]),
                        (0.5, [v * 3 for v in noise(1.8, 1.0, 2.2, 0.98, 79)])), 0.8)


# --- Music --------------------------------------------------------------------

def hz(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def music(name, bpm, chords, melody, arp_step, peak):
    """One bar (4 beats) per chord. Notes that ring past the end wrap to the start,
    so the loop has no click or gap."""
    beat = 60.0 / bpm
    total = int(len(chords) * 4 * beat * RATE)
    out = [0.0] * total

    def add(at_beat, samples):
        offset = int(at_beat * beat * RATE)
        for i, value in enumerate(samples):
            out[(offset + i) % total] += value

    for bar, chord in enumerate(chords):
        start = bar * 4
        add(start, tone(triangle, hz(chord[0] - 12), hz(chord[0] - 12), beat * 4, 0.30, 0.7, 0.05))
        for note in chord:  # soft pad
            add(start, tone(sine, hz(note), hz(note), beat * 4.5, 0.09, 0.35, 0.4))
        steps = int(4 / arp_step)
        for k in range(steps):
            note = chord[[0, 1, 2, 1][k % 4]] + 12
            add(start + k * arp_step, tone(triangle, hz(note), hz(note), beat, 0.13, 6))
    for at_beat, note, length in melody:
        add(at_beat, tone(sine, hz(note), hz(note), length * beat + 0.3, 0.22, 2.2, 0.02))
    save(name, out, peak)


def tracks():
    c, g, am, f = [60, 64, 67], [55, 59, 62], [57, 60, 64], [53, 57, 60]
    dm, em = [50, 53, 57], [52, 55, 59]
    day_melody = [(0, 76, 2), (2, 79, 2), (4, 74, 3), (8, 72, 2), (10, 76, 2), (12, 77, 3),
                  (16, 79, 2), (18, 76, 2), (20, 74, 2), (22, 71, 2), (24, 72, 3), (28, 74, 3)]
    music("music_day", 96, [c, g, am, f, c, g, f, g], day_melody, 0.5, 0.6)
    night_melody = [(2, 76, 3), (10, 72, 3), (14, 74, 2), (18, 69, 4), (26, 71, 4)]
    music("music_night", 72, [am, f, dm, em, am, f, em, em], night_melody, 1.0, 0.55)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    effects()
    weather()
    tracks()
    print("Wrote audio to", OUT)
