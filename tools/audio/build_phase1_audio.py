#!/usr/bin/env python3
"""Synthesizes clean 44.1kHz 16-bit mono WAV SFX and ambient audio for Phase 1."""
import os
import wave
import math
import numpy as np

SR = 44100
ROOT = "/Users/zhangcong/project/shuangqiao/assets/audio"
os.makedirs(f"{ROOT}/sfx", exist_ok=True)
os.makedirs(f"{ROOT}/amb", exist_ok=True)


def write_wav(path: str, samples: np.ndarray) -> None:
    peak = float(np.max(np.abs(samples)))
    if peak > 0.92:
        samples = samples * (0.92 / peak)
    pcm = np.clip(samples * 32767.0, -32767, 32767).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def env_exp(n: int, decay: float) -> np.ndarray:
    t = np.arange(n, dtype=np.float64) / SR
    return np.minimum(1.0, t / 0.005) * np.exp(-decay * t)


# 1. sfx_coin.wav
dur = 0.36
n = int(SR * dur)
t = np.arange(n) / SR
c1 = np.sin(2 * math.pi * 1318.5 * t) * 0.55 + np.sin(2 * math.pi * 2637.0 * t) * 0.25
c2 = np.zeros(n)
off = int(SR * 0.065)
t2 = t[: n - off]
c2[off:] = (np.sin(2 * math.pi * 1760.0 * t2) * 0.65 + np.sin(2 * math.pi * 3520.0 * t2) * 0.28) * np.exp(-10.5 * t2)
write_wav(f"{ROOT}/sfx/sfx_coin.wav", c1 * env_exp(n, 16.0) + c2)

# 2. sfx_whistle.wav
dur = 0.52
n = int(SR * dur)
t = np.arange(n) / SR
freq = 2480.0 * (1.0 + 0.032 * np.sin(2 * math.pi * 38.0 * t))
phase = np.cumsum(2 * math.pi * freq / SR)
whistle = (np.sin(phase) * 0.65 + np.sin(phase * 2.0) * 0.14) * np.minimum(1.0, t / 0.025) * np.minimum(1.0, (dur - t) / 0.05)
write_wav(f"{ROOT}/sfx/sfx_whistle.wav", whistle)

# 3. sfx_packup.wav
dur = 0.28
n = int(SR * dur)
rng = np.random.default_rng(7)
lp = np.convolve(rng.normal(0.0, 1.0, n), np.ones(18) / 18.0, mode="same")
t = np.arange(n) / SR
thump = np.sin(2 * math.pi * np.linspace(190, 90, n) * t) * 0.45 * np.exp(-18.0 * t)
write_wav(f"{ROOT}/sfx/sfx_packup.wav", lp * 0.45 * env_exp(n, 14.0) + thump)

# 4. sfx_till.wav
dur = 0.24
n = int(SR * dur)
t = np.arange(n) / SR
grit = np.convolve(rng.normal(0.0, 1.0, n), np.ones(10) / 10.0, mode="same") * 0.50 * env_exp(n, 18.0)
dig = np.sin(2 * math.pi * np.linspace(155, 65, n) * t) * 0.55 * env_exp(n, 20.0)
write_wav(f"{ROOT}/sfx/sfx_till.wav", grit + dig)

# 5. sfx_water.wav
dur = 0.34
n = int(SR * dur)
t = np.arange(n) / SR
wn = np.convolve(rng.normal(0.0, 1.0, n), np.ones(8) / 8.0, mode="same")
mod = 0.6 + 0.4 * np.sin(2 * math.pi * 16.0 * t)
drop = np.sin(2 * math.pi * (520 + 240 * np.sin(2 * math.pi * 9 * t)) * t) * 0.22
write_wav(f"{ROOT}/sfx/sfx_water.wav", (wn * 0.48 * mod + drop) * np.minimum(1.0, t / 0.03) * np.exp(-7.5 * t))

# 6. sfx_lottery.wav
dur = 0.48
n = int(SR * dur)
t = np.arange(n) / SR
sig = np.zeros(n)
for idx, f in enumerate([523.25, 659.25, 783.99]):
    s0 = int(SR * idx * 0.085)
    tn = t[: n - s0]
    sig[s0:] += np.sin(2 * math.pi * f * tn) * 0.45 * np.exp(-8.5 * tn)
write_wav(f"{ROOT}/sfx/sfx_lottery.wav", sig)

# 7. sfx_abacus.wav
dur = 0.42
n = int(SR * dur)
sig = np.zeros(n)
for idx, off_s in enumerate([0.0, 0.075, 0.145, 0.23]):
    s0 = int(SR * off_s)
    m = min(int(SR * 0.055), n - s0)
    tk = np.arange(m) / SR
    f0 = 760.0 + idx * 140.0
    sig[s0 : s0 + m] += (np.sin(2 * math.pi * f0 * tk) * 0.6 + np.sin(2 * math.pi * f0 * 1.9 * tk) * 0.3) * np.exp(-65.0 * tk)
write_wav(f"{ROOT}/sfx/sfx_abacus.wav", sig)

# 8. amb_rain.wav
dur = 2.0
n = int(SR * dur)
raw = rng.normal(0.0, 1.0, n)
k = 22
rain = np.convolve(np.concatenate([raw[-k:], raw, raw[:k]]), np.ones(k) / k, mode="same")[k : k + n]
write_wav(f"{ROOT}/amb/amb_rain.wav", rain * 0.28)
print("Synthesized 8 audio files successfully.")