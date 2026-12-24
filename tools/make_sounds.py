#!/usr/bin/env python3
"""Synthétise tous les sons du jeu dans assets/sounds (aucune dépendance).

Usage : python3 tools/make_sounds.py
"""
import math
import random
import struct
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"
TAU = math.tau


def silence(seconds):
    return [0.0] * int(seconds * RATE)


def add(track, at, sound, gain=1.0):
    """Mélange un son ; ce qui dépasse revient au début, donc une boucle reste continue."""
    start = int(at * RATE)
    for i, v in enumerate(sound):
        track[(start + i) % len(track)] += v * gain


def tone(freq, seconds, decay=6.0, attack=0.005, slide=0.0, partials=((1, 1.0),)):
    out, phase = [], 0.0
    for i in range(int(seconds * RATE)):
        t = i / RATE
        phase += TAU * (freq + slide * t) / RATE
        env = min(t / attack, 1.0) * math.exp(-decay * t) * min((seconds - t) / 0.01, 1.0)
        out.append(env * sum(a * math.sin(phase * k) for k, a in partials))
    return out


def noise(seconds, cutoff, decay=0.0, attack=0.002):
    """Bruit filtré passe-bas."""
    k = 1 - math.exp(-TAU * cutoff / RATE)
    out, low = [], 0.0
    for i in range(int(seconds * RATE)):
        t = i / RATE
        low += k * (random.uniform(-1, 1) - low)
        out.append(low * min(t / attack, 1.0) * math.exp(-decay * t) * min((seconds - t) / 0.01, 1.0))
    return out


def mix(seconds, *layers):
    track = silence(seconds)
    for at, sound, gain in layers:
        add(track, at, sound, gain)
    return track


def melody(seconds, notes, decay=3.0):
    bell = ((1, 1.0), (2, 0.3), (3, 0.1))
    return mix(seconds, *((at, tone(f, 1.4, decay, partials=bell), 1.0) for at, f in notes))


def wind(seconds, cutoff, gusts):
    fade = 1.5
    raw = noise(seconds + fade, cutoff)
    n, f = int(seconds * RATE), int(fade * RATE)
    for i in range(f):  # fondu de la fin vers le début
        a = i / f
        raw[i] = raw[i] * math.sqrt(a) + raw[n + i] * math.sqrt(1 - a)
    return [raw[i] * (0.65 + 0.35 * math.sin(TAU * gusts * i / n)) for i in range(n)]


def day():
    track = wind(16, 380, 2)
    track = [v * 0.9 for v in track]
    for _ in range(9):
        at, base = random.uniform(0, 16), random.uniform(2100, 3400)
        for n in range(random.randint(2, 5)):
            chirp = tone(base * random.uniform(0.95, 1.08), 0.09, 18, 0.01, random.uniform(-6000, 5000))
            add(track, at + n * 0.13, chirp, random.uniform(0.04, 0.1))
    return track


def night():
    track = [v * 0.8 for v in wind(16, 220, 1)]
    for freq, period, gain in ((3900, 0.8, 0.035), (4300, 1.0, 0.025)):
        for n in range(int(16 / period)):
            for pulse in range(3):
                add(track, n * period + pulse * 0.055, tone(freq, 0.045, 10, 0.012), gain)
    for at in (3.1, 11.4):  # créature lointaine
        add(track, at, tone(330, 1.2, 1.8, 0.25, -70), 0.07)
    return track


def storm():
    rain = wind(16, 5200, 1)
    gale = wind(16, 420, 3)
    return [0.35 * r + 1.6 * g for r, g in zip(rain, gale)]


def music():
    beat, track = 1.0, silence(32)
    chords = ((110.0, 261.63, 329.63, 493.88), (87.31, 261.63, 329.63, 440.0),
              (130.81, 246.94, 329.63, 392.0), (98.0, 246.94, 293.66, 440.0))
    for c, chord in enumerate(chords):
        for freq in chord:
            length = 10
            pad = []
            for i in range(length * RATE):
                t = i / RATE
                env = min(t / 2.5, 1.0, (length - t) / 2.5)
                pad.append(env * (math.sin(TAU * freq * t) + 0.5 * math.sin(TAU * freq * 1.003 * t)))
            add(track, c * 8, pad, 0.16)
    scale = (440.0, 523.25, 587.33, 659.25, 783.99, 880.0)
    for n in range(32):
        if random.random() < 0.42:
            pluck = tone(random.choice(scale), 2.2, 2.2, 0.01, partials=((1, 1.0), (2, 0.2)))
            add(track, n * beat, pluck, 0.16)
            add(track, n * beat + 0.375, pluck, 0.05)
    return track


def save(name, samples, peak, loop=False):
    top = max(abs(v) for v in samples)
    data = b"".join(struct.pack("<h", int(v / top * peak * 32767)) for v in samples)
    chunks = b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, RATE, RATE * 2, 2, 16)
    if loop:  # Godot lit les points de boucle dans le bloc « smpl »
        chunks += b"smpl" + struct.pack("<IIIIIIIIII", 60, 0, 0, 0, 60, 0, 0, 0, 1, 0)
        chunks += struct.pack("<IIIIII", 0, 0, 0, len(samples) - 1, 0, 0)
    chunks += b"data" + struct.pack("<I", len(data)) + data
    (OUT / f"{name}.wav").write_bytes(b"RIFF" + struct.pack("<I", 4 + len(chunks)) + b"WAVE" + chunks)


def main():
    random.seed(4)
    OUT.mkdir(parents=True, exist_ok=True)
    metal = ((1, 1.0), (2.76, 0.6), (5.4, 0.3))
    save("chop", mix(0.22, (0, noise(0.12, 1800, 38), 1.6), (0, tone(170, 0.2, 28, slide=-250), 0.8)), 0.55)
    save("mine", mix(0.3, (0, tone(1150, 0.28, 24, 0.001, partials=metal), 0.5), (0, noise(0.06, 5000, 60), 0.8)), 0.4)
    save("pick", mix(0.24, (0, noise(0.1, 3500, 25, 0.02), 1.0), (0.1, noise(0.12, 4500, 25, 0.02), 0.8)), 0.25)
    save("hammer", mix(0.2, (0, noise(0.05, 2600, 60), 1.4), (0, tone(420, 0.16, 40, 0.001), 0.7)), 0.45)
    save("deposit", mix(0.25, (0, tone(140, 0.22, 20, slide=-160), 1.0), (0, noise(0.08, 900, 35), 1.2)), 0.45)
    save("eat", mix(0.4, (0, noise(0.09, 2200, 30), 1.0), (0.17, noise(0.09, 1900, 30), 0.8)), 0.3)
    save("click", tone(900, 0.05, 70, 0.001), 0.25)
    save("mark", mix(0.16, (0, tone(620, 0.08, 35), 0.8), (0.06, tone(830, 0.1, 35), 0.8)), 0.3)
    save("place", mix(0.3, (0, tone(200, 0.25, 16, slide=-200), 1.0), (0, noise(0.1, 1400, 30), 1.2)), 0.5)
    save("error", mix(0.3, (0, tone(220, 0.12, 12), 1.0), (0.13, tone(175, 0.15, 12), 1.0)), 0.35)
    save("built", melody(1.6, ((0, 523.25), (0.12, 659.25), (0.24, 783.99))), 0.45)
    save("dawn", melody(2.2, ((0, 392.0), (0.25, 523.25), (0.5, 659.25), (0.75, 783.99)), 2.2), 0.35)
    save("night", melody(2.2, ((0, 440.0), (0.35, 349.23), (0.7, 261.63)), 2.0), 0.35)
    save("death", melody(2.6, ((0, 261.63), (0.45, 233.08), (0.9, 174.61)), 1.6), 0.5)
    save("victory", melody(2.8, ((0, 523.25), (0.18, 659.25), (0.36, 783.99), (0.6, 1046.5), (0.6, 659.25)), 1.8), 0.5)
    save("defeat", melody(3.0, ((0, 220.0), (0.5, 207.65), (1.0, 174.61), (1.5, 146.83)), 1.4), 0.5)
    save("ambience_day", day(), 0.5, loop=True)
    save("ambience_night", night(), 0.45, loop=True)
    save("music", music(), 0.5, loop=True)
    save("launch", mix(5, (0, noise(5, 260, 0.35, 1.2), 1.0), (0, tone(48, 5, 0.4, 1.0, 16), 0.12)), 0.7)
    save("ambience_storm", storm(), 0.5, loop=True)
    save("thunder", mix(3.2, (0, noise(0.25, 2500, 14), 0.8), (0.05, noise(3, 170, 1.3, 0.05), 4.0),
                        (0.7, noise(2.2, 120, 1.6, 0.2), 3.0)), 0.6)
    save("alarm", mix(1.3, *((n * 0.42, tone(f, 0.36, 4, 0.02, partials=((1, 1.0), (3, 0.2))), 1.0)
                             for n, f in enumerate((587.33, 440.0, 587.33)))), 0.4)
    save("collapse", mix(1.2, (0, noise(1.1, 700, 4), 2.0), (0.05, tone(110, 0.6, 7, slide=-90), 0.8),
                         (0.25, noise(0.5, 1800, 9), 1.0)), 0.6)
    save("pod", mix(1.8, (0, tone(1500, 0.9, 0.6, 0.1, -1250), 0.25), (0, noise(0.95, 1500, 0.2, 0.7), 0.7),
                    (0.9, noise(0.8, 420, 5), 3.0), (0.9, tone(80, 0.6, 6, slide=-50), 0.9)), 0.55)
    save("research", mix(0.5, *((n * 0.11, tone(f, 0.12, 30, 0.01, slide=900), 1.0)
                                for n, f in enumerate((520, 680, 600)))), 0.18)
    save("discovery", melody(2.4, ((0, 587.33), (0.14, 739.99), (0.28, 880.0), (0.42, 1174.66), (0.42, 739.99))), 0.45)


if __name__ == "__main__":
    main()
