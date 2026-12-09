"""Measure a narration voice: median pitch (Hz), speaking time and pause share.

Usage: python voice_stats.py file.wav [start_sec end_sec]
The WAV should be mono 16-bit (convert first with ffmpeg -ac 1 -ar 24000).
Used to tune the edge-tts voice (rate / pitch) so it matches the user's own narration.
"""
import sys
import wave

import numpy as np


def load(path, t0=None, t1=None):
    with wave.open(path, "rb") as w:
        sr = w.getframerate()
        x = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768
    if t0 is not None:
        x = x[int(t0 * sr):int(t1 * sr)]
    return x, sr


def pitch_track(x, sr, fmin=60, fmax=400):
    win, hop = int(0.04 * sr), int(0.01 * sr)
    out = []
    rms_all = np.sqrt(np.mean(x ** 2)) + 1e-9
    for i in range(0, len(x) - win, hop):
        f = x[i:i + win] * np.hanning(win)
        if np.sqrt(np.mean(f ** 2)) < 0.5 * rms_all:
            continue  # quiet frame
        ac = np.correlate(f, f, "full")[win - 1:]
        lo, hi = int(sr / fmax), int(sr / fmin)
        k = lo + int(np.argmax(ac[lo:hi]))
        if ac[k] > 0.35 * ac[0]:  # voiced enough
            out.append(sr / k)
    return np.array(out)


def main():
    path = sys.argv[1]
    t0, t1 = (float(sys.argv[2]), float(sys.argv[3])) if len(sys.argv) > 3 else (None, None)
    x, sr = load(path, t0, t1)
    f0 = pitch_track(x, sr)
    hop = int(0.02 * sr)
    frames = np.array([np.sqrt(np.mean(x[i:i + hop] ** 2)) for i in range(0, len(x) - hop, hop)])
    silent = np.mean(frames < 0.1 * np.median(frames[frames > 0]) if np.any(frames > 0) else 0)
    print(f"duration={len(x)/sr:.2f}s  median_f0={np.median(f0):.0f}Hz  "
          f"f0_p10={np.percentile(f0,10):.0f}  f0_p90={np.percentile(f0,90):.0f}  "
          f"pause_share={silent:.2f}  rms_db={20*np.log10(np.sqrt(np.mean(x**2))+1e-9):.1f}")


if __name__ == "__main__":
    main()
