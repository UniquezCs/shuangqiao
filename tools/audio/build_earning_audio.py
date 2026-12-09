#!/usr/bin/env python3
"""Deterministic 1990s Jiangnan earning-activities BGM & SFX synthesizer.

Generates 1 seamless looping BGM WAV (`bgm_brick_yard.wav`) and 8 crisp SFX WAVs
(`sfx_slingshot`, `sfx_hunt_hit`, `sfx_trap_snap`, `sfx_cast_line`, `sfx_splash`,
`sfx_fish_catch`, `sfx_brick_hit`, `sfx_brick_pay`) at 44,100 Hz, 16-bit mono PCM.
Preserves tools/audio/build_overhaul_audio.py assets untouched.
"""

from __future__ import annotations

import math
import os
import sys
import numpy as np

AUDIO_DIR = os.path.dirname(os.path.abspath(__file__))
if AUDIO_DIR not in sys.path:
    sys.path.insert(0, AUDIO_DIR)

from build_overhaul_audio import (  # noqa: E402
    SR,
    BGM_DIR,
    SFX_DIR,
    add_circular,
    finalize_bgm,
    finalize_sfx,
    inspect_wav,
    note_hz,
    quantize_loop_hz,
    synth_dizi,
    synth_guzheng,
    synth_piano_bell,
    synth_shaker,
    synth_woodblock,
    write_wav_pcm16,
)


def build_bgm_brick_yard() -> np.ndarray:
    """80 BPM, 4/4, 8 bars (24.000s), cheerful industrious C major pentatonic (C, D, E, G, A)."""
    bpm = 80
    bars = 8
    sixteenth = (SR * 60) // (bpm * 4)  # 8268.75 -> 8268
    bar = sixteenth * 16                 # 132288
    n = bar * bars                       # 1058304 (~23.998s)
    dur_sec = n / SR
    buf = np.zeros(n, dtype=np.float64)
    rng = np.random.default_rng(199808)

    chords = [
        ("C3", ["C4", "G4", "C5", "E5"]),
        ("A2", ["A3", "E4", "A4", "C5"]),
        ("F2", ["F3", "C4", "F4", "A4"]),
        ("G2", ["G3", "D4", "G4", "B4"]),
        ("C3", ["C4", "G4", "D5", "E5"]),
        ("E2", ["E3", "B3", "E4", "G4"]),
        ("F2", ["F3", "C4", "G4", "A4"]),
        ("G2", ["G3", "D4", "G4", "D5"]),
    ]

    t_all = np.arange(n, dtype=np.float64) / SR
    f_drone = quantize_loop_hz(note_hz("C2"), dur_sec)
    f_fifth = quantize_loop_hz(note_hz("G2"), dur_sec)
    lfo_hz = quantize_loop_hz(0.25, dur_sec)
    pad = (0.05 * np.sin(2.0 * math.pi * f_drone * t_all) + 0.025 * np.sin(2.0 * math.pi * f_fifth * t_all)) * (
        0.86 + 0.14 * np.sin(2.0 * math.pi * lfo_hz * t_all)
    )

    arp_pattern = [0, 2, 1, 3, 0, 2, 3, 1]
    for b_idx, (bass_n, arp_notes) in enumerate(chords):
        b_start = b_idx * bar
        add_circular(buf, b_start, synth_piano_bell(note_hz(bass_n), 1.8, amp=0.22))
        add_circular(buf, b_start + 8 * sixteenth, synth_piano_bell(note_hz(bass_n) * 2.0, 1.1, amp=0.14))
        # Brisk steady 1990s factory courtyard woodblock & shaker groove
        for beat in range(4):
            add_circular(buf, b_start + beat * 4 * sixteenth, synth_woodblock(760.0 if beat % 2 == 0 else 940.0, amp=0.11))
            add_circular(buf, b_start + (beat * 4 + 2) * sixteenth, synth_shaker(rng, amp=0.05))
        for step_idx, note_slot in enumerate(arp_pattern):
            s_idx = b_start + step_idx * 2 * sixteenth
            add_circular(buf, s_idx, synth_guzheng(note_hz(arp_notes[note_slot]), 0.78, amp=0.19, bright=0.92))

    melody = [
        (0, 0, "E5", 4), (0, 4, "G5", 4), (0, 8, "A5", 4), (0, 12, "G5", 4),
        (1, 0, "E5", 6), (1, 6, "D5", 2), (1, 8, "C5", 8),
        (2, 0, "A4", 4), (2, 4, "C5", 4), (2, 8, "D5", 4), (2, 12, "E5", 4),
        (3, 0, "G5", 10), (3, 12, "E5", 4),
        (4, 0, "C5", 4), (4, 4, "D5", 4), (4, 8, "E5", 4), (4, 12, "G5", 4),
        (5, 0, "A5", 6), (5, 6, "G5", 2), (5, 8, "E5", 8),
        (6, 0, "D5", 4), (6, 4, "E5", 4), (6, 8, "C5", 4), (6, 12, "A4", 4),
        (7, 0, "C5", 12), (7, 12, "D5", 4),
    ]
    for b_idx, st16, n_name, l16 in melody:
        start = b_idx * bar + st16 * sixteenth
        dur = l16 * sixteenth / SR
        add_circular(buf, start, synth_dizi(note_hz(n_name), dur, amp=0.22, vibrato_hz=5.4, rng=rng))

    return finalize_bgm(buf, target_peak=0.75, bass_pad=pad)


def build_earning_sfx() -> dict[str, np.ndarray]:
    rng = np.random.default_rng(20261205)
    out: dict[str, np.ndarray] = {}

    # 1. sfx_slingshot — Elastic rubber snap + whistling stone zip (~0.18s)
    dur = 0.18
    n = int(SR * dur)
    t = np.arange(n) / SR
    f_twang = 280.0 + 360.0 * np.exp(-28.0 * t)
    twang = 0.55 * np.sin(np.cumsum(2.0 * math.pi * f_twang / SR)) * np.exp(-24.0 * t)
    f_zip = np.linspace(1100.0, 420.0, n)
    zips = 0.35 * np.sin(np.cumsum(2.0 * math.pi * f_zip / SR)) * np.exp(-16.0 * t)
    out["sfx_slingshot"] = finalize_sfx(twang + zips, 0.84)

    # 2. sfx_hunt_hit — Crisp pebble thwack + game catch confirm chime (~0.28s)
    dur = 0.28
    n = int(SR * dur)
    t = np.arange(n) / SR
    thwack = (0.65 * np.sin(2.0 * math.pi * 240.0 * t) + 0.3 * np.convolve(rng.normal(0.0, 1.0, n), np.ones(4) / 4.0, mode="same")) * np.exp(-52.0 * t)
    s0 = int(SR * 0.06)
    tc = t[: n - s0]
    ping = np.zeros(n)
    ping[s0:] = (0.48 * np.sin(2.0 * math.pi * 880.0 * tc) + 0.22 * np.sin(2.0 * math.pi * 1318.5 * tc)) * np.exp(-14.0 * tc)
    out["sfx_hunt_hit"] = finalize_sfx(thwack + ping, 0.86)

    # 3. sfx_trap_snap — Sharp bamboo cage trigger clack (~0.16s)
    dur = 0.16
    n = int(SR * dur)
    t = np.arange(n) / SR
    snap1 = 0.72 * np.sin(2.0 * math.pi * 1120.0 * t) * np.exp(-75.0 * t)
    s1 = int(SR * 0.035)
    t2 = t[: n - s1]
    snap2 = np.zeros(n)
    snap2[s1:] = (0.68 * np.sin(2.0 * math.pi * 640.0 * t2) + 0.35 * rng.normal(0.0, 1.0, len(t2))) * np.exp(-65.0 * t2)
    out["sfx_trap_snap"] = finalize_sfx(snap1 + snap2, 0.85)

    # 4. sfx_cast_line — Swish bamboo cast + tiny cork plop (~0.32s)
    dur = 0.32
    n = int(SR * dur)
    t = np.arange(n) / SR
    whoosh = np.convolve(rng.normal(0.0, 1.0, n), np.ones(12) / 12.0, mode="same") * 0.48 * np.exp(-18.0 * t)
    f_whip = np.linspace(380.0, 960.0, int(SR * 0.14))
    whip = np.zeros(n)
    whip[: len(f_whip)] = 0.28 * np.sin(np.cumsum(2.0 * math.pi * f_whip / SR)) * np.exp(-12.0 * t[: len(f_whip)])
    s_plop = int(SR * 0.19)
    tp = t[: n - s_plop]
    f_plop = 320.0 + 480.0 * (1.0 - np.exp(-38.0 * tp))
    plop = np.zeros(n)
    plop[s_plop:] = 0.65 * np.sin(np.cumsum(2.0 * math.pi * f_plop / SR)) * np.exp(-26.0 * tp)
    out["sfx_cast_line"] = finalize_sfx(whoosh + whip + plop, 0.84)

    # 5. sfx_splash — Lively water splash bite alert (~0.35s)
    dur = 0.35
    n = int(SR * dur)
    t = np.arange(n) / SR
    raw_w = rng.normal(0.0, 1.0, n)
    lp_w = np.convolve(raw_w, np.ones(8) / 8.0, mode="same")
    splash = lp_w * 0.72 * np.minimum(1.0, t / 0.012) * np.exp(-10.5 * t)
    bub = 0.35 * np.sin(2.0 * math.pi * (520.0 + 260.0 * np.sin(24.0 * t)) * t) * np.exp(-14.0 * t)
    out["sfx_splash"] = finalize_sfx(splash + bub, 0.85)

    # 6. sfx_fish_catch — Joyful ascending guzheng/bell arpeggio G5->B5->D6->G6 (~0.52s)
    dur = 0.52
    n = int(SR * dur)
    sig = np.zeros(n)
    for idx, hz in enumerate([783.99, 987.77, 1174.66, 1567.98]):
        s0 = int(SR * idx * 0.068)
        tn = np.arange(n - s0) / SR
        sig[s0:] += (0.50 * np.sin(2.0 * math.pi * hz * tn) + 0.18 * np.sin(2.0 * math.pi * hz * 2.0 * tn)) * np.exp(-7.5 * tn)
    out["sfx_fish_catch"] = finalize_sfx(sig, 0.86)

    # 7. sfx_brick_hit — Crisp clay-brick clack + rhythm confirm tone (~0.18s)
    dur = 0.18
    n = int(SR * dur)
    t = np.arange(n) / SR
    clack = (0.68 * np.sin(2.0 * math.pi * 680.0 * t) + 0.34 * np.sin(2.0 * math.pi * 1190.0 * t)) * np.exp(-46.0 * t)
    chime = 0.28 * np.sin(2.0 * math.pi * 1046.5 * t) * np.exp(-16.0 * t)
    out["sfx_brick_hit"] = finalize_sfx(clack + chime, 0.84)

    # 8. sfx_brick_pay — Warm hearty wage-envelope brass chime C5->E5->G5->C6 (~0.50s)
    dur = 0.50
    n = int(SR * dur)
    sig = np.zeros(n)
    for idx, hz in enumerate([523.25, 659.25, 783.99, 1046.50]):
        s0 = int(SR * idx * 0.065)
        tn = np.arange(n - s0) / SR
        sig[s0:] += (0.52 * np.sin(2.0 * math.pi * hz * tn) + 0.22 * np.sin(2.0 * math.pi * hz * 2.0 * tn)) * np.exp(-8.2 * tn)
    out["sfx_brick_pay"] = finalize_sfx(sig, 0.86)

    return out


def main() -> None:
    os.makedirs(BGM_DIR, exist_ok=True)
    os.makedirs(SFX_DIR, exist_ok=True)

    bgm_path = os.path.join(BGM_DIR, "bgm_brick_yard.wav")
    write_wav_pcm16(bgm_path, build_bgm_brick_yard())
    bst = inspect_wav(bgm_path)
    print(f"bgm_brick_yard.wav: {bst['sr']}Hz dur={bst['dur']:.3f}s rms={bst['rms']:.4f} peak={bst['peak']:.4f} seam={bst['seam']:.6f}")
    assert bst["sr"] == 44100 and bst["ch"] == 1 and bst["sw"] == 2
    assert bst["dur"] >= 20.0 and 0.08 <= bst["rms"] <= 0.28 and bst["peak"] <= 0.80 and bst["seam"] < 0.015

    sfx_map = build_earning_sfx()
    for name, samples in sfx_map.items():
        p = os.path.join(SFX_DIR, f"{name}.wav")
        write_wav_pcm16(p, samples)
        st = inspect_wav(p)
        print(f"  {name}.wav: {st['sr']}Hz dur={st['dur']:.3f}s rms={st['rms']:.4f} peak={st['peak']:.4f}")
        assert st["sr"] == 44100 and st["ch"] == 1 and st["sw"] == 2
        assert st["rms"] > 0.01 and st["peak"] <= 0.90

    print("ALL 9 EARNING AUDIO ASSETS VERIFIED CLEAN.")


if __name__ == "__main__":
    main()
