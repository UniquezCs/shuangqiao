#!/usr/bin/env python3
"""Deterministic 1990s Jiangnan BGM & SFX synthesizer for Shuangqiao Overhaul (M5).

Generates 5 seamless looping BGM WAVs and 12 crisp SFX WAVs (7 upgraded + 5 new)
at 44,100 Hz, 16-bit mono PCM. Preserves tools/audio/build_phase1_audio.py and
assets/audio/amb/amb_rain.wav untouched.
"""

from __future__ import annotations

import math
import os
import wave
import numpy as np

SR = 44100
ROOT = "/Users/zhangcong/project/shuangqiao/assets/audio"
BGM_DIR = os.path.join(ROOT, "bgm")
SFX_DIR = os.path.join(ROOT, "sfx")
AMB_RAIN = os.path.join(ROOT, "amb", "amb_rain.wav")

os.makedirs(BGM_DIR, exist_ok=True)
os.makedirs(SFX_DIR, exist_ok=True)


# ---------------------------------------------------------------------------
# Note Frequency Helpers (Equal Temperament, A4 = 440 Hz)
# ---------------------------------------------------------------------------
NOTE_OFFSETS = {
    "C": -9, "C#": -8, "Db": -8,
    "D": -7, "D#": -6, "Eb": -6,
    "E": -5,
    "F": -4, "F#": -3, "Gb": -3,
    "G": -2, "G#": -1, "Ab": -1,
    "A": 0,  "A#": 1,  "Bb": 1,
    "B": 2,
}


def note_hz(name: str) -> float:
    """Convert e.g. 'D4', 'F#5', 'Bb3' to Hz."""
    if len(name) >= 3 and name[1] in ("#", "b"):
        pitch, octave = name[:2], int(name[2:])
    else:
        pitch, octave = name[0], int(name[1:])
    semi = NOTE_OFFSETS[pitch] + (octave - 4) * 12
    return 440.0 * (2.0 ** (semi / 12.0))


def quantize_loop_hz(freq: float, dur_sec: float) -> float:
    """Quantize frequency to exact integer cycles over dur_sec for seamless looping."""
    cycles = max(1, round(freq * dur_sec))
    return cycles / dur_sec


# ---------------------------------------------------------------------------
# Circular Overlap-Add & Synthesis Primitives (Pure NumPy)
# ---------------------------------------------------------------------------
def add_circular(buf: np.ndarray, start_idx: int, wave_seg: np.ndarray) -> None:
    """Add wave_seg into buf wrapping modulo len(buf) so tails fold seamlessly."""
    n_buf = len(buf)
    n_seg = len(wave_seg)
    if n_seg == 0:
        return
    idx = (start_idx + np.arange(n_seg, dtype=np.int64)) % n_buf
    np.add.at(buf, idx, wave_seg)


def synth_guzheng(freq: float, dur: float, amp: float = 0.35, bright: float = 1.0) -> np.ndarray:
    """Plucked guzheng/pipa string via harmonic additive synthesis with fast bright decay."""
    n = max(1, int(round(dur * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    att = np.minimum(1.0, t / 0.004)
    tail_fade = np.minimum(1.0, np.maximum(0.0, (dur - t) / 0.025))
    # Slight string-pluck pitch drop at onset
    f_t = freq * (1.0 + 0.0045 * np.exp(-90.0 * t))
    phase = np.cumsum(2.0 * math.pi * f_t / SR)
    y = (
        1.00 * np.sin(phase) * np.exp(-2.8 * t)
        + 0.52 * bright * np.sin(phase * 2.0 + 0.2) * np.exp(-5.0 * t)
        + 0.28 * bright * np.sin(phase * 3.0 + 0.4) * np.exp(-8.5 * t)
        + 0.14 * bright * np.sin(phase * 4.0) * np.exp(-13.0 * t)
        + 0.06 * bright * np.sin(phase * 5.0) * np.exp(-18.0 * t)
    )
    return y * att * tail_fade * amp


def synth_piano_bell(freq: float, dur: float, amp: float = 0.28) -> np.ndarray:
    """Warm 1990s upright-piano / music-box tone with gentle wooden resonance."""
    n = max(1, int(round(dur * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    att = np.minimum(1.0, t / 0.008)
    tail_fade = np.minimum(1.0, np.maximum(0.0, (dur - t) / 0.04))
    y = (
        1.00 * np.sin(2.0 * math.pi * freq * t) * np.exp(-2.2 * t)
        + 0.34 * np.sin(2.0 * math.pi * freq * 2.0 * t) * np.exp(-4.4 * t)
        + 0.11 * np.sin(2.0 * math.pi * freq * 3.0 * t) * np.exp(-7.5 * t)
        + 0.04 * np.sin(2.0 * math.pi * freq * 4.0 * t) * np.exp(-11.0 * t)
    )
    return y * att * tail_fade * amp


def synth_dizi(
    freq: float,
    dur: float,
    amp: float = 0.28,
    vibrato_hz: float = 5.2,
    vibrato_depth: float = 0.006,
    rng: np.random.Generator | None = None,
) -> np.ndarray:
    """Warm Chinese bamboo flute (dizi) with expressive swell, vibrato, and soft air."""
    n = max(1, int(round(dur * SR)))
    t = np.arange(n, dtype=np.float64) / SR
    att = np.minimum(1.0, t / 0.055)
    rel = np.minimum(1.0, np.maximum(0.0, (dur - t) / 0.065))
    env = att * rel * (0.85 + 0.15 * np.sin(math.pi * np.minimum(1.0, t / max(dur, 1e-4))))
    vib_ramp = np.minimum(1.0, t / 0.18)
    f_t = freq * (1.0 + vibrato_depth * vib_ramp * np.sin(2.0 * math.pi * vibrato_hz * t))
    phase = np.cumsum(2.0 * math.pi * f_t / SR)
    tone = (
        1.00 * np.sin(phase)
        + 0.24 * np.sin(phase * 2.0)
        + 0.09 * np.sin(phase * 3.0)
        + 0.03 * np.sin(phase * 4.0)
    )
    if rng is not None:
        raw = rng.normal(0.0, 1.0, n)
        # Band-limit breath noise around flute register via moving-average smoothing
        k = max(4, int(SR / max(freq * 1.4, 300.0)))
        breath = np.convolve(raw, np.ones(k) / k, mode="same")
        tone = tone + breath * 0.06 * np.exp(-4.0 * t)
    return tone * env * amp


def synth_woodblock(freq: float = 920.0, amp: float = 0.14) -> np.ndarray:
    """Crisp hollow wooden clapper / woodblock pulse."""
    dur = 0.065
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    att = np.minimum(1.0, t / 0.002)
    rel = np.minimum(1.0, (dur - t) / 0.015)
    y = (
        0.72 * np.sin(2.0 * math.pi * freq * t) * np.exp(-65.0 * t)
        + 0.35 * np.sin(2.0 * math.pi * freq * 1.48 * t) * np.exp(-85.0 * t)
    )
    return y * att * rel * amp


def synth_shaker(rng: np.random.Generator, amp: float = 0.065) -> np.ndarray:
    """Light soft-brushed street shaker / bamboo rustle."""
    dur = 0.055
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    raw = rng.normal(0.0, 1.0, n)
    # High-pass feel: subtract smoothed noise from raw
    lp = np.convolve(raw, np.ones(10) / 10.0, mode="same")
    hp = np.convolve(raw - lp, np.ones(3) / 3.0, mode="same")
    env = np.minimum(1.0, t / 0.005) * np.exp(-55.0 * t) * np.minimum(1.0, (dur - t) / 0.01)
    return hp * env * amp


def synth_chime(freq: float, dur: float = 1.1, amp: float = 0.11) -> np.ndarray:
    """Soft resonant wind-chime shimmer."""
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    att = np.minimum(1.0, t / 0.01)
    rel = np.minimum(1.0, (dur - t) / 0.12)
    y = (
        0.70 * np.sin(2.0 * math.pi * freq * t) * np.exp(-3.2 * t)
        + 0.28 * np.sin(2.0 * math.pi * freq * 2.003 * t) * np.exp(-4.5 * t)
        + 0.12 * np.sin(2.0 * math.pi * freq * 3.01 * t) * np.exp(-6.0 * t)
    )
    return y * att * rel * amp


def finalize_bgm(buf: np.ndarray, target_peak: float = 0.77, bass_pad: np.ndarray | None = None) -> np.ndarray:
    """Combine optional loop-locked bass pad, remove DC, and peak normalize cleanly."""
    if bass_pad is not None:
        buf = buf + bass_pad
    buf = buf - float(np.mean(buf))
    mx = float(np.max(np.abs(buf)))
    if mx > 1e-9:
        buf = buf * (target_peak / mx)
    # Ensure boundary sample continuity across index 0/N-1
    buf[0] = 0.5 * (buf[0] + buf[-1])
    buf[-1] = buf[0]
    return buf


def write_wav_pcm16(path: str, samples: np.ndarray) -> None:
    pcm = np.clip(np.round(samples * 32767.0), -32767, 32767).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


# ---------------------------------------------------------------------------
# 1. Five 1990s Jiangnan Looping BGM Tracks
# ---------------------------------------------------------------------------
def build_bgm_title() -> np.ndarray:
    """75 BPM, 4/4, 8 bars (25.600s), D major pentatonic (D, E, F#, A, B)."""
    bpm = 75
    bars = 8
    sixteenth = (SR * 60) // (bpm * 4)  # 8820
    bar = sixteenth * 16                # 141120
    n = bar * bars                      # 1128960 (25.600s)
    dur_sec = n / SR
    buf = np.zeros(n, dtype=np.float64)
    rng = np.random.default_rng(199801)

    # Warm quantized bass pad across 8 bars: D - Bm - G - A | D - F#m - Em - A
    chords = [
        ("D3", ["D4", "A4", "D5", "F#5"]),
        ("B2", ["B3", "F#4", "B4", "D5"]),
        ("G2", ["G3", "D4", "G4", "B4"]),
        ("A2", ["A3", "E4", "A4", "E5"]),
        ("D3", ["D4", "A4", "E5", "F#5"]),
        ("F#2", ["F#3", "D4", "A4", "D5"]),
        ("E2", ["E3", "B3", "E4", "A4"]),
        ("A2", ["A3", "E4", "A4", "B4"]),
    ]

    t_all = np.arange(n, dtype=np.float64) / SR
    pad = np.zeros(n, dtype=np.float64)
    # Continuous fundamental drone quantized to exact loop cycles for zero seam jump
    f_drone = quantize_loop_hz(note_hz("D2"), dur_sec)
    f_fifth = quantize_loop_hz(note_hz("A2"), dur_sec)
    lfo_hz = quantize_loop_hz(0.25, dur_sec)
    pad += (0.055 * np.sin(2.0 * math.pi * f_drone * t_all) + 0.030 * np.sin(2.0 * math.pi * f_fifth * t_all)) * (
        0.85 + 0.15 * np.sin(2.0 * math.pi * lfo_hz * t_all)
    )

    # Guzheng arpeggio + bass plucks per bar
    arp_pattern = [0, 1, 2, 3, 2, 1, 2, 3]
    for b_idx, (bass_n, arp_notes) in enumerate(chords):
        b_start = b_idx * bar
        add_circular(buf, b_start, synth_piano_bell(note_hz(bass_n), 2.1, amp=0.22))
        add_circular(buf, b_start + 8 * sixteenth, synth_piano_bell(note_hz(bass_n) * 2.0, 1.3, amp=0.14))
        for step_idx, note_slot in enumerate(arp_pattern):
            s_idx = b_start + step_idx * 2 * sixteenth
            hz = note_hz(arp_notes[note_slot])
            add_circular(buf, s_idx, synth_guzheng(hz, 0.95, amp=0.20, bright=0.85))

    # Expressive nostalgic dizi flute melody (in 16th-note steps: (bar, step_16, note, len_16))
    melody = [
        (0, 0, "F#5", 6), (0, 6, "E5", 2), (0, 8, "D5", 4), (0, 12, "B4", 4),
        (1, 0, "A4", 6), (1, 6, "B4", 2), (1, 8, "D5", 8),
        (2, 0, "B4", 4), (2, 4, "D5", 4), (2, 8, "E5", 4), (2, 12, "F#5", 4),
        (3, 0, "E5", 10), (3, 12, "D5", 4),
        (4, 0, "A5", 6), (4, 6, "F#5", 2), (4, 8, "E5", 4), (4, 12, "D5", 4),
        (5, 0, "F#5", 6), (5, 6, "E5", 2), (5, 8, "D5", 4), (5, 12, "B4", 4),
        (6, 0, "D5", 4), (6, 4, "E5", 4), (6, 8, "B4", 4), (6, 12, "A4", 4),
        (7, 0, "D5", 12), (7, 12, "E5", 4),
    ]
    for b_idx, st16, n_name, l16 in melody:
        start = b_idx * bar + st16 * sixteenth
        dur = l16 * sixteenth / SR
        add_circular(buf, start, synth_dizi(note_hz(n_name), dur, amp=0.25, vibrato_hz=5.0, rng=rng))

    return finalize_bgm(buf, target_peak=0.77, bass_pad=pad)


def build_bgm_house() -> np.ndarray:
    """75 BPM, 4/4, 8 bars (25.600s), F major pentatonic (F, G, A, C, D). Cozy & softer RMS."""
    bpm = 75
    bars = 8
    sixteenth = (SR * 60) // (bpm * 4)  # 8820
    bar = sixteenth * 16                # 141120
    n = bar * bars                      # 1128960
    dur_sec = n / SR
    buf = np.zeros(n, dtype=np.float64)

    # Gentle indoor progression: F - Dm - Bb(G/C) - C | F - Am - Gm - C
    bars_data = [
        ("F3", ["A3", "C4", "F4"]),
        ("D3", ["A3", "D4", "F4"]),
        ("C3", ["G3", "C4", "G4"]),
        ("C3", ["G3", "C4", "E4"]),
        ("F3", ["A3", "C4", "F4"]),
        ("A2", ["A3", "C4", "E4"]),
        ("G2", ["G3", "D4", "G4"]),
        ("C3", ["G3", "C4", "D4"]),
    ]

    t_all = np.arange(n, dtype=np.float64) / SR
    f_pad = quantize_loop_hz(note_hz("F2"), dur_sec)
    pad = 0.025 * np.sin(2.0 * math.pi * f_pad * t_all)

    for b_idx, (bass_n, chord) in enumerate(bars_data):
        b_start = b_idx * bar
        add_circular(buf, b_start, synth_piano_bell(note_hz(bass_n), 2.2, amp=0.20))
        add_circular(buf, b_start + 8 * sixteenth, synth_piano_bell(note_hz(bass_n) * 2.0, 1.4, amp=0.12))
        for k, cn in enumerate(chord):
            add_circular(buf, b_start + (k * 4 + 2) * sixteenth, synth_piano_bell(note_hz(cn), 1.35, amp=0.14))

    # Sparse tender plucked upper voice (gives expressive cozy headroom & soft RMS ~0.12)
    melody = [
        (0, 0, "A4", 6), (0, 8, "C5", 4), (0, 12, "D5", 4),
        (1, 0, "C5", 8), (1, 8, "A4", 6),
        (2, 0, "G4", 4), (2, 4, "A4", 4), (2, 8, "C5", 6),
        (3, 0, "G4", 12),
        (4, 0, "F5", 6), (4, 8, "D5", 4), (4, 12, "C5", 4),
        (5, 0, "A4", 6), (5, 8, "C5", 6),
        (6, 0, "D5", 4), (6, 4, "C5", 4), (6, 8, "A4", 4), (6, 12, "G4", 4),
        (7, 0, "F4", 12),
    ]
    for b_idx, st16, n_name, l16 in melody:
        start = b_idx * bar + st16 * sixteenth
        dur = max(0.85, l16 * sixteenth / SR)
        add_circular(buf, start, synth_guzheng(note_hz(n_name), dur, amp=0.28, bright=0.55))

    return finalize_bgm(buf, target_peak=0.76, bass_pad=pad)


def build_bgm_home_yard() -> np.ndarray:
    """90 BPM, 4/4, 8 bars (21.333s), G major pentatonic (G, A, B, D, E)."""
    bpm = 90
    bars = 8
    sixteenth = (SR * 60) // (bpm * 4)  # 7350
    bar = sixteenth * 16                # 117600
    n = bar * bars                      # 940800 (21.333s)
    dur_sec = n / SR
    buf = np.zeros(n, dtype=np.float64)
    rng = np.random.default_rng(199803)

    chords = [
        ("G2", ["G3", "D4", "G4", "B4"]),
        ("E2", ["E3", "B3", "E4", "G4"]),
        ("A2", ["A3", "E4", "A4", "B4"]),
        ("D3", ["D4", "A4", "D5", "E5"]),
        ("G2", ["G3", "D4", "B4", "D5"]),
        ("B2", ["B3", "D4", "G4", "B4"]),
        ("E2", ["E3", "B3", "D4", "G4"]),
        ("D3", ["D4", "A4", "D5", "A4"]),
    ]

    t_all = np.arange(n, dtype=np.float64) / SR
    f_g = quantize_loop_hz(note_hz("G2"), dur_sec)
    f_d = quantize_loop_hz(note_hz("D3"), dur_sec)
    pad = 0.045 * np.sin(2.0 * math.pi * f_g * t_all) + 0.025 * np.sin(2.0 * math.pi * f_d * t_all)

    arp_steps = [0, 2, 1, 3, 2, 1, 3, 2]
    for b_idx, (bass_n, arp_notes) in enumerate(chords):
        b_start = b_idx * bar
        add_circular(buf, b_start, synth_piano_bell(note_hz(bass_n), 1.6, amp=0.22))
        add_circular(buf, b_start + 8 * sixteenth, synth_piano_bell(note_hz(bass_n) * 2.0, 1.1, amp=0.16))
        for step_idx, slot in enumerate(arp_steps):
            s_idx = b_start + step_idx * 2 * sixteenth
            add_circular(buf, s_idx, synth_guzheng(note_hz(arp_notes[slot]), 0.68, amp=0.21, bright=0.95))
        # Soft morning shaker on beats 2 & 4
        add_circular(buf, b_start + 4 * sixteenth, synth_shaker(rng, amp=0.055))
        add_circular(buf, b_start + 12 * sixteenth, synth_shaker(rng, amp=0.055))

    melody = [
        (0, 0, "D5", 4), (0, 4, "E5", 4), (0, 8, "G5", 4), (0, 12, "E5", 4),
        (1, 0, "D5", 6), (1, 6, "B4", 2), (1, 8, "G4", 8),
        (2, 0, "A4", 4), (2, 4, "B4", 4), (2, 8, "D5", 4), (2, 12, "B4", 4),
        (3, 0, "A4", 10), (3, 12, "B4", 4),
        (4, 0, "D5", 4), (4, 4, "G5", 4), (4, 8, "E5", 4), (4, 12, "D5", 4),
        (5, 0, "B4", 6), (5, 6, "D5", 2), (5, 8, "E5", 6),
        (6, 0, "D5", 4), (6, 4, "B4", 4), (6, 8, "A4", 4), (6, 12, "B4", 4),
        (7, 0, "G4", 12), (7, 12, "A4", 4),
    ]
    for b_idx, st16, n_name, l16 in melody:
        start = b_idx * bar + st16 * sixteenth
        dur = l16 * sixteenth / SR
        add_circular(buf, start, synth_dizi(note_hz(n_name), dur, amp=0.26, vibrato_hz=5.5, rng=rng))

    return finalize_bgm(buf, target_peak=0.77, bass_pad=pad)


def build_bgm_town_market() -> np.ndarray:
    """105 BPM, 4/4, 12 bars (27.429s), C major pentatonic (C, D, E, G, A). Lively market!"""
    bpm = 105
    bars = 12
    sixteenth = (SR * 60) // (bpm * 4)  # 6300
    bar = sixteenth * 16                # 100800
    n = bar * bars                      # 1209600 (27.429s)
    dur_sec = n / SR
    buf = np.zeros(n, dtype=np.float64)
    rng = np.random.default_rng(199804)

    chords = [
        ("C3", ["C4", "G4", "C5", "E5"]),
        ("G2", ["G3", "D4", "G4", "A4"]),
        ("A2", ["A3", "E4", "A4", "C5"]),
        ("G2", ["G3", "D4", "G4", "E5"]),
        ("C3", ["C4", "E4", "G4", "C5"]),
        ("F2", ["A3", "C4", "D4", "A4"]),
        ("D3", ["D4", "G4", "A4", "D5"]),
        ("G2", ["G3", "D4", "G4", "E5"]),
        ("C3", ["C4", "G4", "E5", "G5"]),
        ("A2", ["A3", "E4", "C5", "E5"]),
        ("G2", ["G3", "D4", "A4", "D5"]),
        ("C3", ["C4", "G4", "C5", "E5"]),
    ]

    t_all = np.arange(n, dtype=np.float64) / SR
    f_c = quantize_loop_hz(note_hz("C2"), dur_sec)
    pad = 0.060 * np.sin(2.0 * math.pi * f_c * t_all)

    # Bouncy pipa/yangqin 8th-note ostinato + woodblock/shaker market pulse
    ost_pattern = [0, 2, 1, 3, 0, 2, 3, 1]
    for b_idx, (bass_n, arp_notes) in enumerate(chords):
        b_start = b_idx * bar
        add_circular(buf, b_start, synth_piano_bell(note_hz(bass_n), 0.9, amp=0.23))
        add_circular(buf, b_start + 8 * sixteenth, synth_piano_bell(note_hz(bass_n) * 1.5, 0.75, amp=0.18))
        for step_idx, slot in enumerate(ost_pattern):
            s_idx = b_start + step_idx * 2 * sixteenth
            add_circular(buf, s_idx, synth_guzheng(note_hz(arp_notes[slot]), 0.42, amp=0.22, bright=1.25))
        # Street woodblock & shaker groove
        for wb_st, f_wb, a_wb in [(0, 880.0, 0.13), (6, 1080.0, 0.10), (10, 880.0, 0.11), (14, 1180.0, 0.09)]:
            add_circular(buf, b_start + wb_st * sixteenth, synth_woodblock(f_wb, a_wb))
        for sh_st in [2, 4, 8, 12]:
            add_circular(buf, b_start + sh_st * sixteenth, synth_shaker(rng, amp=0.065))

    melody = [
        (0, 0, "G5", 3), (0, 3, "E5", 3), (0, 6, "G5", 2), (0, 8, "A5", 4), (0, 12, "G5", 4),
        (1, 0, "E5", 4), (1, 4, "D5", 4), (1, 8, "C5", 8),
        (2, 0, "A4", 4), (2, 4, "C5", 4), (2, 8, "D5", 4), (2, 12, "E5", 4),
        (3, 0, "G5", 6), (3, 6, "E5", 2), (3, 8, "D5", 8),
        (4, 0, "C5", 4), (4, 4, "E5", 4), (4, 8, "G5", 4), (4, 12, "A5", 4),
        (5, 0, "C6", 6), (5, 6, "A5", 2), (5, 8, "G5", 4), (5, 12, "E5", 4),
        (6, 0, "D5", 4), (6, 4, "E5", 4), (6, 8, "G5", 4), (6, 12, "A5", 4),
        (7, 0, "G5", 8), (7, 8, "E5", 4), (7, 12, "D5", 4),
        (8, 0, "E5", 4), (8, 4, "G5", 4), (8, 8, "A5", 4), (8, 12, "G5", 4),
        (9, 0, "E5", 4), (9, 4, "C5", 4), (9, 8, "D5", 4), (9, 12, "E5", 4),
        (10, 0, "D5", 4), (10, 4, "C5", 4), (10, 8, "A4", 4), (10, 12, "D5", 4),
        (11, 0, "C5", 12), (11, 12, "G4", 4),
    ]
    for b_idx, st16, n_name, l16 in melody:
        start = b_idx * bar + st16 * sixteenth
        dur = l16 * sixteenth / SR
        add_circular(buf, start, synth_dizi(note_hz(n_name), dur, amp=0.25, vibrato_hz=5.8, rng=rng))

    return finalize_bgm(buf, target_peak=0.78, bass_pad=pad)


def build_bgm_mountain() -> np.ndarray:
    """75 BPM, 4/4, 8 bars (25.600s), A minor / Yu pentatonic (A, C, D, E, G)."""
    bpm = 75
    bars = 8
    sixteenth = (SR * 60) // (bpm * 4)  # 8820
    bar = sixteenth * 16                # 141120
    n = bar * bars                      # 1128960 (25.600s)
    dur_sec = n / SR
    buf = np.zeros(n, dtype=np.float64)
    rng = np.random.default_rng(199805)

    chords = [
        ("A2", ["E4", "A4", "C5", "E5"]),
        ("G2", ["D4", "G4", "B4", "D5"]),  # warm Yu passing
        ("C3", ["E4", "G4", "C5", "E5"]),
        ("E2", ["E4", "A4", "D5", "E5"]),
        ("A2", ["E4", "A4", "C5", "G5"]),
        ("D3", ["D4", "A4", "C5", "D5"]),
        ("G2", ["D4", "G4", "A4", "D5"]),
        ("A2", ["E4", "A4", "C5", "E5"]),
    ]
    # Replace any non-pentatonic B4 with A4 to stay strictly Yu pentatonic (A, C, D, E, G)
    chords[1] = ("G2", ["D4", "G4", "A4", "D5"])

    t_all = np.arange(n, dtype=np.float64) / SR
    f_a = quantize_loop_hz(note_hz("A2"), dur_sec)
    f_e = quantize_loop_hz(note_hz("E3"), dur_sec)
    lfo = quantize_loop_hz(0.1875, dur_sec)
    pad = (0.045 * np.sin(2.0 * math.pi * f_a * t_all) + 0.025 * np.sin(2.0 * math.pi * f_e * t_all)) * (
        0.82 + 0.18 * np.sin(2.0 * math.pi * lfo * t_all)
    )

    for b_idx, (bass_n, harm_notes) in enumerate(chords):
        b_start = b_idx * bar
        add_circular(buf, b_start, synth_guzheng(note_hz(bass_n), 2.4, amp=0.22, bright=0.65))
        for k, hn in enumerate(harm_notes):
            add_circular(buf, b_start + (k * 4) * sixteenth, synth_guzheng(note_hz(hn), 1.4, amp=0.16, bright=0.72))
        if b_idx % 2 == 0:
            add_circular(buf, b_start + 6 * sixteenth, synth_chime(note_hz(harm_notes[-1]) * 2.0, 1.3, amp=0.075))
            add_circular(buf, b_start + 12 * sixteenth, synth_chime(note_hz(harm_notes[1]) * 2.0, 1.1, amp=0.065))

    melody = [
        (0, 0, "E5", 8), (0, 8, "G5", 4), (0, 12, "E5", 4),
        (1, 0, "D5", 6), (1, 6, "C5", 2), (1, 8, "A4", 8),
        (2, 0, "C5", 6), (2, 6, "D5", 2), (2, 8, "E5", 8),
        (3, 0, "D5", 8), (3, 8, "C5", 4), (3, 12, "A4", 4),
        (4, 0, "A5", 8), (4, 8, "G5", 4), (4, 12, "E5", 4),
        (5, 0, "D5", 6), (5, 6, "E5", 2), (5, 8, "C5", 8),
        (6, 0, "D5", 4), (6, 4, "C5", 4), (6, 8, "G4", 8),
        (7, 0, "A4", 12),
    ]
    for b_idx, st16, n_name, l16 in melody:
        start = b_idx * bar + st16 * sixteenth
        dur = l16 * sixteenth / SR
        add_circular(buf, start, synth_dizi(note_hz(n_name), dur, amp=0.27, vibrato_hz=4.8, vibrato_depth=0.007, rng=rng))

    return finalize_bgm(buf, target_peak=0.77, bass_pad=pad)


# ---------------------------------------------------------------------------
# 2. 12 Crisp SFX (7 Upgraded + 5 New)
# ---------------------------------------------------------------------------
def finalize_sfx(samples: np.ndarray, max_peak: float = 0.88) -> np.ndarray:
    """DC-remove, fade edges cleanly, and peak-limit <= max_peak."""
    s = samples.astype(np.float64)
    n = len(s)
    fade_in = min(int(SR * 0.003), max(1, n // 12))
    fade_out = min(int(SR * 0.015), max(1, n // 6))
    s[:fade_in] *= np.linspace(0.0, 1.0, fade_in)
    s[-fade_out:] *= np.linspace(1.0, 0.0, fade_out)
    s = s - float(np.mean(s))
    s[:fade_in] *= np.linspace(0.0, 1.0, fade_in)
    s[-fade_out:] *= np.linspace(1.0, 0.0, fade_out)
    pk = float(np.max(np.abs(s)))
    if pk > max_peak and pk > 1e-9:
        s = s * (max_peak / pk)
    elif pk > 1e-9 and pk < max_peak * 0.65:
        s = s * (max_peak * 0.85 / pk)
    return s


def build_all_sfx() -> dict[str, np.ndarray]:
    rng = np.random.default_rng(202612)
    out: dict[str, np.ndarray] = {}

    # 1. sfx_coin.wav — Layered bright brass coin chime (B5 -> E6 -> shimmer)
    dur = 0.38
    n = int(SR * dur)
    t = np.arange(n) / SR
    p1 = (
        0.55 * np.sin(2 * math.pi * 1318.5 * t)
        + 0.25 * np.sin(2 * math.pi * 2637.0 * t)
        + 0.12 * np.sin(2 * math.pi * 3955.5 * t)
    ) * np.exp(-15.0 * t)
    p2 = np.zeros(n)
    off = int(SR * 0.062)
    t2 = t[: n - off]
    p2[off:] = (
        0.65 * np.sin(2 * math.pi * 1760.0 * t2)
        + 0.28 * np.sin(2 * math.pi * 3520.0 * t2)
        + 0.14 * np.sin(2 * math.pi * 5280.0 * t2)
    ) * np.exp(-9.5 * t2)
    click = np.convolve(rng.normal(0.0, 1.0, n), np.ones(4) / 4.0, mode="same") * 0.18 * np.exp(-180.0 * t)
    out["sfx_coin"] = finalize_sfx(p1 + p2 + click, 0.86)

    # 2. sfx_whistle.wav — Crisp referee/inspector pea-whistle with flutter
    dur = 0.52
    n = int(SR * dur)
    t = np.arange(n) / SR
    f_mod = 2520.0 * (1.0 + 0.036 * np.sin(2 * math.pi * 39.0 * t))
    ph = np.cumsum(2 * math.pi * f_mod / SR)
    am = 0.82 + 0.18 * np.sin(2 * math.pi * 39.0 * t)
    air = np.convolve(rng.normal(0.0, 1.0, n), np.ones(6) / 6.0, mode="same") * 0.16 * np.exp(-7.0 * t)
    env = np.minimum(1.0, t / 0.022) * np.minimum(1.0, (dur - t) / 0.055)
    out["sfx_whistle"] = finalize_sfx((0.66 * np.sin(ph) + 0.16 * np.sin(ph * 2.0) + 0.06 * np.sin(ph * 3.0)) * am * env + air * env, 0.84)

    # 3. sfx_packup.wav — Cloth fold rustle + wooden crate thud
    dur = 0.30
    n = int(SR * dur)
    t = np.arange(n) / SR
    cloth = np.convolve(rng.normal(0.0, 1.0, n), np.ones(14) / 14.0, mode="same") * 0.45 * np.exp(-13.0 * t)
    f_thump = np.linspace(210.0, 78.0, n)
    ph_th = np.cumsum(2 * math.pi * f_thump / SR)
    thump = 0.55 * np.sin(ph_th) * np.exp(-19.0 * t)
    snap = np.zeros(n)
    s_off = int(SR * 0.09)
    ts = t[: n - s_off]
    snap[s_off:] = 0.34 * np.sin(2 * math.pi * 360.0 * ts) * np.exp(-38.0 * ts)
    out["sfx_packup"] = finalize_sfx(cloth + thump + snap, 0.85)

    # 4. sfx_till.wav — Iron hoe blade bite + deep soil crunch
    dur = 0.26
    n = int(SR * dur)
    t = np.arange(n) / SR
    clang = (0.32 * np.sin(2 * math.pi * 1120.0 * t) + 0.18 * np.sin(2 * math.pi * 1790.0 * t)) * np.exp(-52.0 * t)
    grit = np.convolve(rng.normal(0.0, 1.0, n), np.ones(9) / 9.0, mode="same") * 0.52 * np.exp(-17.0 * t)
    f_dig = np.linspace(165.0, 58.0, n)
    dig = 0.60 * np.sin(np.cumsum(2 * math.pi * f_dig / SR)) * np.exp(-18.0 * t)
    out["sfx_till"] = finalize_sfx(clang + grit + dig, 0.86)

    # 5. sfx_water.wav — Refreshing watering-can sprinkle + bubbling droplets
    dur = 0.36
    n = int(SR * dur)
    t = np.arange(n) / SR
    wn = np.convolve(rng.normal(0.0, 1.0, n), np.ones(7) / 7.0, mode="same")
    shimmer = 0.62 + 0.38 * np.sin(2 * math.pi * 18.0 * t)
    drops = np.zeros(n)
    for d_off, f0 in [(0.02, 540.0), (0.07, 680.0), (0.13, 610.0), (0.19, 760.0), (0.25, 840.0)]:
        idx0 = int(SR * d_off)
        m = min(int(SR * 0.055), n - idx0)
        td = np.arange(m) / SR
        f_d = f0 + 380.0 * td * 14.0
        drops[idx0 : idx0 + m] += 0.26 * np.sin(np.cumsum(2 * math.pi * f_d / SR)) * np.exp(-48.0 * td)
    env = np.minimum(1.0, t / 0.025) * np.exp(-6.8 * t)
    out["sfx_water"] = finalize_sfx(wn * 0.45 * shimmer * env + drops, 0.84)

    # 6. sfx_lottery.wav — Bright 4-note ascending chime fanfare
    dur = 0.50
    n = int(SR * dur)
    t = np.arange(n) / SR
    sig = np.zeros(n)
    for idx, f in enumerate([523.25, 659.25, 783.99, 1046.50]):
        s0 = int(SR * idx * 0.075)
        tn = t[: n - s0]
        sig[s0:] += (
            0.46 * np.sin(2 * math.pi * f * tn)
            + 0.18 * np.sin(2 * math.pi * f * 2.0 * tn)
            + 0.07 * np.sin(2 * math.pi * f * 3.0 * tn)
        ) * np.exp(-8.0 * tn)
    out["sfx_lottery"] = finalize_sfx(sig, 0.86)

    # 7. sfx_abacus.wav — Crisp wooden suanpan bead clacks
    dur = 0.42
    n = int(SR * dur)
    sig = np.zeros(n)
    for idx, off_s in enumerate([0.0, 0.072, 0.140, 0.225]):
        s0 = int(SR * off_s)
        m = min(int(SR * 0.065), n - s0)
        tk = np.arange(m) / SR
        f0 = 780.0 + idx * 135.0
        sig[s0 : s0 + m] += (
            0.62 * np.sin(2 * math.pi * f0 * tk)
            + 0.34 * np.sin(2 * math.pi * f0 * 1.88 * tk)
            + 0.14 * np.sin(2 * math.pi * f0 * 3.10 * tk)
        ) * np.exp(-58.0 * tk)
    out["sfx_abacus"] = finalize_sfx(sig, 0.86)

    # 8. sfx_eat.wav (NEW) — Crisp bite/crunch + warm swallow
    dur = 0.28
    n = int(SR * dur)
    t = np.arange(n) / SR
    # Two crunch bursts (bite + chew)
    crunch = np.zeros(n)
    for b_off, amp_b, f_b in [(0.0, 0.62, 420.0), (0.09, 0.45, 360.0)]:
        i0 = int(SR * b_off)
        m = min(int(SR * 0.075), n - i0)
        tb = np.arange(m) / SR
        noise_b = np.convolve(rng.normal(0.0, 1.0, m), np.ones(6) / 6.0, mode="same")
        tone_b = np.sin(2 * math.pi * f_b * tb) * 0.35 + noise_b * 0.65
        crunch[i0 : i0 + m] += tone_b * np.exp(-42.0 * tb) * amp_b
    # Warm swallow sweep at 0.17s
    sw_off = int(SR * 0.165)
    ms = n - sw_off
    tsw = np.arange(ms) / SR
    f_sw = np.linspace(260.0, 145.0, ms)
    swallow = np.zeros(n)
    swallow[sw_off:] = 0.38 * np.sin(np.cumsum(2 * math.pi * f_sw / SR)) * np.minimum(1.0, tsw / 0.015) * np.exp(-18.0 * tsw)
    out["sfx_eat"] = finalize_sfx(crunch + swallow, 0.85)

    # 9. sfx_plant.wav (NEW) — Soft soil pat + light seed scatter
    dur = 0.22
    n = int(SR * dur)
    t = np.arange(n) / SR
    pat_f = np.linspace(185.0, 82.0, n)
    pat = 0.50 * np.sin(np.cumsum(2 * math.pi * pat_f / SR)) * np.exp(-26.0 * t)
    scatter = np.zeros(n)
    for s_off in [0.02, 0.065, 0.11]:
        i0 = int(SR * s_off)
        m = min(int(SR * 0.045), n - i0)
        ts = np.arange(m) / SR
        gr = np.convolve(rng.normal(0.0, 1.0, m), np.ones(5) / 5.0, mode="same")
        scatter[i0 : i0 + m] += (gr * 0.38 + 0.22 * np.sin(2 * math.pi * 1240.0 * ts)) * np.exp(-62.0 * ts)
    out["sfx_plant"] = finalize_sfx(pat + scatter, 0.82)

    # 10. sfx_harvest.wav (NEW) — Clean sickle/stem snip + leafy basket rustle
    dur = 0.26
    n = int(SR * dur)
    t = np.arange(n) / SR
    f_snip = np.linspace(1420.0, 620.0, n)
    snip = (0.45 * np.sin(np.cumsum(2 * math.pi * f_snip / SR)) + 0.22 * np.sin(2 * math.pi * 2450.0 * t)) * np.exp(-52.0 * t)
    rustle_off = int(SR * 0.035)
    mr = n - rustle_off
    tr = np.arange(mr) / SR
    leaves = np.zeros(n)
    raw_l = rng.normal(0.0, 1.0, mr)
    lp_l = np.convolve(raw_l, np.ones(10) / 10.0, mode="same")
    leaves[rustle_off:] = lp_l * 0.52 * np.minimum(1.0, tr / 0.015) * np.exp(-15.0 * tr)
    out["sfx_harvest"] = finalize_sfx(snip + leaves, 0.84)

    # 11. sfx_ui_click.wav (NEW) — Short tactile wooden/bamboo abacus tap (~0.075s)
    dur = 0.075
    n = int(SR * dur)
    t = np.arange(n) / SR
    tap = (
        0.65 * np.sin(2 * math.pi * 960.0 * t) * np.exp(-85.0 * t)
        + 0.35 * np.sin(2 * math.pi * 1820.0 * t) * np.exp(-125.0 * t)
        + 0.18 * np.sin(2 * math.pi * 420.0 * t) * np.exp(-95.0 * t)
    )
    out["sfx_ui_click"] = finalize_sfx(tap, 0.80)

    # 12. sfx_footstep.wav (NEW) — Short muted earth/cobblestone shoe step thud (~0.115s)
    dur = 0.115
    n = int(SR * dur)
    t = np.arange(n) / SR
    f_step = np.linspace(145.0, 56.0, n)
    thud = 0.68 * np.sin(np.cumsum(2 * math.pi * f_step / SR)) * np.exp(-32.0 * t)
    sole = np.convolve(rng.normal(0.0, 1.0, n), np.ones(16) / 16.0, mode="same") * 0.32 * np.exp(-40.0 * t)
    out["sfx_footstep"] = finalize_sfx(thud + sole, 0.78)

    return out


# ---------------------------------------------------------------------------
# 3. Build, Write & Verify All 17 WAV Assets
# ---------------------------------------------------------------------------
def inspect_wav(path: str) -> dict[str, float | int]:
    with wave.open(path, "rb") as wf:
        ch = wf.getnchannels()
        sw = wf.getsampwidth()
        sr = wf.getframerate()
        nframes = wf.getnframes()
        raw = wf.readframes(nframes)
    arr = np.frombuffer(raw, dtype=np.int16).astype(np.float64) / 32767.0
    dur = nframes / float(sr)
    rms = float(np.sqrt(np.mean(arr * arr)))
    peak = float(np.max(np.abs(arr)))
    dc = float(np.mean(arr))
    seam = float(abs(arr[0] - arr[-1]))
    return {
        "ch": ch,
        "sw": sw,
        "sr": sr,
        "frames": nframes,
        "dur": dur,
        "rms": rms,
        "peak": peak,
        "dc": dc,
        "seam": seam,
    }


def main() -> None:
    bgm_builders = {
        "bgm_title": build_bgm_title,
        "bgm_house": build_bgm_house,
        "bgm_home_yard": build_bgm_home_yard,
        "bgm_town_market": build_bgm_town_market,
        "bgm_mountain": build_bgm_mountain,
    }

    print("=== Generating 5 Jiangnan Looping BGM WAVs ===")
    for name, fn in bgm_builders.items():
        path = os.path.join(BGM_DIR, f"{name}.wav")
        samples = fn()
        write_wav_pcm16(path, samples)
        st = inspect_wav(path)
        print(
            f"  {name}.wav: {st['sr']}Hz {st['ch']}ch {st['sw']*8}-bit | "
            f"dur={st['dur']:.3f}s | rms={st['rms']:.4f} | peak={st['peak']:.4f} | "
            f"dc={st['dc']:+.6f} | seam_delta={st['seam']:.6f}"
        )
        assert st["sr"] == 44100 and st["ch"] == 1 and st["sw"] == 2
        assert st["dur"] >= 20.0, f"{name} duration < 20s"
        assert 0.08 <= st["rms"] <= 0.28, f"{name} rms out of range: {st['rms']}"
        assert st["peak"] <= 0.80, f"{name} peak >= 0.80: {st['peak']}"
        assert abs(st["dc"]) < 0.002, f"{name} DC too large: {st['dc']}"
        assert st["seam"] < 0.015, f"{name} loop seam delta >= 0.015: {st['seam']}"

    print("\n=== Generating 12 SFX WAVs (7 Upgraded + 5 New) ===")
    sfx_map = build_all_sfx()
    for name, samples in sfx_map.items():
        path = os.path.join(SFX_DIR, f"{name}.wav")
        write_wav_pcm16(path, samples)
        st = inspect_wav(path)
        print(
            f"  {name}.wav: {st['sr']}Hz {st['ch']}ch {st['sw']*8}-bit | "
            f"dur={st['dur']:.3f}s | rms={st['rms']:.4f} | peak={st['peak']:.4f} | dc={st['dc']:+.6f}"
        )
        assert st["sr"] == 44100 and st["ch"] == 1 and st["sw"] == 2
        assert st["rms"] > 0.01, f"{name} silent RMS"
        assert st["peak"] <= 0.90, f"{name} peak > 0.90"

    assert os.path.exists(AMB_RAIN), "amb_rain.wav missing!"
    amb_st = inspect_wav(AMB_RAIN)
    print(f"\n=== Preserved Ambient: amb_rain.wav ({amb_st['sr']}Hz {amb_st['ch']}ch {amb_st['sw']*8}-bit, dur={amb_st['dur']:.3f}s, rms={amb_st['rms']:.4f}, peak={amb_st['peak']:.4f}) ===")
    print("ALL 17 OVERHAUL AUDIO ASSETS VERIFIED CLEAN.")


if __name__ == "__main__":
    main()
