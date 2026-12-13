#!/usr/bin/env python3
"""Deterministic original audio for Vector Valley Phase 10.

Every sample is synthesised from sine/triangle/noise oscillators with a fixed
LCG seed -- no third-party or copyrighted material is used. Output is 16-bit
mono PCM WAV at 11025 Hz (small enough for the Web build, retro character).

Usage (from the repo root):
    python assets/audio/generate_audio.py

The script is idempotent: running it again produces byte-identical files.
"""

from __future__ import annotations

import math
import os
import struct
import wave

SR = 11025
TAU = math.pi * 2.0
OUT_DIR = os.path.dirname(os.path.abspath(__file__))


class Lcg:
    """Deterministic noise source (numerical recipes LCG)."""

    def __init__(self, seed: int) -> None:
        self.state = seed & 0xFFFFFFFF

    def next(self) -> float:
        self.state = (1664525 * self.state + 1013904223) & 0xFFFFFFFF
        return self.state / 0xFFFFFFFF * 2.0 - 1.0


def buffer(seconds: float) -> list[float]:
    return [0.0] * int(round(seconds * SR))


def add_tone(
    buf: list[float],
    start: float,
    dur: float,
    freq: float,
    amp: float,
    wave_shape: str = "sine",
    attack: float = 0.01,
    release: float = 0.05,
    end_freq: float | None = None,
    detune: float = 0.0,
) -> None:
    i0 = int(start * SR)
    n = int(dur * SR)
    if n <= 0:
        return
    phase = 0.0
    for i in range(n):
        idx = i0 + i
        if idx >= len(buf):
            break
        t = i / SR
        if end_freq is not None:
            f = freq + (end_freq - freq) * (i / n)
        else:
            f = freq
        f *= 1.0 + detune
        phase += TAU * f / SR
        if wave_shape == "sine":
            s = math.sin(phase)
        elif wave_shape == "triangle":
            s = 2.0 / math.pi * math.asin(math.sin(phase))
        elif wave_shape == "square":
            s = 1.0 if math.sin(phase) >= 0.0 else -1.0
        else:  # soft saw
            s = 2.0 * ((phase / TAU) % 1.0) - 1.0
            s = 0.5 * s + 0.5 * math.sin(phase)
        env = 1.0
        if t < attack and attack > 0:
            env = t / attack
        if t > dur - release and release > 0:
            env = min(env, max(0.0, (dur - t) / release))
        buf[idx] += s * amp * env


def add_noise(
    buf: list[float],
    start: float,
    dur: float,
    amp: float,
    rng: Lcg,
    attack: float = 0.02,
    release: float = 0.08,
    lowpass: float = 0.25,
) -> None:
    i0 = int(start * SR)
    n = int(dur * SR)
    prev = 0.0
    for i in range(n):
        idx = i0 + i
        if idx >= len(buf):
            break
        t = i / SR
        raw = rng.next()
        prev += (raw - prev) * lowpass
        env = 1.0
        if t < attack:
            env = t / attack
        if t > dur - release:
            env = min(env, max(0.0, (dur - t) / release))
        buf[idx] += prev * amp * env


def add_bell(
    buf: list[float],
    start: float,
    dur: float,
    freq: float,
    amp: float,
    partials: tuple[tuple[float, float], ...] = ((1.0, 1.0), (2.0, 0.45), (3.01, 0.22), (4.2, 0.12)),
) -> None:
    for mult, gain in partials:
        add_tone(buf, start, dur * (1.0 - 0.08 * mult), freq * mult, amp * gain,
                 "sine", attack=0.004, release=dur * 0.5)


def write_wav(name: str, buf: list[float], peak: float = 0.85) -> None:
    top = max(1e-9, max(abs(s) for s in buf))
    scale = peak / top
    frames = bytearray()
    for s in buf:
        v = int(max(-1.0, min(1.0, s * scale)) * 32767)
        frames += struct.pack("<h", v)
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "wb") as fh:
        fh.setnchannels(1)
        fh.setsampwidth(2)
        fh.setframerate(SR)
        fh.writeframes(bytes(frames))
    print(f"{name}: {len(buf) / SR:.2f}s, {os.path.getsize(path)} bytes")


# ---------------------------------------------------------------- BGM tracks

def bgm_field_kampung() -> list[float]:
    """16 s gentle village loop: Cmaj7 -> Am7 -> Fmaj7 -> G, 76 BPM."""
    dur = 16.0
    buf = buffer(dur)
    beat = 60.0 / 76.0
    chords = [
        (0.0, (261.63, 329.63, 392.00, 493.88)),   # Cmaj7
        (4.0, (220.00, 261.63, 329.63, 392.00)),   # Am7
        (8.0, (174.61, 220.00, 261.63, 329.63)),   # Fmaj7
        (12.0, (196.00, 246.94, 293.66, 392.00)),  # G
    ]
    for start, notes in chords:
        for k, f in enumerate(notes):
            add_tone(buf, start, 4.0, f, 0.055, "triangle", attack=0.35, release=1.1, detune=k * 0.002)
    melody = [523.25, 659.25, 783.99, 659.25, 587.33, 493.88, 440.00, 523.25,
              698.46, 587.33, 523.25, 440.00, 392.00, 523.25, 587.33, 659.25]
    for i, f in enumerate(melody):
        add_tone(buf, i * 1.0, 0.9, f, 0.06, "sine", attack=0.01, release=0.5)
    # soft bass pulse on beats 1 and 3
    for bar in range(4):
        for b in (0, 2):
            add_tone(buf, bar * 4.0 + b * beat, 0.8, chords[bar][1][0] / 2.0, 0.09,
                     "triangle", attack=0.01, release=0.4)
    return buf


def bgm_battle_hutan() -> list[float]:
    """12 s battle loop: D minor ostinato with drums, 138 BPM."""
    dur = 12.0
    buf = buffer(dur)
    step = 60.0 / 138.0 / 2.0  # eighth notes
    riff = [146.83, 174.61, 220.00, 174.61, 146.83, 220.00, 261.63, 220.00]
    for i in range(int(dur / step)):
        f = riff[i % len(riff)]
        accent = 1.0 if i % 4 == 0 else 0.6
        add_tone(buf, i * step, step * 0.92, f, 0.075 * accent, "soft_saw",
                 attack=0.004, release=step * 0.6)
        add_tone(buf, i * step, step * 0.5, f * 2.0, 0.03 * accent, "square",
                 attack=0.002, release=step * 0.3)
        if i % 4 == 0:
            add_tone(buf, i * step, 0.18, 65.41, 0.16, "sine", attack=0.002, release=0.15)
        if i % 4 == 2:
            add_noise(buf, i * step, 0.12, 0.12, Lcg(1000 + i), attack=0.001,
                      release=0.1, lowpass=0.5)
    for bar in range(6):
        add_noise(buf, bar * 2.0, 0.05, 0.05, Lcg(77 + bar), attack=0.001,
                  release=0.04, lowpass=0.8)
    return buf


def bgm_cinematic_east() -> list[float]:
    """14 s sparse crystal theme over a low pad."""
    dur = 14.0
    buf = buffer(dur)
    pad = (130.81, 196.00, 261.63, 329.63)
    for f in pad:
        add_tone(buf, 0.0, dur, f, 0.035, "triangle", attack=1.4, release=2.5)
    bells = [(0.0, 1046.50), (2.2, 784.00), (4.4, 880.00), (7.0, 1046.50),
             (9.8, 880.00), (10.6, 392.00), (11.4, 523.25), (12.4, 784.00)]
    for at, f in bells:
        add_bell(buf, at, 2.4, f, 0.05)
    return buf


# ------------------------------------------------------------------ ambience

def ambience_village() -> list[float]:
    dur = 8.0
    buf = buffer(dur)
    rng = Lcg(41)
    add_noise(buf, 0.0, dur, 0.10, rng, attack=0.4, release=0.8, lowpass=0.05)
    for i, (at, f) in enumerate(((0.6, 2093.0), (2.4, 2637.0), (3.9, 2349.0), (5.5, 2793.0), (7.0, 2093.0))):
        add_tone(buf, at, 0.18, f, 0.035, "sine", attack=0.01, release=0.15, end_freq=f * 1.18)
        add_tone(buf, at + 0.2, 0.12, f * 1.1, 0.02, "sine", attack=0.01, release=0.1)
    return buf


def ambience_forest() -> list[float]:
    dur = 8.0
    buf = buffer(dur)
    rng = Lcg(97)
    add_noise(buf, 0.0, dur, 0.10, rng, attack=0.5, release=0.9, lowpass=0.04)
    for i in range(24):
        at = (i * 0.33) % dur
        add_tone(buf, at, 0.03, 4200.0 + (i % 3) * 300.0, 0.012, "sine",
                 attack=0.002, release=0.025)
    for at in (1.2, 4.6, 6.9):
        add_tone(buf, at, 0.5, 880.0, 0.02, "sine", attack=0.05, release=0.4,
                 end_freq=990.0)
    return buf


def ambience_lake() -> list[float]:
    """Lapping water with slow swells and distant drops."""
    dur = 8.0
    buf = buffer(dur)
    add_noise(buf, 0.0, dur, 0.09, Lcg(211), attack=0.6, release=1.0, lowpass=0.03)
    for i in range(6):
        add_noise(buf, i * 1.3, 0.9, 0.05, Lcg(300 + i), attack=0.25,
                  release=0.6, lowpass=0.05)
    for at, f in ((0.9, 880.0), (3.4, 740.0), (5.8, 988.0), (7.1, 660.0)):
        add_tone(buf, at, 0.35, f, 0.02, "sine", attack=0.005, release=0.3,
                 end_freq=f * 0.75)
    return buf


def ambience_cave() -> list[float]:
    """Low resonant drone with echoing drips."""
    dur = 8.0
    buf = buffer(dur)
    add_noise(buf, 0.0, dur, 0.06, Lcg(307), attack=0.8, release=1.2, lowpass=0.02)
    add_tone(buf, 0.0, dur, 55.0, 0.05, "triangle", attack=1.0, release=1.5)
    add_tone(buf, 0.0, dur, 82.5, 0.03, "sine", attack=1.2, release=1.8)
    for i, at in enumerate((0.8, 2.6, 4.1, 6.2)):
        f = (1240.0, 980.0, 1120.0, 860.0)[i]
        add_bell(buf, at, 1.8, f, 0.03, ((1.0, 1.0), (2.0, 0.3)))
    return buf


def ambience_ruins() -> list[float]:
    """Wind through stone, a low resonance and settling rubble."""
    dur = 8.0
    buf = buffer(dur)
    add_noise(buf, 0.0, dur, 0.08, Lcg(601), attack=0.6, release=1.0, lowpass=0.03)
    add_tone(buf, 0.0, dur, 73.42, 0.04, "triangle", attack=1.2, release=1.6)
    for at in (1.8, 4.9, 6.6):
        add_noise(buf, at, 0.3, 0.06, Lcg(int(at * 10)), attack=0.01,
                  release=0.25, lowpass=0.08)
    return buf


def ambience_tower() -> list[float]:
    """Prismatic hum with slow crystal bells."""
    dur = 8.0
    buf = buffer(dur)
    add_tone(buf, 0.0, dur, 110.0, 0.035, "triangle", attack=0.9, release=1.4)
    add_tone(buf, 0.0, dur, 164.81, 0.025, "sine", attack=1.1, release=1.6)
    for i, f in enumerate((1318.5, 1568.0, 1760.0, 1318.5)):
        add_bell(buf, 1.0 + i * 1.7, 2.2, f, 0.025)
    return buf


def ambience_market() -> list[float]:
    """Crowd murmur with wooden clinks and a vendor bell."""
    dur = 8.0
    buf = buffer(dur)
    add_noise(buf, 0.0, dur, 0.08, Lcg(401), attack=0.4, release=0.8, lowpass=0.08)
    add_noise(buf, 0.0, dur, 0.05, Lcg(402), attack=0.4, release=0.8, lowpass=0.2)
    for i, at in enumerate((0.7, 1.9, 3.2, 4.4, 5.6, 6.9)):
        add_tone(buf, at, 0.08, 700.0 + (i % 3) * 180.0, 0.025, "square",
                 attack=0.002, release=0.06)
    add_bell(buf, 4.9, 1.2, 1568.0, 0.02)
    return buf


def ambience_harbor() -> list[float]:
    """Sea wash, gull cries and a mooring creak."""
    dur = 8.0
    buf = buffer(dur)
    add_noise(buf, 0.0, dur, 0.10, Lcg(503), attack=0.5, release=0.9, lowpass=0.04)
    for at, f in ((1.1, 1900.0), (3.6, 2200.0), (6.0, 1700.0)):
        add_tone(buf, at, 0.25, f, 0.02, "sine", attack=0.02, release=0.2,
                 end_freq=f * 0.8)
        add_tone(buf, at + 0.28, 0.2, f * 0.92, 0.015, "sine", attack=0.02,
                 release=0.16, end_freq=f * 0.7)
    for at in (2.2, 5.1):
        add_tone(buf, at, 0.6, 140.0, 0.03, "soft_saw", attack=0.1,
                 release=0.4, end_freq=120.0)
    return buf


# ----------------------------------------------------------------------- SFX

def sfx_ui_click() -> list[float]:
    buf = buffer(0.09)
    add_tone(buf, 0.0, 0.09, 660.0, 0.35, "square", attack=0.001, release=0.07)
    return buf


def sfx_crystal_chime() -> list[float]:
    buf = buffer(1.6)
    add_bell(buf, 0.0, 1.6, 1046.5, 0.30)
    add_bell(buf, 0.15, 1.3, 1568.0, 0.18)
    return buf


def sfx_wind_gust() -> list[float]:
    buf = buffer(1.8)
    rng = Lcg(7)
    add_noise(buf, 0.0, 1.8, 0.35, rng, attack=0.5, release=1.0, lowpass=0.06)
    return buf


def sfx_whoosh() -> list[float]:
    buf = buffer(0.7)
    rng = Lcg(13)
    add_noise(buf, 0.0, 0.7, 0.4, rng, attack=0.05, release=0.5, lowpass=0.3)
    return buf


def sfx_crystal_dim() -> list[float]:
    buf = buffer(1.4)
    add_tone(buf, 0.0, 1.4, 392.0, 0.30, "triangle", attack=0.01, release=1.0, end_freq=196.0)
    return buf


def sfx_battle_hit() -> list[float]:
    buf = buffer(0.25)
    rng = Lcg(23)
    add_noise(buf, 0.0, 0.2, 0.5, rng, attack=0.001, release=0.16, lowpass=0.6)
    add_tone(buf, 0.0, 0.25, 110.0, 0.35, "sine", attack=0.001, release=0.2, end_freq=55.0)
    return buf


def sfx_footstep() -> list[float]:
    buf = buffer(0.13)
    rng = Lcg(31)
    add_noise(buf, 0.0, 0.13, 0.3, rng, attack=0.002, release=0.1, lowpass=0.2)
    return buf


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    write_wav("bgm_field_kampung.wav", bgm_field_kampung(), 0.7)
    write_wav("bgm_battle_hutan.wav", bgm_battle_hutan(), 0.7)
    write_wav("bgm_cinematic_east.wav", bgm_cinematic_east(), 0.65)
    write_wav("ambience_village.wav", ambience_village(), 0.5)
    write_wav("ambience_forest.wav", ambience_forest(), 0.5)
    write_wav("ambience_lake.wav", ambience_lake(), 0.5)
    write_wav("ambience_cave.wav", ambience_cave(), 0.5)
    write_wav("ambience_ruins.wav", ambience_ruins(), 0.5)
    write_wav("ambience_tower.wav", ambience_tower(), 0.5)
    write_wav("ambience_market.wav", ambience_market(), 0.5)
    write_wav("ambience_harbor.wav", ambience_harbor(), 0.5)
    write_wav("sfx_ui_click.wav", sfx_ui_click(), 0.6)
    write_wav("sfx_crystal_chime.wav", sfx_crystal_chime(), 0.6)
    write_wav("sfx_wind_gust.wav", sfx_wind_gust(), 0.5)
    write_wav("sfx_whoosh.wav", sfx_whoosh(), 0.5)
    write_wav("sfx_crystal_dim.wav", sfx_crystal_dim(), 0.55)
    write_wav("sfx_battle_hit.wav", sfx_battle_hit(), 0.6)
    write_wav("sfx_footstep.wav", sfx_footstep(), 0.4)


if __name__ == "__main__":
    main()
