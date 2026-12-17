#!/usr/bin/env python3
"""Aetherclock audio pipeline.

Builds REAPER projects for every sound effect and music loop from code-defined
compositions (layered ReaSynth instruments, noise beds, JS filters, delay and
reverb), renders them with REAPER, then masters with ffmpeg:

  * SFX     -> assets/audio/sfx/<name>.wav   (48 kHz stereo 16-bit, LUFS normalised)
  * Music   -> assets/audio/music/<name>.ogg (48 kHz stereo, tail-wrapped seamless loop)

Usage:
  python3 tools/audio/build_audio.py            # build everything
  python3 tools/audio/build_audio.py --only buy,ascend
  python3 tools/audio/build_audio.py --keep-raw

REAPER is run under xvfb-run so no window ever opens on the user's display.
"""
import argparse
import json
import math
import os
import re
import shutil
import signal
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SFX_OUT = ROOT / "assets" / "audio" / "sfx"
MUSIC_OUT = ROOT / "assets" / "audio" / "music"
WORK = Path("/tmp/opencode/reaper/audio_build")
NOISE = WORK / "noise"
REAPER = Path.home() / ".local/opt/reaper_linux_x86_64/REAPER/reaper"
CFG = Path("/tmp/opencode/reaper/probe.ini")

# ---------------------------------------------------------------------------
#  ReaSynth patches (parameter indices from the REAPER 7.86 probe)
#  0 attack, 1 release, 2 square, 3 saw, 4 triangle, 5 volume, 6 decay,
#  7 extra sine, 8 extra sine tuning, 9 sustain, 10 pulse width, 11 detune
# ---------------------------------------------------------------------------
PATCHES = {
    "bell":  {0: 0.001, 1: 0.50, 2: 0.0, 3: 0.0, 4: 0.10, 5: 0.66, 6: 0.42, 7: 0.42, 8: 0.50, 9: 0.0, 10: 1.0, 11: 0.50},
    "glass": {0: 0.001, 1: 0.68, 2: 0.0, 3: 0.0, 4: 0.28, 5: 0.56, 6: 0.55, 7: 0.60, 8: 0.50, 9: 0.0, 10: 1.0, 11: 0.52},
    "pluck": {0: 0.003, 1: 0.24, 2: 0.04, 3: 0.0, 4: 0.78, 5: 0.64, 6: 0.22, 7: 0.15, 8: 0.50, 9: 0.0, 10: 1.0, 11: 0.50},
    "pad":   {0: 0.55, 1: 0.85, 2: 0.0, 3: 0.13, 4: 0.45, 5: 0.42, 6: 0.60, 7: 0.18, 8: 0.50, 9: 1.10, 10: 1.0, 11: 0.56},
    "choir": {0: 0.95, 1: 1.00, 2: 0.0, 3: 0.17, 4: 0.36, 5: 0.38, 6: 0.60, 7: 0.15, 8: 0.50, 9: 1.30, 10: 1.0, 11: 0.58},
    "bass":  {0: 0.012, 1: 0.28, 2: 0.0, 3: 0.0, 4: 0.22, 5: 0.58, 6: 0.30, 7: 0.90, 8: 0.50, 9: 0.65, 10: 1.0, 11: 0.50},
    "lead":  {0: 0.018, 1: 0.36, 2: 0.0, 3: 0.14, 4: 0.52, 5: 0.50, 6: 0.26, 7: 0.20, 8: 0.50, 9: 0.45, 10: 1.0, 11: 0.52},
    "organ": {0: 0.012, 1: 0.22, 2: 0.15, 3: 0.0, 4: 0.42, 5: 0.42, 6: 0.20, 7: 0.25, 8: 0.50, 9: 1.20, 10: 1.0, 11: 0.53},
}

NOTE_TABLE = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6,
              "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def n(name: str) -> int:
    """'A4' -> 69, 'C#5' -> 73."""
    m = re.match(r"^([A-G][#b]?)(-?\d)$", name)
    if not m:
        raise ValueError(f"bad note {name}")
    return 12 * (int(m.group(2)) + 1) + NOTE_TABLE[m.group(1)]


def db_lin(db: float) -> float:
    return 10.0 ** (db / 20.0)


# ---------------------------------------------------------------------------
#  FX helpers
# ---------------------------------------------------------------------------
def fx_verb(wet=0.30, room=0.62, damp=0.48, dry=1.0, width=1.0, hipass=0.0, lowpass=1.0):
    return {"name": "ReaVerbate", "params": {0: wet, 1: dry, 2: room, 3: damp, 4: width, 6: lowpass, 7: hipass}}


def fx_delay(ms=300.0, fb=-9.0, wet=-8.0, dry=0.0):
    return {"name": "JS: delay/delay", "params": {0: ms, 1: fb, 2: 0.0, 3: wet, 4: dry}}


def fx_eq(low=0.0, lowf=200.0, mid=0.0, midf=2000.0, high=0.0, out=0.0):
    return {"name": "JS: loser/3BandEQ", "params": {0: low, 1: lowf, 2: mid, 3: midf, 4: high, 5: out}}


def fx_lp(freq=1200.0, res=0.72):
    return {"name": "JS: filters/resonantlowpass", "params": {0: freq, 1: res}}


def fx_sweep(f1, f2, secs, res=0.68):
    return {"name": "JS: filters/sweepinglowpass", "params": {0: f1, 1: f2, 2: secs, 3: res}}


# ---------------------------------------------------------------------------
#  Job model
# ---------------------------------------------------------------------------
class Job:
    def __init__(self, name, bpm=120.0, loop_len=None, tail=0.0, stem=None):
        self.name = name
        self.stem = stem or name  # unique file stem (music_ascend vs sfx ascend)
        self.bpm = float(bpm)
        self.loop_len = loop_len
        self.tail = tail
        self.tracks = []

    def track(self, name, db=0.0, pan=0.0, fx=None):
        t = Track(self, name, db, pan, fx or [])
        self.tracks.append(t)
        return t

    def instrument(self, name, patch, db=0.0, pan=0.0, delay=None, verb=None, eq=None, lp=None, sweep=None, extra_fx=None):
        fx = [{"name": "ReaSynth", "params": dict(PATCHES[patch])}]
        if eq:
            fx.append(eq if isinstance(eq, dict) and "name" in eq else fx_eq(**eq))
        if lp:
            fx.append(fx_lp(*lp))
        if sweep:
            fx.append(sweep if isinstance(sweep, dict) and "name" in sweep else fx_sweep(*sweep))
        if delay:
            fx.append(delay if isinstance(delay, dict) and "name" in delay else fx_delay(**delay))
        if verb:
            fx.append(verb if isinstance(verb, dict) and "name" in verb else fx_verb(**verb))
        if extra_fx:
            fx.extend(extra_fx)
        return self.track(name, db, pan, fx)

    def noise_track(self, name, db=0.0, pan=0.0, sweep=None, lp=None, eq=None, verb=None, delay=None):
        fx = []
        if eq:
            fx.append(eq if isinstance(eq, dict) and "name" in eq else fx_eq(**eq))
        if lp:
            fx.append(fx_lp(*lp))
        if sweep:
            fx.append(sweep if isinstance(sweep, dict) and "name" in sweep else fx_sweep(*sweep))
        if delay:
            fx.append(delay if isinstance(delay, dict) and "name" in delay else fx_delay(**delay))
        if verb:
            fx.append(verb if isinstance(verb, dict) and "name" in verb else fx_verb(**verb))
        return self.track(name, db, pan, fx)


class Track:
    def __init__(self, job, name, db, pan, fx):
        self.job = job
        self.name = name
        self.db = db
        self.pan = pan
        self.fx = fx
        self.items = []

    def _spb(self):
        return 60.0 / self.job.bpm

    def notes(self, t, notes, tail=0.0, length=None, vel_scale=1.0):
        """notes: iterable of (start_sec, dur_sec, pitch, velocity) relative to t."""
        spb = self._spb()
        mx = 0.0
        ev = []
        for s, d, p, v in notes:
            mx = max(mx, s + d)
            ev.append([round(s / spb, 5), round(max(d, 0.01) / spb, 5), int(p), int(max(1, min(127, v * vel_scale)))])
        if not ev:
            return self
        if length is None:
            length = mx + tail
        self.items.append({"kind": "midi", "start": round(t, 5), "length": round(length, 5), "notes": ev})
        return self

    def sample(self, path, t, length, fadein=0.0, fadeout=0.0, vol=1.0):
        self.items.append({"kind": "audio", "path": str(path), "start": round(t, 5), "length": round(length, 5),
                           "fadein": round(fadein, 5), "fadeout": round(fadeout, 5), "vol": round(vol, 4)})
        return self


def noise(kind="white", secs=4.0, amp=0.8):
    NOISE.mkdir(parents=True, exist_ok=True)
    p = NOISE / f"{kind}_{secs:g}s.wav"
    if not p.exists():
        subprocess.run([
            "ffmpeg", "-v", "error", "-y", "-f", "lavfi",
            "-i", f"anoisesrc=color={kind}:duration={secs}:sample_rate=48000:amplitude={amp}",
            "-ac", "2", "-c:a", "pcm_s24le", str(p),
        ], check=True)
    return p


# ===========================================================================
#  SOUND EFFECTS
# ===========================================================================

def sfx_wind(variant):
    specs = [
        (0.26, 320, 2400, 0.045, 0.16, n("D5"), n("A3"), 1),
        (0.30, 420, 3100, 0.055, 0.19, n("E5"), n("B3"), 2),
        (0.24, 260, 1700, 0.040, 0.15, n("G5"), n("D3"), 3),
        (0.28, 380, 2100, 0.050, 0.17, n("A5"), n("E3"), 4),
    ]
    dur, f1, f2, fi, fo, pitch, body, idx = specs[variant - 1]
    j = Job(f"wind_{idx}", bpm=120.0)
    nz = j.noise_track("Air", db=-11.0, pan=-0.12 if idx % 2 else 0.12,
                       sweep=(f1, f2, dur * 0.9), eq={"low": -10.0, "mid": 2.5, "high": -4.0, "out": 0.0},
                       verb={"wet": 0.14, "room": 0.45, "damp": 0.6})
    nz.sample(noise("pink"), 0.0, dur, fadein=fi, fadeout=fo)
    tone = j.instrument("Shimmer", "glass", db=-17.0, pan=0.1, verb={"wet": 0.28, "room": 0.55})
    tone.notes(0.01, [(0.0, 0.05, pitch, 82), (0.045, 0.12, pitch + 12, 46)], tail=0.25)
    body_t = j.instrument("Body", "pluck", db=-17.0, pan=-0.05, lp=(900, 0.6))
    body_t.notes(0.0, [(0.0, 0.08, body, 78)], tail=0.14)
    return j


def sfx_crit():
    j = Job("crit", bpm=120.0)
    b = j.instrument("Chime", "glass", db=-7.0, pan=0.05, delay=fx_delay(ms=185, fb=-11, wet=-10), verb={"wet": 0.36, "room": 0.66})
    b.notes(0.0, [(0.0, 0.10, n("A5"), 110), (0.035, 0.10, n("E6"), 100), (0.07, 0.14, n("A6"), 96),
                  (0.18, 0.30, n("E7"), 52)], tail=1.0)
    l = j.instrument("Bell", "bell", db=-9.0, pan=-0.12, verb={"wet": 0.34, "room": 0.62})
    l.notes(0.0, [(0.0, 0.18, n("A4"), 100), (0.04, 0.30, n("E5"), 84)], tail=1.2)
    s = j.noise_track("Sparkle", db=-20.0, pan=0.18, sweep=(2400, 9000, 0.35), eq={"low": -20.0, "high": 3.0}, verb={"wet": 0.3, "room": 0.5})
    s.sample(noise("white"), 0.0, 0.42, fadein=0.015, fadeout=0.33)
    th = j.instrument("Thump", "bass", db=-10.0, lp=(220, 0.6))
    th.notes(0.0, [(0.0, 0.12, n("D3"), 92)], tail=0.25)
    return j


def sfx_echo():
    j = Job("echo", bpm=120.0)
    t = j.instrument("Echo", "glass", db=-8.0, delay=fx_delay(ms=300, fb=-7, wet=-3), verb={"wet": 0.3, "room": 0.6})
    t.notes(0.0, [(0.0, 0.12, n("D6"), 96), (0.16, 0.14, n("A6"), 82)], tail=1.0)
    return j


def sfx_buy():
    j = Job("buy", bpm=120.0)
    p = j.instrument("Pluck", "pluck", db=-8.0, pan=-0.06, delay=fx_delay(ms=120, fb=-13, wet=-12), verb={"wet": 0.2, "room": 0.5})
    p.notes(0.0, [(0.0, 0.10, n("D5"), 106), (0.065, 0.14, n("A5"), 96)], tail=0.35)
    g = j.instrument("Coin", "glass", db=-12.0, pan=0.12, verb={"wet": 0.3, "room": 0.55})
    g.notes(0.0, [(0.03, 0.08, n("E6"), 82), (0.10, 0.20, n("A6"), 66)], tail=0.6)
    return j


def sfx_buy_big():
    j = Job("buy_big", bpm=120.0)
    ch = j.instrument("Chord", "pad", db=-7.0, pan=0.0, verb={"wet": 0.32, "room": 0.62})
    ch.notes(0.0, [(0.0, 0.75, n("D4"), 92), (0.0, 0.75, n("A4"), 88), (0.02, 0.75, n("D5"), 86), (0.04, 0.75, n("F5"), 80)], tail=1.1)
    b = j.instrument("Bass", "bass", db=-6.0, lp=(500, 0.6))
    b.notes(0.0, [(0.0, 0.22, n("D2"), 104), (0.14, 0.30, n("D3"), 80)], tail=0.5)
    gl = j.instrument("Glass", "glass", db=-10.0, pan=0.16, delay=fx_delay(ms=240, fb=-10, wet=-9), verb={"wet": 0.34, "room": 0.6})
    gl.notes(0.02, [(0.0, 0.12, n("A5"), 94), (0.08, 0.12, n("D6"), 88), (0.16, 0.20, n("F6"), 76)], tail=1.1)
    s = j.noise_track("Shine", db=-20.0, pan=-0.1, sweep=(1200, 6500, 0.6), eq={"low": -16.0, "high": 2.0}, verb={"wet": 0.3, "room": 0.5})
    s.sample(noise("white"), 0.0, 0.75, fadein=0.05, fadeout=0.55)
    return j


def sfx_node():
    j = Job("node", bpm=120.0)
    b = j.instrument("Bell", "bell", db=-7.0, pan=0.0, verb={"wet": 0.34, "room": 0.62})
    b.notes(0.0, [(0.0, 0.14, n("A5"), 100), (0.025, 0.24, n("E6"), 82)], tail=1.1)
    g = j.instrument("Glass", "glass", db=-14.0, pan=0.15)
    g.notes(0.0, [(0.03, 0.12, n("A6"), 60)], tail=0.6)
    return j


def sfx_node_max():
    j = Job("node_max", bpm=120.0)
    g = j.instrument("Glass", "glass", db=-7.0, pan=0.04, delay=fx_delay(ms=210, fb=-10, wet=-10), verb={"wet": 0.34, "room": 0.64})
    g.notes(0.0, [(0.0, 0.10, n("A5"), 104), (0.06, 0.10, n("C6"), 100), (0.12, 0.10, n("E6"), 98),
                  (0.18, 0.22, n("A6"), 94), (0.30, 0.30, n("E7"), 50)], tail=1.0)
    p = j.instrument("Pad", "pad", db=-14.0, verb={"wet": 0.3, "room": 0.6})
    p.notes(0.0, [(0.0, 0.50, n("A3"), 80), (0.0, 0.50, n("E4"), 76)], tail=1.0)
    return j


def sfx_error():
    j = Job("error", bpm=120.0)
    th = j.instrument("Thud", "bass", db=-7.0, lp=(320, 0.65))
    th.notes(0.0, [(0.0, 0.14, n("D2"), 108), (0.10, 0.16, n("Ab2"), 70)], tail=0.28)
    d = j.instrument("Dissonance", "pluck", db=-13.0, lp=(1400, 0.6))
    d.notes(0.0, [(0.0, 0.10, n("A4"), 82), (0.0, 0.10, n("Eb5"), 74)], tail=0.2)
    return j


def sfx_refund():
    j = Job("refund", bpm=120.0)
    p = j.instrument("Pluck", "pluck", db=-8.0, pan=0.0, delay=fx_delay(ms=105, fb=-14, wet=-12), verb={"wet": 0.2, "room": 0.5})
    p.notes(0.0, [(0.0, 0.09, n("A5"), 98), (0.065, 0.09, n("E5"), 92), (0.13, 0.16, n("C5"), 88)], tail=0.45)
    return j


def sfx_respec():
    j = Job("respec", bpm=120.0)
    g = j.instrument("Glass", "glass", db=-8.0, pan=0.0, delay=fx_delay(ms=170, fb=-9, wet=-8), verb={"wet": 0.36, "room": 0.65})
    g.notes(0.0, [(0.0, 0.10, n("D6"), 98), (0.065, 0.10, n("B5"), 94), (0.13, 0.10, n("G5"), 90),
                  (0.195, 0.10, n("E5"), 86), (0.26, 0.26, n("C5"), 84)], tail=1.1)
    p = j.instrument("Pad", "pad", db=-15.0, verb={"wet": 0.3, "room": 0.6})
    p.notes(0.0, [(0.0, 0.65, n("C4"), 76), (0.0, 0.65, n("G4"), 70)], tail=1.0)
    return j


def sfx_ascend():
    j = Job("ascend", bpm=120.0)
    dr = j.instrument("Drone", "pad", db=-9.0, pan=0.0, verb={"wet": 0.3, "room": 0.7}, lp=(1600, 0.6))
    dr.notes(0.0, [(0.0, 4.0, n("D2"), 90), (0.0, 4.0, n("A2"), 76)], tail=1.4)
    ch = j.instrument("Choir", "choir", db=-8.0, pan=-0.12, verb={"wet": 0.42, "room": 0.72})
    ch.notes(0.35, [(0.0, 3.6, n("D3"), 86), (0.0, 3.6, n("A3"), 82), (0.3, 3.3, n("F4"), 80),
                    (0.5, 3.1, n("A4"), 78), (0.75, 2.9, n("D5"), 74)], tail=1.4)
    pad = j.instrument("Pad", "pad", db=-9.0, pan=0.14, verb={"wet": 0.36, "room": 0.68})
    pad.notes(0.3, [(0.0, 3.6, n("D3"), 84), (0.0, 3.6, n("A3"), 80), (0.0, 3.6, n("D4"), 78),
                    (0.4, 3.2, n("F4"), 76), (0.8, 2.8, n("A4"), 74), (1.2, 2.4, n("D5"), 72)], tail=1.4)
    bell = j.instrument("Bells", "glass", db=-8.0, pan=0.08, delay=fx_delay(ms=260, fb=-9, wet=-7), verb={"wet": 0.4, "room": 0.72})
    seq = [n("D5"), n("F5"), n("A5"), n("D6"), n("F6"), n("A6"), n("D7")]
    notes = []
    t = 0.55
    for i, p in enumerate(seq):
        notes.append((t, 0.16 + i * 0.02, p, 92 + i * 2))
        t += 0.16
    notes += [(2.25, 1.0, n("A5"), 96), (2.25, 1.0, n("D6"), 88), (2.3, 1.0, n("F6"), 80), (2.4, 0.9, n("D7"), 64)]
    bell.notes(0.0, notes, tail=2.2)
    riser = j.noise_track("Riser", db=-15.0, pan=0.0, sweep=(250, 7000, 2.7), eq={"low": -8.0, "mid": 1.5, "high": 2.0}, verb={"wet": 0.35, "room": 0.62})
    riser.sample(noise("white"), 0.0, 3.0, fadein=2.2, fadeout=0.6)
    low_pulse = j.instrument("Impact", "bass", db=-5.0, lp=(700, 0.6))
    low_pulse.notes(0.0, [(0.0, 0.35, n("D2"), 104), (2.25, 0.4, n("D2"), 112)], tail=1.2)
    return j


def sfx_rewind():
    j = Job("rewind", bpm=120.0)
    dr = j.instrument("Drone", "pad", db=-10.0, pan=0.0, verb={"wet": 0.3, "room": 0.7}, lp=(1400, 0.6))
    dr.notes(0.0, [(0.0, 2.6, n("D2"), 92), (0.0, 2.6, n("A2"), 78)], tail=1.2)
    g = j.instrument("Glass", "glass", db=-8.0, pan=0.0, delay=fx_delay(ms=150, fb=-8, wet=-9), verb={"wet": 0.4, "room": 0.68})
    seq = [n("D6"), n("C6"), n("Bb5"), n("A5"), n("G5"), n("F5"), n("E5"), n("D5")]
    notes = [(i * 0.15, 0.14 + i * 0.02, p, 98 - i * 3) for i, p in enumerate(seq)]
    notes += [(1.35, 0.8, n("D4"), 86), (1.35, 0.8, n("A4"), 78)]
    g.notes(0.0, notes, tail=1.8)
    down = j.noise_track("Reverse air", db=-14.0, pan=0.0, sweep=(4500, 220, 2.0), eq={"low": 2.0, "mid": 0.0, "high": -6.0}, verb={"wet": 0.35, "room": 0.6})
    down.sample(noise("pink"), 0.0, 2.2, fadein=0.9, fadeout=0.9)
    return j


def sfx_comet_spawn():
    j = Job("comet_spawn", bpm=120.0)
    sw = j.noise_track("Whoosh", db=-11.0, pan=-0.1, sweep=(400, 8000, 1.1), eq={"low": -12.0, "mid": 2.0, "high": 3.0}, verb={"wet": 0.35, "room": 0.62})
    sw.sample(noise("white"), 0.0, 1.25, fadein=0.85, fadeout=0.35)
    g = j.instrument("Sparkle", "glass", db=-10.0, pan=0.12, delay=fx_delay(ms=230, fb=-8, wet=-8), verb={"wet": 0.42, "room": 0.7})
    g.notes(0.0, [(0.55, 0.14, n("C6"), 80), (0.70, 0.14, n("E6"), 86), (0.85, 0.14, n("G6"), 92),
                  (1.00, 0.22, n("B6"), 96), (1.05, 0.5, n("E7"), 58)], tail=1.4)
    p = j.instrument("Pad", "pad", db=-16.0, pan=0.0, verb={"wet": 0.4, "room": 0.68})
    p.notes(0.4, [(0.0, 1.0, n("C4"), 78), (0.0, 1.0, n("G4"), 74), (0.1, 0.9, n("D5"), 70)], tail=1.5)
    return j


def sfx_comet_catch():
    j = Job("comet_catch", bpm=120.0)
    g = j.instrument("Glass", "glass", db=-6.0, pan=0.05, delay=fx_delay(ms=170, fb=-9, wet=-8), verb={"wet": 0.4, "room": 0.68})
    g.notes(0.0, [(0.0, 0.10, n("C6"), 108), (0.055, 0.10, n("E6"), 104), (0.11, 0.10, n("G6"), 102),
                  (0.165, 0.10, n("C7"), 100), (0.22, 0.24, n("E7"), 94), (0.34, 0.35, n("C7"), 62)], tail=1.2)
    b = j.instrument("Bell", "bell", db=-8.0, pan=-0.1, verb={"wet": 0.36, "room": 0.64})
    b.notes(0.0, [(0.0, 0.25, n("C5"), 100), (0.06, 0.35, n("G5"), 88), (0.22, 0.5, n("C6"), 80)], tail=1.3)
    s = j.noise_track("Shimmer", db=-17.0, pan=0.14, sweep=(3000, 10000, 0.5), eq={"low": -22.0, "high": 4.0}, verb={"wet": 0.35, "room": 0.55})
    s.sample(noise("white"), 0.0, 0.6, fadein=0.02, fadeout=0.45)
    return j


def sfx_alignment_start():
    j = Job("alignment_start", bpm=120.0)
    gong = j.instrument("Gong", "bell", db=-6.0, pan=0.0, verb={"wet": 0.4, "room": 0.75}, extra_fx=[fx_eq(low=2.0, lowf=160, high=-2.0)])
    gong.notes(0.0, [(0.0, 1.8, n("D2"), 110), (0.0, 1.8, n("A2"), 92), (0.02, 1.5, n("D3"), 80)], tail=2.3)
    ch = j.instrument("Choir", "choir", db=-9.0, pan=-0.12, verb={"wet": 0.44, "room": 0.74})
    ch.notes(0.15, [(0.0, 2.4, n("D3"), 86), (0.0, 2.4, n("A3"), 84), (0.2, 2.2, n("D4"), 82),
                    (0.4, 2.0, n("F4"), 78), (0.6, 1.8, n("A4"), 72)], tail=1.8)
    bell = j.instrument("Bell", "glass", db=-11.0, pan=0.14, delay=fx_delay(ms=280, fb=-9, wet=-8), verb={"wet": 0.42, "room": 0.7})
    bell.notes(0.15, [(0.0, 0.25, n("A5"), 86), (0.28, 0.25, n("D6"), 82), (0.56, 0.4, n("F6"), 76)], tail=1.8)
    sw = j.noise_track("Swell", db=-16.0, pan=0.0, sweep=(500, 4500, 1.4), eq={"low": -10.0, "high": 2.0}, verb={"wet": 0.35, "room": 0.6})
    sw.sample(noise("pink"), 0.0, 1.6, fadein=1.2, fadeout=0.4)
    return j


def sfx_alignment_end():
    j = Job("alignment_end", bpm=120.0)
    gong = j.instrument("Gong", "bell", db=-8.0, pan=0.0, verb={"wet": 0.42, "room": 0.76})
    gong.notes(0.0, [(0.0, 1.5, n("D2"), 96), (0.0, 1.5, n("A2"), 80)], tail=2.2)
    ch = j.instrument("Choir", "choir", db=-12.0, pan=0.1, verb={"wet": 0.44, "room": 0.74})
    ch.notes(0.0, [(0.0, 1.8, n("D3"), 76), (0.0, 1.8, n("A3"), 72)], tail=1.8)
    bell = j.instrument("Fade", "glass", db=-14.0, pan=-0.1, verb={"wet": 0.42, "room": 0.7})
    bell.notes(0.1, [(0.0, 0.3, n("D6"), 72), (0.35, 0.3, n("A5"), 66), (0.75, 0.5, n("F5"), 58)], tail=1.8)
    return j


def sfx_observation():
    j = Job("observation", bpm=120.0)
    p = j.instrument("Marimba", "pluck", db=-8.0, pan=-0.05, delay=fx_delay(ms=140, fb=-13, wet=-12), verb={"wet": 0.24, "room": 0.55})
    p.notes(0.0, [(0.0, 0.10, n("D5"), 100), (0.075, 0.10, n("A5"), 92), (0.15, 0.18, n("D6"), 82)], tail=0.5)
    b = j.instrument("Bell", "glass", db=-13.0, pan=0.12, verb={"wet": 0.32, "room": 0.6})
    b.notes(0.0, [(0.16, 0.25, n("E6"), 68)], tail=0.7)
    return j


def sfx_achievement():
    j = Job("achievement", bpm=120.0)
    f = j.instrument("Fanfare", "glass", db=-7.0, pan=0.02, delay=fx_delay(ms=200, fb=-10, wet=-10), verb={"wet": 0.36, "room": 0.68})
    f.notes(0.0, [(0.0, 0.12, n("C5"), 104), (0.10, 0.12, n("E5"), 100), (0.20, 0.12, n("G5"), 100),
                  (0.30, 0.34, n("C6"), 106), (0.45, 0.34, n("E6"), 88), (0.60, 0.60, n("G6"), 80)], tail=1.6)
    b = j.instrument("Bell", "bell", db=-9.0, pan=-0.1, verb={"wet": 0.36, "room": 0.66})
    b.notes(0.0, [(0.30, 0.4, n("C5"), 96), (0.32, 0.5, n("G5"), 84)], tail=1.5)
    p = j.instrument("Pad", "pad", db=-12.0, pan=0.12, verb={"wet": 0.34, "room": 0.64})
    p.notes(0.28, [(0.0, 1.0, n("C4"), 84), (0.0, 1.0, n("G4"), 80), (0.05, 1.0, n("E5"), 74)], tail=1.6)
    bass = j.instrument("Bass", "bass", db=-8.0, lp=(500, 0.6))
    bass.notes(0.28, [(0.0, 0.5, n("C2"), 102), (0.0, 0.5, n("C3"), 82)], tail=1.0)
    sw = j.noise_track("Shine", db=-20.0, pan=0.0, sweep=(2000, 9000, 0.6), eq={"low": -20.0, "high": 3.0}, verb={"wet": 0.3, "room": 0.55})
    sw.sample(noise("white"), 0.2, 0.8, fadein=0.04, fadeout=0.6)
    return j


def sfx_click():
    j = Job("click", bpm=120.0)
    t = j.noise_track("Tick", db=-10.0, lp=(3600, 0.55), eq={"low": -18.0, "mid": 2.0, "high": 3.0})
    t.sample(noise("white"), 0.0, 0.035, fadein=0.002, fadeout=0.028)
    p = j.instrument("Body", "pluck", db=-13.0, lp=(1100, 0.6))
    p.notes(0.0, [(0.0, 0.022, n("A5"), 72)], tail=0.05)
    return j


def sfx_tab():
    j = Job("tab", bpm=120.0)
    s = j.noise_track("Swish", db=-14.0, pan=0.0, sweep=(500, 3200, 0.13), eq={"low": -12.0, "mid": 2.0, "high": 0.0})
    s.sample(noise("pink"), 0.0, 0.16, fadein=0.035, fadeout=0.10)
    p = j.instrument("Tick", "pluck", db=-15.0, pan=0.05, verb={"wet": 0.2, "room": 0.45})
    p.notes(0.02, [(0.0, 0.05, n("D5"), 70)], tail=0.12)
    return j


def sfx_toggle():
    j = Job("toggle", bpm=120.0)
    p = j.instrument("Clack", "pluck", db=-10.0, pan=0.0, lp=(1800, 0.6), verb={"wet": 0.16, "room": 0.45})
    p.notes(0.0, [(0.0, 0.05, n("A5"), 96), (0.05, 0.08, n("E6"), 86)], tail=0.18)
    t = j.noise_track("Tick", db=-16.0, lp=(3200, 0.55), eq={"low": -16.0, "high": 2.0})
    t.sample(noise("white"), 0.0, 0.03, fadein=0.002, fadeout=0.024)
    t.sample(noise("white"), 0.05, 0.03, fadein=0.002, fadeout=0.024)
    return j


def sfx_offline():
    j = Job("offline", bpm=120.0)
    p = j.instrument("Pad", "pad", db=-8.0, pan=0.0, verb={"wet": 0.36, "room": 0.7})
    p.notes(0.0, [(0.0, 2.0, n("D3"), 88), (0.0, 2.0, n("A3"), 84), (0.15, 1.85, n("F4"), 80),
                  (0.35, 1.65, n("A4"), 76)], tail=1.5)
    b = j.instrument("Bell", "glass", db=-9.0, pan=0.1, delay=fx_delay(ms=260, fb=-9, wet=-9), verb={"wet": 0.4, "room": 0.68})
    b.notes(0.0, [(0.2, 0.25, n("A5"), 86), (0.55, 0.25, n("D6"), 82), (0.95, 0.5, n("F6"), 72)], tail=1.5)
    ch = j.instrument("Choir", "choir", db=-13.0, pan=-0.12, verb={"wet": 0.4, "room": 0.72})
    ch.notes(0.0, [(0.0, 2.2, n("D4"), 74), (0.1, 2.1, n("A4"), 68)], tail=1.6)
    return j


def sfx_unlock():
    j = Job("unlock", bpm=120.0)
    g = j.instrument("Unlock", "glass", db=-7.0, pan=0.0, delay=fx_delay(ms=190, fb=-10, wet=-9), verb={"wet": 0.36, "room": 0.64})
    g.notes(0.0, [(0.0, 0.10, n("D5"), 96), (0.08, 0.10, n("A5"), 98), (0.16, 0.10, n("D6"), 100),
                  (0.24, 0.28, n("A6"), 92)], tail=1.0)
    p = j.instrument("Pad", "pad", db=-14.0, verb={"wet": 0.3, "room": 0.6})
    p.notes(0.0, [(0.0, 0.65, n("D4"), 78), (0.0, 0.65, n("A4"), 74)], tail=0.9)
    return j


def sfx_guide():
    j = Job("guide", bpm=120.0)
    b = j.instrument("Guide", "bell", db=-7.0, pan=0.0, verb={"wet": 0.36, "room": 0.64})
    b.notes(0.0, [(0.0, 0.18, n("E5"), 96), (0.20, 0.32, n("A5"), 90)], tail=1.0)
    g = j.instrument("Glass", "glass", db=-14.0, pan=0.12)
    g.notes(0.2, [(0.0, 0.20, n("E6"), 64)], tail=0.6)
    return j


def sfx_zenith():
    j = Job("zenith", bpm=120.0)
    ch = j.instrument("Chord", "choir", db=-7.0, pan=-0.1, verb={"wet": 0.4, "room": 0.72})
    ch.notes(0.0, [(0.0, 2.6, n("D3"), 92), (0.0, 2.6, n("A3"), 88), (0.1, 2.5, n("D4"), 86),
                   (0.2, 2.4, n("F#4"), 82), (0.3, 2.3, n("A4"), 80), (0.4, 2.2, n("D5"), 78)], tail=1.8)
    pad = j.instrument("Pad", "pad", db=-9.0, pan=0.12, verb={"wet": 0.36, "room": 0.68})
    pad.notes(0.0, [(0.0, 2.6, n("D4"), 82), (0.0, 2.6, n("A4"), 78), (0.2, 2.4, n("F#5"), 72)], tail=1.8)
    b = j.instrument("Bells", "glass", db=-7.0, pan=0.05, delay=fx_delay(ms=210, fb=-9, wet=-8), verb={"wet": 0.4, "room": 0.7})
    b.notes(0.0, [(0.0, 0.12, n("D5"), 104), (0.08, 0.12, n("F#5"), 100), (0.16, 0.12, n("A5"), 98),
                  (0.24, 0.12, n("D6"), 98), (0.34, 0.24, n("F#6"), 94), (0.48, 0.5, n("A6"), 86),
                  (0.62, 0.6, n("D7"), 70)], tail=1.8)
    bass = j.instrument("Boom", "bass", db=-5.0, lp=(600, 0.6))
    bass.notes(0.0, [(0.0, 0.4, n("D2"), 112), (0.3, 0.5, n("A2"), 86)], tail=1.4)
    sw = j.noise_track("Shine", db=-16.0, pan=0.0, sweep=(800, 9000, 1.3), eq={"low": -14.0, "mid": 1.0, "high": 3.0}, verb={"wet": 0.36, "room": 0.64})
    sw.sample(noise("white"), 0.0, 1.5, fadein=0.8, fadeout=0.6)
    return j


SFX_BUILDERS = {
    "wind_1": lambda: sfx_wind(1), "wind_2": lambda: sfx_wind(2),
    "wind_3": lambda: sfx_wind(3), "wind_4": lambda: sfx_wind(4),
    "crit": sfx_crit, "echo": sfx_echo, "buy": sfx_buy, "buy_big": sfx_buy_big,
    "node": sfx_node, "node_max": sfx_node_max, "error": sfx_error, "refund": sfx_refund,
    "respec": sfx_respec, "ascend": sfx_ascend, "rewind": sfx_rewind,
    "comet_spawn": sfx_comet_spawn, "comet_catch": sfx_comet_catch,
    "alignment_start": sfx_alignment_start, "alignment_end": sfx_alignment_end,
    "observation": sfx_observation, "achievement": sfx_achievement, "click": sfx_click,
    "tab": sfx_tab, "toggle": sfx_toggle, "offline": sfx_offline, "unlock": sfx_unlock,
    "guide": sfx_guide, "zenith": sfx_zenith,
}

# Per-sound loudness targets (integrated LUFS) and peak ceiling (dBFS).
SFX_MASTER = {
    "wind_1": (-22.0, -3.0), "wind_2": (-22.0, -3.0), "wind_3": (-22.0, -3.0), "wind_4": (-22.0, -3.0),
    "click": (-24.0, -4.0), "tab": (-23.0, -4.0), "toggle": (-22.0, -3.0), "error": (-18.0, -2.0),
    "crit": (-14.0, -1.0), "echo": (-18.0, -2.0), "comet_catch": (-13.0, -1.0), "achievement": (-13.0, -1.0),
    "ascend": (-12.5, -1.0), "rewind": (-13.0, -1.0), "zenith": (-12.0, -1.0),
}


# ===========================================================================
#  MUSIC
# ===========================================================================
def chord_notes(root, quality="m", octave_shift=0):
    """Return triad (or 4-note) intervals in MIDI for a rooted chord."""
    r = root + 12 * octave_shift
    if quality == "m":
        iv = [0, 3, 7]
    elif quality == "M":
        iv = [0, 4, 7]
    elif quality == "m7":
        iv = [0, 3, 7, 10]
    elif quality == "M7":
        iv = [0, 4, 7, 11]
    elif quality == "m9":
        iv = [0, 3, 7, 10, 14]
    elif quality == "add9":
        iv = [0, 4, 7, 14]
    elif quality == "sus2":
        iv = [0, 2, 7]
    else:
        iv = [0, 7]
    return [r + x for x in iv]


def music_orrery():
    bpm = 84.0
    bars = 16
    beats = bars * 4.0
    L = beats * 60.0 / bpm
    j = Job("orrery", bpm=bpm, loop_len=L, tail=2.6, stem="music_orrery")
    # Chord per bar: Dm, Bb, F, C  (x4)
    progs = [
        (45, "m"),    # A2 root -> Dm voiced above
        (46, "M"),    # Bb2
        (41, "M"),    # F2
        (36, "M"),    # C2
    ]
    # We'll voice chords explicitly for smooth voice leading:
    chords = [
        [50, 57, 62, 65, 69],   # D3 A3 D4 F4 A4  (Dm)
        [46, 53, 58, 62, 65, 69],  # Bb2 F3 Bb3 D4 F4 A4 (Bbmaj7)
        [41, 48, 53, 57, 60, 65],  # F2 C3 F3 A3 C4 F4
        [48, 55, 60, 64, 67],   # C3 G3 C4 E4 G4
    ]
    roots = [38, 34, 29, 36]  # D2, Bb1, F1, C2 (bass roots)
    bass_roots = [38, 46, 41, 36]  # D2, Bb2, F2, C2
    bass_5 = [45, 53, 48, 43]
    # --- Pads
    pad = j.instrument("Hall Pad", "pad", db=-12.5, pan=-0.16, verb={"wet": 0.34, "room": 0.72, "damp": 0.45})
    ch = j.instrument("High Choir", "choir", db=-15.0, pan=0.18, verb={"wet": 0.42, "room": 0.76})
    for b in range(bars):
        c = chords[b % 4]
        t = b * 4.0
        pad.notes(0.0, [(t * 60.0 / bpm, 4.0 * 60.0 / bpm * 0.98, p, 82 if i < 2 else 74) for i, p in enumerate(c[:4])], tail=0.6)
        high = [p + 12 for p in c[-3:]]
        ch.notes(0.0, [(t * 60.0 / bpm, 4.0 * 60.0 / bpm * 0.95, p, 68) for p in high[:2]], tail=1.2)
    # --- Bass
    bass = j.instrument("Bass", "bass", db=-10.5, pan=0.0, lp=(700, 0.55), verb={"wet": 0.08, "room": 0.4})
    bass_notes = []
    for b in range(bars):
        t = b * 4.0
        r = bass_roots[b % 4]
        bass_notes += [(t, 2.6, r, 100), (t + 2.0, 1.4, bass_5[b % 4], 80), (t + 3.0, 0.9, r + 12, 64)]
    bass.notes(0.0, [(s * 60.0 / bpm, d * 60.0 / bpm, p, v) for s, d, p, v in bass_notes], tail=0.8)
    # --- Music box arpeggio (8ths)
    box = j.instrument("Music Box", "glass", db=-8.5, pan=0.12, delay=fx_delay(ms=357, fb=-11, wet=-10), verb={"wet": 0.32, "room": 0.66})
    arp_pat = [0, 2, 1, 3, 2, 4, 1, 3]
    box_notes = []
    for b in range(bars):
        c = chords[b % 4]
        t = b * 4.0
        for k in range(8):
            if b % 4 == 3 and k >= 6:
                continue
            p = c[arp_pat[k] % len(c)] + 12
            box_notes.append((t + k * 0.5, 0.45, p, 72 if k % 2 else 82))
    box.notes(0.0, [(s * 60.0 / bpm, d * 60.0 / bpm, p, v) for s, d, p, v in box_notes], tail=1.0)
    # --- Lead melody (bell), 8-bar phrase x2
    mel = j.instrument("Melody", "bell", db=-9.5, pan=-0.08, delay=fx_delay(ms=420, fb=-13, wet=-13), verb={"wet": 0.36, "room": 0.7})
    motif = [
        [(0, 1.0, 69, 88), (1.0, 0.5, 74, 82), (1.5, 1.0, 77, 86), (2.5, 0.5, 76, 78), (3.0, 1.0, 74, 80)],          # Dm: A4 D5 F5 E5 D5
        [(0, 1.0, 70, 84), (1.0, 0.5, 74, 80), (1.5, 0.75, 77, 84), (2.25, 0.75, 79, 82), (3.0, 1.0, 81, 86)],        # Bb: Bb4 D5 F5 G5 A5
        [(0, 0.75, 69, 84), (0.75, 0.75, 72, 80), (1.5, 1.0, 77, 86), (2.5, 0.5, 76, 78), (3.0, 1.0, 72, 80)],         # F: A4 C5 F5 E5 C5
        [(0, 1.0, 67, 82), (1.0, 0.5, 72, 80), (1.5, 1.0, 76, 84), (2.5, 1.5, 74, 82)],                               # C: G4 C5 E5 D5
        [(0, 1.5, 72, 86), (1.5, 0.5, 77, 82), (2.0, 1.0, 81, 88), (3.0, 0.75, 79, 80), (3.75, 0.25, 77, 76)],         # Dm: C5 F5 A5 G5 F5
        [(0, 1.0, 74, 84), (1.0, 0.5, 77, 80), (1.5, 1.0, 82, 88), (2.5, 0.5, 81, 80), (3.0, 1.0, 79, 82)],           # Bb: D5 F5 Bb5 A5 G5
        [(0, 1.0, 77, 86), (1.0, 0.5, 76, 80), (1.5, 0.5, 77, 82), (2.0, 1.0, 81, 86), (3.0, 1.0, 72, 78)],           # F: F5 E5 F5 A5 C5
        [(0, 1.5, 76, 84), (1.5, 0.5, 74, 78), (2.0, 2.0, 72, 82)],                                                    # C: E5 D5 C5
    ]
    mel_notes = []
    for rep in range(2):
        for b, bars_notes in enumerate(motif):
            base = (rep * 8 + b) * 4.0
            for s, d, p, v in bars_notes:
                mel_notes.append((base + s, d, p, v if rep == 0 else v - 6))
    mel.notes(0.0, [(s * 60.0 / bpm, d * 60.0 / bpm, p, v) for s, d, p, v in mel_notes], tail=1.4)
    # --- Clock ticks
    ticks = j.noise_track("Clock Ticks", db=-25.0, pan=0.24, lp=(5200, 0.5), eq={"low": -24.0, "mid": 4.0, "high": 4.0}, verb={"wet": 0.18, "room": 0.5})
    for b in range(bars * 4):
        t = b * 60.0 / bpm
        if b % 4 == 2:
            continue  # lighter pattern, a breath every bar
        ticks.sample(noise("white"), t, 0.035, fadein=0.002, fadeout=0.028, vol=1.0 if b % 2 == 0 else 0.72)
    # --- Low pulse
    pulse = j.instrument("Pulse", "pluck", db=-19.0, pan=0.0, lp=(240, 0.6))
    pulse.notes(0.0, [(b * 4.0 * 60.0 / bpm, 0.18, 38, 84) for b in range(bars)], tail=0.3)
    # --- Shimmer high accents
    sh = j.instrument("Shimmer", "glass", db=-16.5, pan=-0.22, delay=fx_delay(ms=520, fb=-9, wet=-8), verb={"wet": 0.44, "room": 0.76})
    shimmer_notes = [(b * 4.0 + 2.5, 0.8, 93 if b % 2 == 0 else 98, 58) for b in range(0, bars, 2)]
    sh.notes(0.0, [(s * 60.0 / bpm, d * 60.0 / bpm, p, v) for s, d, p, v in shimmer_notes], tail=1.4)
    return j


def music_ascend():
    bpm = 72.0
    bars = 16
    L = bars * 4.0 * 60.0 / bpm
    j = Job("ascend", bpm=bpm, loop_len=L, tail=3.0, stem="music_ascend")
    chords = [
        [48, 55, 60, 63, 67, 72],   # C3 G3 C4 Eb4 G4 C5 (Cm)
        [44, 51, 56, 60, 63, 68],   # Ab2 Eb3 Ab3 C4 Eb4 Ab4 (Ab)
        [51, 58, 63, 67, 70, 75],   # Eb3 Bb3 Eb4 G4 Bb4 Eb5 (Eb)
        [46, 53, 58, 62, 65, 70],   # Bb2 F3 Bb3 D4 F4 Bb4 (Bb)
    ]
    bass_roots = [36, 32, 39, 34]  # C2 Ab1 Eb2 Bb1
    # --- Deep choir
    choir = j.instrument("Deep Choir", "choir", db=-10.0, pan=-0.15, verb={"wet": 0.44, "room": 0.78, "damp": 0.42})
    for b in range(bars):
        c = chords[b % 4]
        t = b * 4.0 * 60.0 / bpm
        choir.notes(0.0, [(t, 4.0 * 60.0 / bpm * 0.99, p, 84 if i < 3 else 76) for i, p in enumerate(c[:4])], tail=1.2)
    # --- Pad bed
    pad = j.instrument("Cathedral Pad", "pad", db=-11.0, pan=0.16, verb={"wet": 0.36, "room": 0.74})
    for b in range(bars):
        c = chords[b % 4]
        t = b * 4.0 * 60.0 / bpm
        pad.notes(0.0, [(t, 4.0 * 60.0 / bpm * 0.99, p, 80 if i < 4 else 72) for i, p in enumerate(c[:5])], tail=0.8)
    # --- High organ/shimmer
    hi = j.instrument("High Air", "organ", db=-17.0, pan=-0.24, verb={"wet": 0.44, "room": 0.8})
    for b in range(bars):
        c = chords[b % 4]
        t = b * 4.0 * 60.0 / bpm
        hi.notes(0.0, [(t, 4.0 * 60.0 / bpm * 0.94, p + 12, 62) for p in c[-2:]], tail=1.4)
    # --- Bass
    bass = j.instrument("Bass", "bass", db=-9.5, pan=0.0, lp=(650, 0.55), verb={"wet": 0.08, "room": 0.4})
    bn = []
    for b in range(bars):
        t = b * 4.0
        r = bass_roots[b % 4]
        bn += [(t, 2.4, r, 104), (t + 2.0, 1.2, r + 12, 82), (t + 3.0, 0.9, r + 7, 72)]
    bass.notes(0.0, [(s * 60.0 / bpm, d * 60.0 / bpm, p, v) for s, d, p, v in bn], tail=1.0)
    # --- Bells melody
    mel = j.instrument("Bells", "glass", db=-8.0, pan=0.06, delay=fx_delay(ms=420, fb=-11, wet=-9), verb={"wet": 0.42, "room": 0.74})
    motif = [
        [(0, 1.5, 67, 94), (1.5, 0.5, 72, 88), (2.0, 1.0, 75, 94), (3.0, 0.75, 74, 86), (3.75, 0.25, 72, 82)],          # Cm: G4 C5 Eb5 D5 C5
        [(0, 1.0, 68, 90), (1.0, 0.5, 72, 86), (1.5, 0.75, 75, 92), (2.25, 0.75, 77, 88), (3.0, 1.0, 79, 94)],           # Ab: Ab4 C5 Eb5 F5 G5
        [(0, 1.5, 70, 92), (1.5, 0.5, 75, 88), (2.0, 1.0, 79, 96), (3.0, 1.0, 77, 88)],                                 # Eb: Bb4 Eb5 G5 F5
        [(0, 1.0, 74, 92), (1.0, 0.5, 77, 88), (1.5, 1.5, 82, 98), (3.0, 1.0, 79, 88)],                                 # Bb: D5 F5 Bb5 G5
        [(0, 1.0, 79, 96), (1.0, 0.5, 75, 88), (1.5, 1.0, 72, 92), (2.5, 0.5, 75, 86), (3.0, 1.0, 79, 94)],            # Cm octave lift
        [(0, 1.5, 80, 96), (1.5, 0.5, 79, 88), (2.0, 1.0, 75, 90), (3.0, 1.0, 72, 86)],                                 # Ab
        [(0, 1.0, 75, 94), (1.0, 0.5, 79, 90), (1.5, 1.0, 82, 98), (2.5, 0.5, 84, 92), (3.0, 1.0, 87, 98)],            # Eb: Eb5 G5 Bb5 C6 Eb6
        [(0, 1.5, 86, 98), (1.5, 0.5, 82, 90), (2.0, 2.0, 79, 92)],                                                     # Bb: D6 Bb5 G5... landing
    ]
    mel_notes = []
    for rep in range(2):
        for b, bn2 in enumerate(motif):
            base = (rep * 8 + b) * 4.0
            for s, d, p, v in bn2:
                mel_notes.append((base + s, d, p, v if rep == 0 else v - 5))
    mel.notes(0.0, [(s * 60.0 / bpm, d * 60.0 / bpm, p, v) for s, d, p, v in mel_notes], tail=1.8)
    # --- Arpeggio 16ths (soft glass)
    arp = j.instrument("Arpeggio", "pluck", db=-13.5, pan=0.2, delay=fx_delay(ms=280, fb=-13, wet=-12), verb={"wet": 0.36, "room": 0.68})
    arp_pat = [0, 1, 2, 3, 4, 3, 2, 1]
    arp_notes = []
    for b in range(0, bars, 2):  # play arps on even bars only (half-time breathing)
        c = chords[b % 4]
        t = b * 4.0
        for k in range(16):
            p = c[arp_pat[k % len(arp_pat)] % len(c)] + 12
            arp_notes.append((t + k * 0.25, 0.22, p, 58 if k % 4 else 70))
    arp.notes(0.0, [(s * 60.0 / bpm, d * 60.0 / bpm, p, v) for s, d, p, v in arp_notes], tail=1.2)
    # --- Timpani / impacts at phrase starts
    timp = j.instrument("Timpani", "bass", db=-6.0, pan=0.0, lp=(420, 0.55), verb={"wet": 0.32, "room": 0.7})
    hits = []
    for b in range(0, bars, 4):
        r = bass_roots[b % 4]
        hits += [(b * 4.0, 0.6, r, 112), (b * 4.0 + 0.28, 0.5, r + 12, 86)]
    timp.notes(0.0, [(s * 60.0 / bpm, d * 60.0 / bpm, p, v) for s, d, p, v in hits], tail=1.6)
    # --- Riser into bar 9 and loop point
    riser = j.noise_track("Riser", db=-22.0, pan=0.0, sweep=(200, 2800, 5.5), eq={"low": -12.0, "mid": 0.0, "high": 2.0}, verb={"wet": 0.4, "room": 0.68})
    # sweep starts at project 0; build two risers at 0 and bar 8
    riser.sample(noise("white"), 0.0, 5.5 * 60.0 / bpm, fadein=4.2 * 60.0 / bpm, fadeout=0.4)
    riser.sample(noise("white"), 8 * 4.0 * 60.0 / bpm, 5.5 * 60.0 / bpm, fadein=4.2 * 60.0 / bpm, fadeout=0.4)
    # --- Slow sparkle
    sh = j.instrument("Sparkle", "glass", db=-16.5, pan=-0.2, delay=fx_delay(ms=620, fb=-10, wet=-8), verb={"wet": 0.46, "room": 0.8})
    sn = [(b * 4.0 + 2.0, 1.6, 91 + (b % 3) * 3, 54) for b in range(0, bars, 2)]
    sh.notes(0.0, [(s * 60.0 / bpm, d * 60.0 / bpm, p, v) for s, d, p, v in sn], tail=2.0)
    return j


MUSIC_BUILDERS = {"orrery": music_orrery, "ascend": music_ascend}


# ===========================================================================
#  Lua project writer
# ===========================================================================
def lua_val(v, indent=2):
    sp = " " * indent
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        if isinstance(v, float) and (math.isinf(v) or math.isnan(v)):
            return "0"
        s = repr(float(v)) if isinstance(v, float) else str(v)
        return s
    if isinstance(v, str):
        return json.dumps(v)
    if isinstance(v, dict):
        parts = []
        for k, val in v.items():
            if isinstance(k, int):
                parts.append(f"{sp}  [{k}] = {lua_val(val, indent + 2)}")
            else:
                parts.append(f"{sp}  {k} = {lua_val(val, indent + 2)}")
        return "{\n" + ",\n".join(parts) + f"\n{sp}}}"
    if isinstance(v, (list, tuple)):
        if all(not isinstance(x, (dict, list, tuple)) for x in v) and len(v) <= 6:
            return "{ " + ", ".join(lua_val(x, indent) for x in v) + " }"
        return "{\n" + ",\n".join(f"{sp}  {lua_val(x, indent + 2)}" for x in v) + f"\n{sp}}}"
    raise TypeError(type(v))


def job_to_lua(job):
    tracks = []
    for tr in job.tracks:
        tracks.append({
            "name": tr.name, "db": float(tr.db), "pan": float(tr.pan),
            "fx": tr.fx, "items": tr.items,
        })
    return {
        "name": job.name, "stem": job.stem, "bpm": float(job.bpm),
        "tracks": tracks,
    }


LUA_RUNNER = r'''
local JOBS = %s
local WORK = %s
local out = io.open(WORK .. "/build.log", "w")
local function log(s) out:write(tostring(s) .. "\n"); out:flush() end

local function lin(db) return 10 ^ (db / 20) end

local function build_job(job)
  reaper.Main_OnCommand(40859, 0)
  reaper.SetCurrentBPM(0, job.bpm, true)
  for ti, tr in ipairs(job.tracks) do
    reaper.InsertTrackAtIndex(ti - 1, true)
    local track = reaper.GetTrack(0, ti - 1)
    reaper.GetSetMediaTrackInfo_String(track, "P_NAME", tr.name, true)
    reaper.SetMediaTrackInfo_Value(track, "D_VOL", lin(tr.db or 0))
    reaper.SetMediaTrackInfo_Value(track, "D_PAN", tr.pan or 0)
    for _, f in ipairs(tr.fx or {}) do
      local fx = reaper.TrackFX_AddByName(track, f.name, false, -1)
      if fx and fx >= 0 then
        for pi, pv in pairs(f.params or {}) do
          reaper.TrackFX_SetParam(track, fx, pi, pv)
        end
      else
        log("  WARN fx missing " .. tostring(f.name))
      end
    end
    for _, it in ipairs(tr.items or {}) do
      if it.kind == "midi" then
        local item = reaper.CreateNewMIDIItemInProj(track, it.start, it.start + it.length, false)
        reaper.SetMediaItemInfo_Value(item, "D_FADEINLEN", 0)
        reaper.SetMediaItemInfo_Value(item, "D_FADEOUTLEN", 0)
        local take = reaper.GetActiveTake(item)
        for _, nt in ipairs(it.notes) do
          reaper.MIDI_InsertNote(take, false, false, math.floor(nt[1] * 960 + 0.5), math.floor((nt[1] + nt[2]) * 960 + 0.5), 0, nt[3], nt[4], false)
        end
        reaper.MIDI_Sort(take)
      else
        local item = reaper.AddMediaItemToTrack(track)
        local take = reaper.AddTakeToMediaItem(item)
        local src = reaper.PCM_Source_CreateFromFile(it.path)
        reaper.SetMediaItemTake_Source(take, src)
        reaper.SetMediaItemInfo_Value(item, "D_POSITION", it.start)
        reaper.SetMediaItemInfo_Value(item, "D_LENGTH", it.length)
        reaper.SetMediaItemInfo_Value(item, "D_FADEINLEN", it.fadein or 0)
        reaper.SetMediaItemInfo_Value(item, "D_FADEOUTLEN", it.fadeout or 0)
        reaper.SetMediaItemInfo_Value(item, "D_VOL", it.vol or 1.0)
      end
    end
  end
  reaper.GetSetProjectInfo(0, "RENDER_BOUNDSFLAG", 1, true)
  reaper.GetSetProjectInfo(0, "RENDER_SRATE", 48000, true)
  reaper.GetSetProjectInfo(0, "RENDER_CHANNELS", 2, true)
  reaper.GetSetProjectInfo(0, "RENDER_SETTINGS", 0, true)
  reaper.GetSetProjectInfo(0, "RENDER_TAILFLAG", 0, true)
  reaper.GetSetProjectInfo(0, "RENDER_DITHER", 0, true)
  reaper.GetSetProjectInfo(0, "RENDER_FMT", 65536, true)
  reaper.GetSetProjectInfo(0, "RENDER_TARGETS", 0, true)
  reaper.GetSetProjectInfo_String(0, "RENDER_FILE", WORK, true)
  reaper.GetSetProjectInfo_String(0, "RENDER_PATTERN", job.stem, true)
  reaper.Main_SaveProjectEx(0, WORK .. "/" .. job.stem .. ".rpp", 0)
  log("saved " .. job.stem)
end

for _, job in ipairs(JOBS) do
  local ok, err = xpcall(function() build_job(job) end, debug.traceback)
  if not ok then log("ERROR " .. tostring(err)) end
end
log("ALL SAVED")
out:close()
reaper.Main_OnCommand(40004, 0)
'''


def run_reaper_build(jobs):
    WORK.mkdir(parents=True, exist_ok=True)
    payload = "{\n" + ",\n".join(lua_val(job_to_lua(j), 1) for j in jobs) + "\n}"
    lua = LUA_RUNNER % (payload, json.dumps(str(WORK)))
    script = WORK / "build_jobs.lua"
    script.write_text(lua)
    cmd = [
        "xvfb-run", "-a", "-s", "-screen 0 1600x900x24",
        "env", "PULSE_SINK=claude_silent", str(REAPER),
        "-nosplash", "-newinst", "-cfgfile", str(CFG), str(script),
    ]
    print(f"[reaper] building {len(jobs)} projects ...", flush=True)
    logf = WORK / "build.log"
    proc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    deadline = time.time() + 240
    done = False
    while time.time() < deadline:
        if proc.poll() is not None:
            break
        if logf.exists():
            txt = logf.read_text(errors="replace")
            if "ALL SAVED" in txt or "\nERROR " in txt:
                done = True
                break
        time.sleep(0.25)
    time.sleep(0.5)
    try:
        os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
    except Exception:
        pass
    try:
        proc.wait(timeout=5)
    except Exception:
        try:
            os.killpg(os.getpgid(proc.pid), signal.SIGKILL)
        except Exception:
            pass
    if logf.exists():
        print(logf.read_text().strip())
    if not done:
        raise RuntimeError("REAPER did not finish building projects")
    for j in jobs:
        if not (WORK / f"{j.stem}.rpp").exists():
            raise RuntimeError(f"REAPER did not save project for {j.stem}")


def render_rpp(stem, timeout=180):
    rpp = WORK / f"{stem}.rpp"
    wav = WORK / f"{stem}.wav"
    if wav.exists():
        wav.unlink()
    cmd = [
        "timeout", str(timeout),
        "xvfb-run", "-a", "-s", "-screen 0 1600x900x24",
        "env", "PULSE_SINK=claude_silent", str(REAPER),
        "-nosplash", "-renderproject", str(rpp),
    ]
    r = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if not wav.exists():
        raise RuntimeError(f"render failed for {stem} (exit {r.returncode})")
    return wav


# ===========================================================================
#  ffmpeg mastering
# ===========================================================================
def measure_lufs(path):
    r = subprocess.run([
        "ffmpeg", "-hide_banner", "-nostats", "-i", str(path),
        "-af", "ebur128=peak=true", "-f", "null", "-",
    ], capture_output=True, text=True)
    text = r.stderr
    m = re.findall(r"I:\s+(-?[\d.]+)\s+LUFS", text)
    if not m:
        return None
    return float(m[-1])


def measure_peak(path):
    r = subprocess.run([
        "ffmpeg", "-hide_banner", "-nostats", "-i", str(path),
        "-af", "volumedetect", "-f", "null", "-",
    ], capture_output=True, text=True)
    m = re.search(r"max_volume:\s*(-?[\d.]+) dB", r.stderr)
    return float(m.group(1)) if m else None


def master_sfx(raw, out, target_lufs, ceiling_db, peak_target=-6.0):
    out.parent.mkdir(parents=True, exist_ok=True)
    lufs = measure_lufs(raw)
    gain = 0.0
    if lufs is not None and lufs > -60.0:
        gain = target_lufs - lufs
    else:
        # Very short one-shots fall below the EBU R128 gate: normalise by peak.
        peak = measure_peak(raw)
        if peak is not None:
            gain = peak_target - peak
    gain = max(-30.0, min(36.0, gain))
    lim = db_lin(ceiling_db)
    af = f"volume={gain:.2f}dB,alimiter=limit={lim:.4f}:attack=4:release=60:level=disabled"
    subprocess.run([
        "ffmpeg", "-v", "error", "-y", "-i", str(raw), "-af", af,
        "-ar", "48000", "-ac", "2", "-c:a", "pcm_s16le", str(out),
    ], check=True)
    return gain, lufs


def master_music(raw, loop_len, tail_len, out_ogg, target_lufs=-18.0, ceiling_db=-1.2):
    """Wrap the reverb tail onto the loop start and master to OGG."""
    out_ogg.parent.mkdir(parents=True, exist_ok=True)
    loop_wav = WORK / f"{out_ogg.stem}_loop.wav"
    lim = db_lin(ceiling_db)
    # First pass: raw -> wrapped loop (without loudness change) to measure.
    base = WORK / f"{out_ogg.stem}_wrap.wav"
    fc = (
        f"[0:a]atrim=start=0:end={loop_len:.6f},asetpts=PTS-STARTPTS[main];"
        f"[0:a]atrim=start={loop_len:.6f}:end={loop_len + tail_len:.6f},asetpts=PTS-STARTPTS,"
        f"afade=t=out:st=0:d={tail_len:.6f}[tail];"
        f"[main][tail]amix=inputs=2:normalize=0:duration=first[mix];"
        f"[mix]alimiter=limit={lim:.4f}:attack=5:release=80:level=disabled[out]"
    )
    subprocess.run([
        "ffmpeg", "-v", "error", "-y", "-i", str(raw), "-filter_complex", fc, "-map", "[out]",
        "-ar", "48000", "-ac", "2", "-c:a", "pcm_s24le", str(base),
    ], check=True)
    lufs = measure_lufs(base)
    gain = 0.0
    if lufs is not None and lufs > -69.0:
        gain = max(-24.0, min(24.0, target_lufs - lufs))
    fc2 = (
        f"[0:a]atrim=start=0:end={loop_len:.6f},asetpts=PTS-STARTPTS[main];"
        f"[0:a]atrim=start={loop_len:.6f}:end={loop_len + tail_len:.6f},asetpts=PTS-STARTPTS,"
        f"afade=t=out:st=0:d={tail_len:.6f}[tail];"
        f"[main][tail]amix=inputs=2:normalize=0:duration=first,"
        f"volume={gain:.2f}dB,alimiter=limit={lim:.4f}:attack=5:release=80:level=disabled[out]"
    )
    subprocess.run([
        "ffmpeg", "-v", "error", "-y", "-i", str(raw), "-filter_complex", fc2, "-map", "[out]",
        "-ar", "48000", "-ac", "2", "-c:a", "pcm_s24le", str(loop_wav),
    ], check=True)
    subprocess.run([
        "ffmpeg", "-v", "error", "-y", "-i", str(loop_wav),
        "-c:a", "libvorbis", "-q:a", "6", "-ar", "48000", "-ac", "2", str(out_ogg),
    ], check=True)
    return lufs, gain


# ===========================================================================
#  Main
# ===========================================================================
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="", help="comma separated job names")
    ap.add_argument("--skip-build", action="store_true", help="reuse saved RPPs / raw renders")
    ap.add_argument("--skip-render", action="store_true", help="reuse existing raw wav renders")
    ap.add_argument("--keep-raw", action="store_true")
    args = ap.parse_args()

    only = {x.strip() for x in args.only.split(",") if x.strip()}
    keep = {x.strip() for x in os.environ.get("AC_KEEP", "").split(",") if x.strip()}
    jobs = []
    for name, fn in SFX_BUILDERS.items():
        if (not only or name in only or "sfx" in only) and (not keep or name in keep or "sfx" in keep):
            jobs.append(fn())
    for name, fn in MUSIC_BUILDERS.items():
        stem = "music_" + name
        if (not only or name in only or stem in only or "music" in only) and (not keep or name in keep or stem in keep or "music" in keep):
            jobs.append(fn())

    if not args.skip_build:
        if not REAPER.exists():
            sys.exit(f"REAPER not found at {REAPER}")
        if WORK.exists():
            for f in WORK.glob("*.rpp"):
                f.unlink()
            (WORK / "build.log").unlink(missing_ok=True)
        run_reaper_build(jobs)

    raw_dir = WORK / "raw"
    raw_dir.mkdir(exist_ok=True)
    for job in jobs:
        raw = raw_dir / f"{job.stem}.wav"
        if not args.skip_render:
            print(f"[render] {job.stem} ...", flush=True)
            wav = render_rpp(job.stem)
            shutil.move(str(wav), str(raw))
        if not raw.exists():
            print(f"  !! no raw render for {job.stem}, skipping master")
            continue
        if job.stem.startswith("music_"):
            lufs, gain = master_music(raw, job.loop_len, 2.4, MUSIC_OUT / f"{job.name}.ogg")
            print(f"[music] {job.name}: {lufs} LUFS -> gain {gain:+.1f} dB, loop {job.loop_len:.3f}s -> {MUSIC_OUT / (job.name + '.ogg')}")
        else:
            target, ceil = SFX_MASTER.get(job.name, (-17.0, -1.5))
            peak = {"click": -10.0, "tab": -9.0, "toggle": -8.0}.get(job.name, -6.0)
            gain, lufs = master_sfx(raw, SFX_OUT / f"{job.name}.wav", target, ceil, peak)
            print(f"[sfx] {job.name}: {lufs} LUFS -> gain {gain:+.1f} dB -> {SFX_OUT / (job.name + '.wav')}")

    if not args.keep_raw and not args.skip_render:
        # keep raw renders in WORK/raw for inspection; only remove work RPPs on full builds
        pass
    print("Audio build complete.")


if __name__ == "__main__":
    main()
