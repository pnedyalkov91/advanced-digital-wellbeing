#!/usr/bin/env python3
"""Generates the sounds that come with the Advanced Digital Wellbeing widget.

Everything is synthesised from scratch here (noise, sine waves, plucked and bell-like tones,
a reverb made of decaying noise), so the sounds are original works. They are released under
CC0 1.0 (public domain dedication): use them for anything, no attribution needed.

The calm loops are periodic (the reverb is circular), so that a loop has no seam.
Needs numpy, scipy and ffmpeg (with libvorbis). Usage: generate_sounds.py OUTPUT_DIR
"""
import subprocess, sys, os
import numpy as np
from scipy import signal

SR = 32000                      # sample rate: enough for calm music, small files
OUT = sys.argv[1] if len(sys.argv) > 1 else "."
rng = np.random.default_rng(20261223)

def t_axis(seconds):
    return np.arange(int(seconds * SR)) / SR

def normalise(x, peak=0.8):
    return x / (np.max(np.abs(x)) + 1e-9) * peak

def lowpass(x, hz, order=4):
    b, a = signal.butter(order, hz / (SR / 2), "low")
    return signal.lfilter(b, a, x)

def highpass(x, hz, order=2):
    b, a = signal.butter(order, hz / (SR / 2), "high")
    return signal.lfilter(b, a, x)

def circular_lowpass(x, hz):
    """Low-pass through the FFT: periodic, so the end joins the start"""
    f = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (freqs / hz) ** 4)
    return np.fft.irfft(f, len(x))

def circular_reverb(x, seconds=3.0, wet=0.5):
    """Reverb by circular convolution with exponentially decaying noise (loops without a seam)"""
    n = len(x)
    ir_t = np.arange(int(seconds * SR)) / SR
    ir = rng.standard_normal(len(ir_t)) * np.exp(-ir_t * 6.9 / seconds)
    ir = lowpass(ir, 5000, 2)
    ir_full = np.zeros(n)
    ir_full[:len(ir)] = ir[:n]
    ir_full /= np.sqrt(np.sum(ir_full ** 2)) + 1e-9
    y = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(ir_full), n)
    return x * (1 - wet) + y * wet * 1.6

def fade_edges(x, ms=15):
    n = int(SR * ms / 1000)
    x = x.copy()
    x[:n] *= np.linspace(0, 1, n)
    x[-n:] *= np.linspace(1, 0, n)
    return x

def encode(name, x, quality=0):
    raw = os.path.join("/tmp", name + ".f32")
    np.asarray(x, dtype="<f4").tofile(raw)
    out = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", raw,
                    "-c:a", "libvorbis", "-q:a", str(quality), "-metadata", "comment=CC0 1.0, generated for Advanced Digital Wellbeing", out], check=True)
    os.remove(raw)
    print(name, os.path.getsize(out) // 1024, "KB", round(len(x) / SR, 1), "s")

# ── Music (loops) ───────────────────────────────────────────────────────────────

def music_rain(seconds=40):
    n = int(seconds * SR)
    hiss = circular_lowpass(rng.standard_normal(n), 6500)
    hiss = hiss - circular_lowpass(hiss, 500)               # no rumble
    body = circular_lowpass(rng.standard_normal(n), 900) * 0.7
    # slow swell, periodic
    t = t_axis(seconds)
    swell = 0.85 + 0.15 * np.sin(2 * np.pi * t / seconds * 2 + 1.0) * np.sin(2 * np.pi * t / seconds * 3)
    x = (hiss * 0.5 + body) * swell
    # drops: short filtered clicks with a quick decay, placed at random (wrapping round)
    drops = np.zeros(n)
    for _ in range(int(seconds * 14)):
        pos = rng.integers(0, n)
        f = rng.uniform(1800, 4200)
        length = int(0.03 * SR)
        tt = np.arange(length) / SR
        d = np.sin(2 * np.pi * f * tt) * np.exp(-tt * rng.uniform(90, 160)) * rng.uniform(0.05, 0.25)
        idx = (pos + np.arange(length)) % n
        drops[idx] += d
    return normalise(x * 0.6 + drops * 1.0, 0.7)

def pad_voice(freq, seconds, t, detune=(0.0, 0.003, -0.004)):
    v = np.zeros_like(t)
    for d in detune:
        f = freq * (1 + d)
        v += np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * 2 * f * t + 0.5) + 0.12 * np.sin(2 * np.pi * 3 * f * t + 1.1)
    return v / len(detune)

def midi(m):
    return 440.0 * 2 ** ((m - 69) / 12)

def music_pads(seconds=96):
    t = t_axis(seconds)
    chords = [[57, 60, 64, 67], [53, 57, 60, 64], [55, 59, 62, 66 - 1], [52, 55, 59, 62], [57, 60, 64, 67], [50, 57, 60, 65], [53, 57, 60, 64], [52, 56, 59, 64]]   # Am7, Fmaj7, G, Em7, Am7, Dm7, F, E
    seg = seconds / len(chords)
    x = np.zeros_like(t)
    for ci, chord in enumerate(chords):
        centre = (ci + 0.5) * seg
        # a smooth, periodic bump for each chord
        for k in (-1, 0, 1):
            pass
        d = (t - centre + seconds / 2) % seconds - seconds / 2
        env = np.exp(-0.5 * (d / (seg * 0.42)) ** 2)
        for m in chord:
            x += pad_voice(midi(m - 12), seconds, t) * env * 0.5
            x += pad_voice(midi(m), seconds, t, (0.0, 0.002)) * env * 0.25
    # a very slow shimmer
    x *= 1 + 0.08 * np.sin(2 * np.pi * t / seconds * 8)
    x = circular_lowpass(x, 2500)
    x = circular_reverb(normalise(x), 3.5, 0.45)
    return normalise(x, 0.7)

def pluck(freq, length_s, bright=1.0):
    """A soft bell-like pluck: a few partials with their own decay"""
    n = int(length_s * SR)
    tt = np.arange(n) / SR
    y = np.zeros(n)
    for ratio, amp, decay in ((1, 1.0, 2.2), (2.0, 0.35 * bright, 3.5), (3.01, 0.15 * bright, 5.0), (4.2, 0.05 * bright, 8.0)):
        y += amp * np.sin(2 * np.pi * freq * ratio * tt) * np.exp(-tt * decay)
    attack = np.minimum(1, tt / 0.004)
    return y * attack

def music_box(seconds=96):
    n = int(seconds * SR)
    x = np.zeros(n)
    scale = [57, 60, 62, 64, 67, 69, 72, 74, 76]            # A minor pentatonic over two octaves
    step = 60 / 66 / 2                                       # eighth notes at 66 bpm
    steps = int(seconds / step)
    pattern = [0, 2, 4, 2, 5, 4, 2, 1, 0, 3, 4, 6, 5, 4, 2, 3]
    # a quiet bass note under every bar
    bass_notes = [45, 41, 43, 40]
    for i in range(steps):
        pos = int(i * step * SR)
        if rng.random() < 0.16:
            continue                                         # a rest now and then
        idx = pattern[i % len(pattern)]
        idx = max(0, min(len(scale) - 1, idx + int(rng.integers(-1, 2)) * (i // 16 % 2)))
        note = pluck(midi(scale[idx]), 2.8, 1.0) * rng.uniform(0.35, 0.6)
        end = pos + len(note)
        idxs = (pos + np.arange(len(note))) % n
        x[idxs] += note
    bar = step * 8
    for b in range(int(seconds / bar)):
        pos = int(b * bar * SR)
        note = pluck(midi(bass_notes[b % 4]), 4.0, 0.2) * 0.5
        x[(pos + np.arange(len(note))) % n] += note
    x = circular_lowpass(x, 5000)
    x = circular_reverb(normalise(x), 3.0, 0.5)
    return normalise(x, 0.7)

def music_waves(seconds=48):
    n = int(seconds * SR)
    t = t_axis(seconds)
    base = circular_lowpass(rng.standard_normal(n), 700)
    foam = circular_lowpass(rng.standard_normal(n), 3500) - circular_lowpass(rng.standard_normal(n), 1200)
    # waves: periodic swells of different length
    w = 0.5 + 0.5 * np.sin(2 * np.pi * t / seconds * 6 - 1.2)
    w2 = 0.5 + 0.5 * np.sin(2 * np.pi * t / seconds * 4 + 0.7)
    swell = (0.25 + 0.75 * w ** 2) * (0.6 + 0.4 * w2)
    x = base * swell + foam * 0.25 * np.roll(swell, int(0.4 * SR)) ** 2
    return normalise(x, 0.7)

# ── Alarms (short) ──────────────────────────────────────────────────────────────

def bell(freq, length_s, strength=1.0):
    n = int(length_s * SR)
    tt = np.arange(n) / SR
    y = np.zeros(n)
    for ratio, amp, decay in ((0.5, 0.5, 1.2), (1.0, 1.0, 1.6), (2.0, 0.6, 2.2), (2.76, 0.45, 3.0), (5.4, 0.25, 4.5), (8.9, 0.1, 6.0)):
        y += amp * np.sin(2 * np.pi * freq * ratio * tt + ratio) * np.exp(-tt * decay)
    return y * np.minimum(1, tt / 0.002) * strength

def place(x, note, at_s):
    pos = int(at_s * SR)
    x[pos:pos + len(note)] += note[:len(x) - pos]

def alarm_bell():
    x = np.zeros(int(5.5 * SR))
    for k, at in enumerate((0.0, 1.6, 3.2)):
        place(x, bell(660, 2.2), at)
    return fade_edges(normalise(x, 0.85), 30)

def alarm_chime():
    x = np.zeros(int(4.5 * SR))
    for k, m in enumerate((72, 76, 79, 84)):
        place(x, pluck(midi(m), 2.0, 1.4) * 0.8, k * 0.28)
    for k, m in enumerate((72, 76, 79, 84)):
        place(x, pluck(midi(m), 2.0, 1.4) * 0.8, 2.2 + k * 0.28)
    return fade_edges(normalise(circular_reverb(x, 2.0, 0.3), 0.85), 30)

def alarm_beeps():
    x = np.zeros(int(4.0 * SR))
    for rep in range(2):
        for k in range(4):
            at = rep * 2.0 + k * 0.2
            n = int(0.11 * SR)
            tt = np.arange(n) / SR
            beep = (np.sin(2 * np.pi * 1760 * tt) + 0.3 * np.sin(2 * np.pi * 3520 * tt)) * np.minimum(1, np.minimum(tt / 0.005, (0.11 - tt) / 0.01))
            place(x, beep, at)
    return fade_edges(normalise(x, 0.8), 10)

def alarm_clock():
    """The old two-bell alarm clock: a hammer between two bells, rattling quickly"""
    dur = 4.0
    n = int(dur * SR)
    tt = np.arange(n) / SR
    rate = 22.0
    hits = np.zeros(n)
    k = 0
    while k / rate < dur - 0.3:
        note = bell(1450 if k % 2 == 0 else 1830, 0.25, 0.8)
        place(hits, note, k / rate)
        k += 1
    gate = ((tt % 1.5) < 1.0).astype(float)
    gate = lowpass(gate, 30, 1)
    return fade_edges(normalise(hits * (0.3 + gate), 0.85), 30)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    encode("music-rain", music_rain(), 1)
    encode("music-pads", music_pads(), 2)
    encode("music-musicbox", music_box(), 2)
    encode("music-waves", music_waves(), 1)
    encode("alarm-bell", alarm_bell(), 2)
    encode("alarm-chime", alarm_chime(), 2)
    encode("alarm-beeps", alarm_beeps(), 2)
    encode("alarm-clock", alarm_clock(), 2)
