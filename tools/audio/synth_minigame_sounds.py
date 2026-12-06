"""Sons dos minijogos do bar fechado, sintetizados aqui (sem direitos de terceiros).

    py tools/audio/synth_minigame_sounds.py

Grava assets/audio/<nome>.wav (44,1 kHz, mono). Os nomes estão em SOUNDS de
scripts/systems/audio_manager.gd. Cada som é feito de senoides com decaimento (o "corpo"
do choque) e ruído filtrado (ar, sisal, suco), com uma semente fixa: rodar de novo
gera os mesmos arquivos.
"""
import os
import wave

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio")
rng = np.random.default_rng(7)


def t_axis(sec):
    return np.arange(int(sec * RATE)) / RATE


def tone(freq, sec, decay, phase=0.0):
    t = t_axis(sec)
    return np.sin(2 * np.pi * freq * t + phase) * np.exp(-t / decay)


def noise(sec):
    return rng.standard_normal(int(sec * RATE))


def band(x, lo, hi):
    """Filtro passa-faixa pela FFT (suave nas bordas)."""
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    spec = np.fft.rfft(x)
    w = 1 / (1 + ((f - (lo + hi) / 2) / ((hi - lo) / 2)) ** 6)
    return np.fft.irfft(spec * w, len(x))


def env(sec, attack, release):
    t = t_axis(sec)
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    return a * np.exp(-t / release)


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def at(x, sec):
    return np.concatenate([np.zeros(int(sec * RATE)), x])


def save(name, x, peak=0.85):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    fade = min(len(x), int(0.005 * RATE))
    x[-fade:] *= np.linspace(1, 0, fade)
    data = (x * 32767).astype(np.int16)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())
    print("ok", os.path.normpath(path))


def clack(sec=0.09, pitch=1.0):
    """Bola contra bola: estalo curto e agudo de resina."""
    body = sum(tone(f * pitch, sec, d) * g for f, d, g in
               [(2350, 0.012, 1.0), (3720, 0.008, 0.6), (5900, 0.005, 0.35), (1250, 0.02, 0.25)])
    click = band(noise(0.004), 3000, 12000) * 0.8
    return mix(body, click)


def pool_clack():
    return clack()


def pool_cue():
    # sola de couro na bola: toque abafado + o estalo da bola branca saindo
    knock = sum(tone(f, 0.12, d) * g for f, d, g in [(640, 0.025, 1.0), (1180, 0.012, 0.5), (300, 0.04, 0.4)])
    puff = band(noise(0.03), 400, 3000) * env(0.03, 0.001, 0.008) * 0.6
    return mix(knock, puff, at(clack(pitch=0.92) * 0.55, 0.004))


def pool_cushion():
    thump = sum(tone(f, 0.18, d) * g for f, d, g in [(110, 0.05, 1.0), (230, 0.03, 0.6), (520, 0.015, 0.25)])
    rub = band(noise(0.1), 150, 1200) * env(0.1, 0.002, 0.025) * 0.5
    return mix(thump, rub)


def pool_pocket():
    # cai no copo de couro e rola pela canaleta, batendo nas outras
    drop = sum(tone(f, 0.3, d) * g for f, d, g in [(85, 0.09, 1.0), (170, 0.05, 0.5), (420, 0.02, 0.2)])
    roll = band(noise(0.7), 80, 700) * env(0.7, 0.05, 0.25) * 0.35
    taps = [at(clack(0.06, 0.75 + 0.1 * k) * (0.35 - 0.08 * k), 0.18 + 0.13 * k) for k in range(3)]
    return mix(drop, roll, *taps)


def dart_throw():
    sec = 0.32
    t = t_axis(sec)
    x = noise(sec)
    # assovio do ar subindo de tom (filtro que anda)
    out = np.zeros_like(x)
    chunks = 16
    n = len(x) // chunks
    for k in range(chunks):
        lo = 700 + 1800 * k / chunks
        seg = band(x[k * n:(k + 1) * n + 200], lo, lo * 2.2)[:n]
        out[k * n:k * n + len(seg)] = seg
    shape = np.sin(np.pi * np.clip(t / sec, 0, 1)) ** 2
    return out * shape


def dart_hit():
    # a ponta entra no sisal: baque seco grave + o estalo do metal
    thud = sum(tone(f, 0.2, d) * g for f, d, g in [(150, 0.045, 1.0), (310, 0.02, 0.5)])
    tick = sum(tone(f, 0.08, d) * g for f, d, g in [(2900, 0.01, 0.4), (4400, 0.006, 0.25)])
    fiber = band(noise(0.05), 800, 5000) * env(0.05, 0.0005, 0.01) * 0.5
    wobble = tone(38, 0.25, 0.08) * (1 + 0.5 * np.sin(2 * np.pi * 18 * t_axis(0.25))) * 0.2
    return mix(thud, tick, fiber, wobble)


def knife_slash():
    sec = 0.2
    t = t_axis(sec)
    x = noise(sec)
    out = np.zeros_like(x)
    chunks = 10
    n = len(x) // chunks
    for k in range(chunks):
        lo = 2500 + 3500 * k / chunks
        seg = band(x[k * n:(k + 1) * n + 200], lo, lo * 1.8)[:n]
        out[k * n:k * n + len(seg)] = seg
    shape = (t / sec) ** 0.5 * np.exp(-((t - 0.07) / 0.06) ** 2)
    ring = tone(5200, sec, 0.05) * 0.05
    return mix(out * shape, ring)


def lime_squish():
    # casca rasgando + o suco espirrando em gotinhas
    tear = band(noise(0.06), 600, 4000) * env(0.06, 0.001, 0.015)
    juice = band(noise(0.3), 1500, 7000) * env(0.3, 0.01, 0.08) * 0.35
    pops = []
    for k in range(7):
        f0 = rng.uniform(500, 1100)
        t = t_axis(0.03)
        chirp = np.sin(2 * np.pi * (f0 * t + 9000 * t * t)) * np.exp(-t / 0.008)
        pops.append(at(chirp * rng.uniform(0.2, 0.45), rng.uniform(0.01, 0.22)))
    return mix(tear, juice, *pops)


def chili_burn():
    # chiado de pimenta na chapa
    sec = 0.7
    t = t_axis(sec)
    hiss = band(noise(sec), 3000, 10000)
    crackle = (rng.random(len(t)) < 0.004) * rng.uniform(-1, 1, len(t)) * 4
    return (hiss * 0.5 + band(crackle, 1500, 9000)) * env(sec, 0.01, 0.3)


def lime_toss():
    # limão jogado para cima: assopro curto e grave
    sec = 0.18
    t = t_axis(sec)
    return band(noise(sec), 250, 900) * np.sin(np.pi * t / sec) ** 2


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for fn in (pool_clack, pool_cue, pool_cushion, pool_pocket, dart_throw, dart_hit, knife_slash, lime_squish,
               chili_burn, lime_toss):
        save(fn.__name__, fn())
