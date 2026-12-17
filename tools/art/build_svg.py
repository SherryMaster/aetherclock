#!/usr/bin/env python3
"""Aetherclock vector art generator.

Every icon, the starfield backdrop, the four rotating Orrery rings, the
Meridian gate and the panel ornaments are authored here as plain SVG and
rendered to PNG with rsvg-convert. Keeping the generator in the repo means the
art is reproducible and every glyph shares one stroke language.
"""
import math
import os
import random
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SVG = ROOT / "assets" / "svg"
ICONS = ROOT / "assets" / "icons"
UI = ROOT / "assets" / "ui"
for d in (SVG, ICONS, UI):
    d.mkdir(parents=True, exist_ok=True)

WHITE = "#ffffff"


def poly(points, close=True, fill="none", extra=""):
    pts = " ".join(f"{x:.2f},{y:.2f}" for x, y in points)
    tag = "polygon" if close else "polyline"
    return f'<{tag} points="{pts}" fill="{fill}" stroke="{WHITE}" stroke-width="1.7" stroke-linejoin="round" stroke-linecap="round" {extra}/>'


def polar(cx, cy, r, deg):
    a = math.radians(deg)
    return cx + r * math.cos(a), cy + r * math.sin(a)


def gear_points(cx, cy, r_out, r_in, teeth, phase=0.0):
    pts = []
    step = 360.0 / teeth
    for i in range(teeth):
        a = phase + i * step
        for frac, r in ((0.0, r_in), (0.16, r_in), (0.24, r_out), (0.42, r_out), (0.50, r_in), (0.86, r_in)):
            pts.append(polar(cx, cy, r, a + frac * step))
    return pts


def star_points(cx, cy, r_out, r_in, n, phase=-90.0):
    pts = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        pts.append(polar(cx, cy, r, phase + i * 180.0 / n))
    return pts


# ---------------------------------------------------------------------------
# Icon vocabulary (24x24 grid, stroke #fff — tinted by modulate in Godot)
# ---------------------------------------------------------------------------
ICONS_SRC = {}

ICONS_SRC["well"] = '<ellipse cx="12" cy="16" rx="7.2" ry="3"/><path d="M4.8 16c0-3 3-5.2 7.2-5.2s7.2 2.2 7.2 5.2"/><path d="M12 3.5c-1.6 2-2.4 3.2-2.4 4.4a2.4 2.4 0 0 0 4.8 0c0-1.2-.8-2.4-2.4-4.4z" fill="#fff"/><path d="M7 20.4h10" opacity=".6"/>'
ICONS_SRC["gearmill"] = poly(gear_points(12, 12, 9.4, 7.0, 8, 22.5)) + '<circle cx="12" cy="12" r="3.2"/><circle cx="12" cy="12" r="1.1" fill="#fff"/>'
ICONS_SRC["gear"] = poly(gear_points(12, 12, 9.6, 7.1, 8, 22.5)) + '<circle cx="12" cy="12" r="4.3"/><circle cx="12" cy="12" r="1.5" fill="#fff"/>'
ICONS_SRC["lens"] = '<circle cx="10.8" cy="10.8" r="6.4"/><path d="M15.4 15.4L20.8 20.8"/><path d="M10.8 6.8l1.1 2.9 2.9 1.1-2.9 1.1-1.1 2.9-1.1-2.9-2.9-1.1 2.9-1.1z" fill="#fff"/>'
ICONS_SRC["armillary"] = '<circle cx="12" cy="12" r="3.4" fill="#fff"/><ellipse cx="12" cy="12" rx="9.2" ry="4.2"/><ellipse cx="12" cy="12" rx="4.2" ry="9.2"/><path d="M2.8 12h18.4" opacity=".6"/>'
ICONS_SRC["tidal"] = '<path d="M2 9.2c2.5 0 2.5-2 5-2s2.5 2 5 2 2.5-2 5-2 2.5 2 5 2"/><path d="M2 15.2c2.5 0 2.5-2 5-2s2.5 2 5 2 2.5-2 5-2 2.5 2 5 2"/><circle cx="17.2" cy="4.6" r="2.1"/><path d="M2 20h20" opacity=".4"/>'
ICONS_SRC["kiln"] = '<path d="M4.5 20.5l1.9-8.3h11.2l1.9 8.3z"/><path d="M9 12.2V9.6a3 3 0 0 1 6 0v2.6"/><path d="M12 4.2c1.4 1.8 2.1 3 2.1 4.1a2.1 2.1 0 0 1-4.2 0c0-1.1.7-2.3 2.1-4.1z" fill="#fff"/><path d="M8.5 16.6h7" opacity=".55"/>'
ICONS_SRC["loom"] = '<path d="M5 3.5v17M9.5 3.5v17M14.5 3.5v17M19 3.5v17" opacity=".5"/><path d="M3.5 8.5h17M3.5 15.5h17"/><path d="M8 12c1.3-2 2.6-3 4-3s2.7 1 4 3c-1.3 2-2.6 3-4 3s-2.7-1-4-3z" fill="#fff"/>'
ICONS_SRC["bellows"] = '<path d="M3 8.5l11-3.2v13.4L3 15.5z"/><path d="M7 7.3v9.4M11 6.1v11.8" opacity=".55"/><path d="M14 10.2h3.5l2.5-2v7.6l-2.5-2H14"/><path d="M6 20.5h8" opacity=".5"/>'
ICONS_SRC["press"] = '<path d="M4 3.5h16v3H4z"/><path d="M6.5 6.5v4.2h11V6.5"/><path d="M9.5 10.7v4.6h5v-4.6"/><path d="M12 13.2l.9 1.6 1.7.8-1.7.8-.9 1.6-.9-1.6-1.7-.8 1.7-.8z" fill="#fff" transform="translate(0 -1)"/><path d="M3.5 20.5h17v-2.5h-17z"/>'
ICONS_SRC["eternal"] = '<circle cx="12" cy="12" r="9" stroke-dasharray="2.4 2.5"/><path d="M12 5.8l1.8 4.3 4.6.4-3.5 3 1.1 4.5L12 15.6 8 18l1.1-4.5-3.5-3 4.6-.4z" fill="#fff"/>'
ICONS_SRC["flow"] = '<path d="M2.5 7h11.2a3 3 0 1 0-3-3"/><path d="M2.5 12h15.6a3 3 0 1 1-3 3"/><path d="M2.5 17.2h7.5a2.2 2.2 0 1 1-2.2 2.2"/>'
ICONS_SRC["astral"] = '<circle cx="12" cy="12" r="9.3" opacity=".45"/><path d="M12 3.8l2 6.2 6.2 2-6.2 2-2 6.2-2-6.2-6.2-2 6.2-2z" fill="#fff"/><circle cx="19.4" cy="4.6" r="1.1" fill="#fff"/>'
ICONS_SRC["chrono"] = '<path d="M5.5 3h13M5.5 21h13M7 3c0 4.2 2 6.4 5 9-3 2.6-5 4.8-5 9M17 3c0 4.2-2 6.4-5 9 3 2.6 5 4.8 5 9"/><path d="M9.2 17.8c.7-1.4 1.6-2.3 2.8-2.3s2.1.9 2.8 2.3z" fill="#fff"/>'
ICONS_SRC["nova"] = poly(star_points(12, 12, 9.8, 4.4, 8, -90)) + '<circle cx="12" cy="12" r="2.2" fill="#fff"/>'
ICONS_SRC["spark"] = '<path d="M10.5 3.5l1.8 5.6 5.7 1.9-5.7 1.9-1.8 5.6-1.8-5.6-5.7-1.9 5.7-1.9z" fill="#fff"/><path d="M18.5 14.5l.8 2.4 2.4.8-2.4.8-.8 2.4-.8-2.4-2.4-.8 2.4-.8z" fill="#fff"/>'
ICONS_SRC["eye"] = '<path d="M2.5 12S6 5.4 12 5.4 21.5 12 21.5 12 18 18.6 12 18.6 2.5 12 2.5 12z"/><circle cx="12" cy="12" r="3.4"/><circle cx="12" cy="12" r="1.3" fill="#fff"/>'
ICONS_SRC["ledger"] = '<path d="M5 4h11.5A1.5 1.5 0 0 1 18 5.5V20H6.5A1.5 1.5 0 0 1 5 18.5z"/><path d="M9.2 4v16"/><path d="M12 8.4h3.4M12 11.6h3.4M12 14.8h2.4" /><circle cx="7" cy="7" r="0.9" fill="#fff"/><circle cx="7" cy="10.5" r="0.9" fill="#fff"/>'
ICONS_SRC["abacus"] = '<rect x="4" y="3" width="16" height="18" rx="1.6"/><path d="M12 3v18"/><path d="M4 8.2h16M4 13.2h16M4 18h16" opacity=".7"/><circle cx="8" cy="8.2" r="1.5" fill="#fff"/><circle cx="16" cy="13.2" r="1.5" fill="#fff"/><circle cx="9" cy="18" r="1.5" fill="#fff"/>'
ICONS_SRC["crystal"] = '<path d="M12 2.4l6.6 6.2-2.6 10.6L12 21.6 6 19.2 3.4 8.6z"/><path d="M3.4 8.6h17.2M12 2.4L8.2 8.6 12 21.6l3.8-13"/><path d="M8.2 8.6L6 19.2M15.8 8.6L18 19.2" opacity=".55"/>'
ICONS_SRC["wave"] = '<path d="M2 12c2.5-5.2 5-5.2 7.5 0s5 5.2 7.5 0 3.2-3.8 5-2.8"/><path d="M2 17.4c2.5-3.2 5-3.2 7.5 0s5 3.2 7.5 0" opacity=".5"/>'
ICONS_SRC["comet"] = '<path d="M15.4 8.6l5.2-5.2M12.6 6.8l5.2-4.6M18 11.4l4-3.6" opacity=".65"/><circle cx="9" cy="15" r="5"/><path d="M7.4 13.2l3.4 3.6" opacity=".7"/><circle cx="7.6" cy="13.6" r="1" fill="#fff"/>'
ICONS_SRC["pillar"] = '<path d="M4.5 4h15M6 6.8h12M8 6.8v10.6M16 6.8v10.6M5.2 17.4h13.6M3.8 20.5h16.4"/><path d="M10 6.8v10.6M14 6.8v10.6" opacity=".45"/>'
ICONS_SRC["infinity"] = '<path d="M8 8.2c-2.4 0-4.3 1.7-4.3 3.8s1.9 3.8 4.3 3.8c3.8 0 4.2-7.6 8-7.6 2.4 0 4.3 1.7 4.3 3.8s-1.9 3.8-4.3 3.8c-3.8 0-4.2-7.6-8-7.6z"/>'
ICONS_SRC["hand"] = '<path d="M2.8 7.6h10.5a2.6 2.6 0 1 0-2.6-2.6"/><path d="M2.8 12h15.4a2.6 2.6 0 1 1-2.6 2.6"/><path d="M2.8 16.4h7.8a2.2 2.2 0 1 1-2.2 2.2"/><path d="M19.5 7.2l2 1.6-2 1.6" opacity=".6"/>'
ICONS_SRC["tools"] = '<path d="M14.4 3.4a4.6 4.6 0 0 0-4 6.5L3.5 16.8 7.2 20.5l6.9-6.9a4.6 4.6 0 0 0 6.5-4l-3 3-2.6-.5-.5-2.6 2.9-3a4.6 4.6 0 0 0-3-2.1z"/>'
ICONS_SRC["gauge"] = '<path d="M3.6 16.6a8.4 8.4 0 1 1 16.8 0"/><path d="M12 16.4l4.2-4.6"/><circle cx="12" cy="16.4" r="1.6" fill="#fff"/><path d="M3.6 19.6h16.8" opacity=".5"/><path d="M5.6 10.2l1.1.7M12 6.4v1.3M18.4 10.2l-1.1.7" opacity=".7"/>'
ICONS_SRC["wrench"] = '<path d="M20.6 6.1a5 5 0 0 1-6.9 6L5 20.7 3.3 19l8.7-8.7a5 5 0 0 1 6-6.9l-3.1 3.1.9 2.8 2.8.9z"/>'
ICONS_SRC["cart"] = '<path d="M2.6 4h2.8l2.4 10.6h10.6L20.6 7H6.2"/><circle cx="9" cy="19.2" r="1.6" fill="#fff"/><circle cx="16.6" cy="19.2" r="1.6" fill="#fff"/><path d="M8 10.6h10.6" opacity=".5"/>'
ICONS_SRC["spring"] = '<path d="M7 3h10M7 21h10M8 5l7.5 2.6L8 10.2l7.5 2.6L8 15.4l7.5 2.6L8 19"/>'
ICONS_SRC["flywheel"] = '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="2.3" fill="#fff"/><path d="M12 4v5.7M12 14.3V20M4 12h5.7M14.3 12H20M6.3 6.3l4 4M13.7 13.7l4 4M17.7 6.3l-4 4M10.3 13.7l-4 4"/><path d="M2 5.2A10.8 10.8 0 0 0 3.2 18.4" opacity=".5"/>'
ICONS_SRC["weight"] = '<path d="M6 8h12l2.6 12.2h-17.2z"/><path d="M9 8V6.2a3 3 0 0 1 6 0V8"/><path d="M9.6 12.6h4.8M9.6 15.8h4.8" opacity=".55"/>'
ICONS_SRC["loop"] = '<path d="M20.2 12a8.2 8.2 0 1 1-2.8-6.2"/><path d="M20.4 4v5.2h-5.2"/>'
ICONS_SRC["book"] = '<path d="M12 6.6C10 5 7.5 4.5 3.8 5v13.2c3.7-.5 6.2 0 8.2 1.5 2-1.5 4.5-2 8.2-1.5V5C16.5 4.5 14 5 12 6.6z"/><path d="M12 6.6v13.1"/><path d="M6.6 9h2.8M6.6 12h2.8M14.6 9h2.8M14.6 12h2.8" opacity=".55"/>'
ICONS_SRC["star"] = poly(star_points(12, 12.4, 9.6, 4.2, 5, -90)) + '<circle cx="12" cy="12" r="1.2" fill="#fff"/>'
ICONS_SRC["orrery"] = '<circle cx="12" cy="12" r="2.2" fill="#fff"/><ellipse cx="12" cy="12" rx="9.6" ry="4.6" transform="rotate(-25 12 12)"/><circle cx="19.6" cy="7.4" r="1.6" fill="#fff"/><circle cx="12" cy="12" r="8.6" opacity=".35" stroke-dasharray="2 2.6"/><path d="M5 19.5l2-2" opacity=".5"/>'
ICONS_SRC["clock"] = '<circle cx="12" cy="12" r="9"/><path d="M12 6.8V12l3.6 2.2"/><circle cx="12" cy="12" r="1.1" fill="#fff"/><path d="M12 2.4v1.4M12 20.2v1.4M2.4 12h1.4M20.2 12h1.4" opacity=".6"/>'
ICONS_SRC["hourglass"] = ICONS_SRC["chrono"]
ICONS_SRC["flag"] = '<path d="M6 21V3.6"/><path d="M6 4.6c3-2 5.6 2 9.4 0v8.2c-3.8 2-6.4-2-9.4 0"/><path d="M4 21h5" opacity=".6"/>'
ICONS_SRC["moon"] = '<path d="M19.6 14.4A8.2 8.2 0 0 1 9.6 4.4a8.6 8.6 0 1 0 10 10z"/><path d="M16.8 5.8l.7 2 2 .7-2 .7-.7 2-.7-2-2-.7 2-.7z" fill="#fff"/>'
ICONS_SRC["key"] = '<circle cx="7.4" cy="15.6" r="4.1"/><path d="M10.4 12.6L20.4 2.8M15.8 7.4l3 3M18.4 4.8l2.2 2.2"/><circle cx="7.4" cy="15.6" r="1.2" fill="#fff"/>'
ICONS_SRC["bolt"] = '<path d="M13.4 2.3L4.4 13.6h6.4L9.2 21.7 19.8 9.6h-6.9z" fill="#fff"/>'
ICONS_SRC["heart"] = '<path d="M12 20.6S3.4 15.6 3.4 9.3A4.9 4.9 0 0 1 12 6.2a4.9 4.9 0 0 1 8.6 3.1c0 6.3-8.6 11.3-8.6 11.3z"/><path d="M7.6 9.4c.2-1.2 1-1.9 2.2-2" opacity=".6"/>'
ICONS_SRC["echo"] = '<circle cx="5.6" cy="12" r="2" fill="#fff"/><path d="M9.6 7.4a6.6 6.6 0 0 1 0 9.2M13.2 5a10.2 10.2 0 0 1 0 14M16.8 2.6a13.8 13.8 0 0 1 0 18.8" opacity=".85"/>'
ICONS_SRC["sun"] = '<circle cx="12" cy="12" r="4.2"/><circle cx="12" cy="12" r="1.4" fill="#fff"/><path d="M12 2.4v2.8M12 18.8v2.8M2.4 12h2.8M18.8 12h2.8M5.2 5.2l2 2M16.8 16.8l2 2M18.8 5.2l-2 2M7.2 16.8l-2 2"/>'
ICONS_SRC["flame"] = '<path d="M12 21.2c-3.9 0-6.6-2.7-6.6-6.2 0-3.3 2.3-5.4 3.9-7.5 1.3-1.8 1.9-3.5 1.9-5 3.5 2.2 8 6.1 8 12.1 0 3.8-2.9 6.6-7.2 6.6z"/><path d="M12 21.2c-1.9 0-3.3-1.4-3.3-3.2 0-1.7 1.2-2.7 2-4.4.8 1 1.3 1.5 2 2.4.8 1 1.2 1.7 1.2 2.6 0 1.5-.9 2.6-1.9 2.6z" fill="#fff"/>'
ICONS_SRC["boom"] = poly(star_points(12, 12, 10, 4.2, 12, -90)) + '<circle cx="12" cy="12" r="2.4" fill="#fff"/>'
ICONS_SRC["shield"] = '<path d="M12 2.6l8.2 3v6c0 4.8-3.4 8.4-8.2 10.2-4.8-1.8-8.2-5.4-8.2-10.2v-6z"/><path d="M12 7.2v9M8.4 10.6h7.2" opacity=".7"/>'
# --- UI glyphs
ICONS_SRC["lock"] = '<rect x="4.6" y="10.4" width="14.8" height="10.2" rx="1.8"/><path d="M8 10.4V7.6a4 4 0 0 1 8 0v2.8"/><circle cx="12" cy="15.4" r="1.5" fill="#fff"/><path d="M12 16.6v1.6"/>'
ICONS_SRC["check"] = '<path d="M4.4 12.6l5.2 5.2L19.8 6.4"/>'
ICONS_SRC["close"] = '<path d="M5.2 5.2l13.6 13.6M18.8 5.2L5.2 18.8"/>'
ICONS_SRC["search"] = '<circle cx="10.6" cy="10.6" r="6.6"/><path d="M15.5 15.5L20.8 20.8"/>'
ICONS_SRC["plus"] = '<path d="M12 4.2v15.6M4.2 12h15.6"/>'
ICONS_SRC["minus"] = '<path d="M4.2 12h15.6"/>'
ICONS_SRC["save"] = '<path d="M4.2 4.2h12l3.8 3.8v12H4.2z"/><path d="M8 4.2v4.8h7.4V4.2M8 20V14h8v6"/>'
ICONS_SRC["share"] = '<circle cx="18" cy="5.2" r="2.6"/><circle cx="6" cy="12" r="2.6"/><circle cx="18" cy="18.8" r="2.6"/><path d="M8.3 10.7l7.4-4.2M8.3 13.3l7.4 4.2"/>'
ICONS_SRC["sound"] = '<path d="M3 9.4h4.2l5.2-4.2v13.6l-5.2-4.2H3z"/><path d="M15.2 9a4.4 4.4 0 0 1 0 6M18 6.2a8.4 8.4 0 0 1 0 11.6"/>'
ICONS_SRC["music"] = '<path d="M9.2 18V4.8l11.2-2v13.4"/><circle cx="6.6" cy="18" r="2.6"/><circle cx="17.8" cy="16.2" r="2.6"/>'
ICONS_SRC["info"] = '<circle cx="12" cy="12" r="9"/><path d="M12 11v5.6"/><circle cx="12" cy="7.6" r="1.25" fill="#fff"/>'
ICONS_SRC["warning"] = '<path d="M12 3.6l9.6 16.6H2.4z"/><path d="M12 9.4v5.2"/><circle cx="12" cy="17.2" r="1.15" fill="#fff"/>'
ICONS_SRC["trophy"] = '<path d="M7.2 3.8h9.6v4.4a4.8 4.8 0 0 1-9.6 0z"/><path d="M7.2 5.2H4.2v1.6a3 3 0 0 0 3 3M16.8 5.2h3v1.6a3 3 0 0 1-3 3M12 13v4.2M8.2 20.4h7.6M9.6 17.2h4.8v3.2H9.6z"/>'
ICONS_SRC["target"] = '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="5"/><circle cx="12" cy="12" r="1.5" fill="#fff"/>'
ICONS_SRC["speed"] = ICONS_SRC["gauge"]
ICONS_SRC["reset"] = ICONS_SRC["loop"]
ICONS_SRC["arrow_right"] = '<path d="M4 12h15M13 6l6 6-6 6"/>'
ICONS_SRC["arrow_down"] = '<path d="M12 4v15M6 13l6 6 6-6"/>'
ICONS_SRC["upgrade"] = '<path d="M12 20V4.5M6 10.5l6-6 6 6"/><path d="M5 20.5h14" opacity=".6"/>'
ICONS_SRC["auto"] = '<path d="M20 12a8 8 0 0 1-14.3 4.6M4 12a8 8 0 0 1 14.3-4.6"/><path d="M18.6 3.4v4.2h-4.2M5.4 20.6v-4.2h4.2"/>'
ICONS_SRC["zenith"] = '<circle cx="12" cy="12" r="4" fill="#fff"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9l2.2 2.2M16.9 16.9l2.2 2.2M19.1 4.9l-2.2 2.2M7.1 16.9l-2.2 2.2"/>'


def write_icon(name, inner):
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" '
           f'fill="none" stroke="{WHITE}" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">{inner}</svg>')
    (SVG / "icons").mkdir(parents=True, exist_ok=True)
    (SVG / "icons" / f"{name}.svg").write_text(svg)


# ---------------------------------------------------------------------------
# Backdrop
# ---------------------------------------------------------------------------
def build_background():
    rnd = random.Random(20261217)
    W, H = 1600, 900
    cx, cy = 800, 372
    parts = []
    parts.append(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">')
    parts.append('''<defs>
  <radialGradient id="sky" cx="50%" cy="40%" r="78%">
    <stop offset="0%" stop-color="#1a2544"/>
    <stop offset="42%" stop-color="#0f172b"/>
    <stop offset="100%" stop-color="#060910"/>
  </radialGradient>
  <radialGradient id="nebA" cx="50%" cy="50%" r="50%">
    <stop offset="0%" stop-color="#7a55e8" stop-opacity="0.26"/>
    <stop offset="55%" stop-color="#4a39a8" stop-opacity="0.08"/>
    <stop offset="100%" stop-color="#4a39a8" stop-opacity="0"/>
  </radialGradient>
  <radialGradient id="nebB" cx="50%" cy="50%" r="50%">
    <stop offset="0%" stop-color="#2fb6ac" stop-opacity="0.20"/>
    <stop offset="55%" stop-color="#1a6c7c" stop-opacity="0.06"/>
    <stop offset="100%" stop-color="#1a6c7c" stop-opacity="0"/>
  </radialGradient>
  <radialGradient id="nebC" cx="50%" cy="50%" r="50%">
    <stop offset="0%" stop-color="#e8a84f" stop-opacity="0.14"/>
    <stop offset="60%" stop-color="#a06a2c" stop-opacity="0.04"/>
    <stop offset="100%" stop-color="#a06a2c" stop-opacity="0"/>
  </radialGradient>
  <radialGradient id="vig" cx="50%" cy="46%" r="72%">
    <stop offset="55%" stop-color="#04060c" stop-opacity="0"/>
    <stop offset="100%" stop-color="#04060c" stop-opacity="0.72"/>
  </radialGradient>
  <radialGradient id="coreGlow" cx="50%" cy="50%" r="50%">
    <stop offset="0%" stop-color="#f6d58d" stop-opacity="0.20"/>
    <stop offset="45%" stop-color="#c98c3e" stop-opacity="0.07"/>
    <stop offset="100%" stop-color="#c98c3e" stop-opacity="0"/>
  </radialGradient>
</defs>''')
    parts.append(f'<rect width="{W}" height="{H}" fill="url(#sky)"/>')
    parts.append(f'<ellipse cx="300" cy="210" rx="560" ry="420" fill="url(#nebA)"/>')
    parts.append(f'<ellipse cx="1300" cy="300" rx="520" ry="430" fill="url(#nebB)"/>')
    parts.append(f'<ellipse cx="820" cy="760" rx="760" ry="330" fill="url(#nebC)"/>')
    # Faint orbital arcs around where the Orrery sits.
    for r, op, dash, sw in [(300, 0.10, "1 7", 1.0), (390, 0.08, "", 1.0), (500, 0.07, "3 9", 1.0), (640, 0.055, "", 1.0), (790, 0.045, "", 1.0)]:
        d = f' stroke-dasharray="{dash}"' if dash else ""
        parts.append(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="#d9a24b" stroke-opacity="{op}" stroke-width="{sw}"{d}/>')
    # A second off-centre compass motif upper-left, faint.
    for r in (60, 96, 140):
        parts.append(f'<circle cx="150" cy="140" r="{r}" fill="none" stroke="#5fd6c8" stroke-opacity="0.06" stroke-width="1"/>')
    # Constellation groups: hand-placed anchors joined by hairlines.
    constellations = [
        [(120, 620), (185, 575), (260, 595), (310, 650), (255, 705), (180, 690)],
        [(1310, 120), (1385, 90), (1460, 128), (1495, 200), (1425, 232), (1350, 196)],
        [(1120, 760), (1195, 730), (1265, 765), (1250, 830), (1165, 842)],
        [(420, 110), (470, 70), (540, 92), (560, 140)],
    ]
    for group in constellations:
        pts = " ".join(f"{x},{y}" for x, y in group)
        parts.append(f'<polyline points="{pts}" fill="none" stroke="#9fb4e8" stroke-opacity="0.13" stroke-width="1"/>')
        for x, y in group:
            parts.append(f'<circle cx="{x}" cy="{y}" r="{rnd.choice([1.6, 2.0, 2.4])}" fill="#e9e0cb" fill-opacity="0.55"/>')
    # Star field.
    for i in range(330):
        x = rnd.uniform(0, W)
        y = rnd.uniform(0, H)
        r = rnd.choice([0.5, 0.6, 0.7, 0.9, 1.1, 1.4, 1.8])
        op = rnd.uniform(0.18, 0.72)
        col = rnd.choice(["#f4ecd9", "#dfe8ff", "#f6dca6", "#bcd8f2"])
        parts.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r}" fill="{col}" fill-opacity="{op:.2f}"/>')
    # Sparkle stars (four-point crosses).
    for _ in range(16):
        x = rnd.uniform(40, W - 40)
        y = rnd.uniform(30, H - 60)
        L = rnd.uniform(4.0, 9.0)
        op = rnd.uniform(0.35, 0.8)
        parts.append(f'<path d="M{x:.1f} {y - L:.1f}L{x + L * 0.18:.1f} {y - L * 0.18:.1f}L{x + L:.1f} {y:.1f}L{x + L * 0.18:.1f} {y + L * 0.18:.1f}L{x:.1f} {y + L:.1f}L{x - L * 0.18:.1f} {y + L * 0.18:.1f}L{x - L:.1f} {y:.1f}L{x - L * 0.18:.1f} {y - L * 0.18:.1f}Z" fill="#f6e6c0" fill-opacity="{op:.2f}"/>')
    # Central warm glow behind the Orrery.
    parts.append(f'<circle cx="{cx}" cy="{cy}" r="470" fill="url(#coreGlow)"/>')
    parts.append(f'<rect width="{W}" height="{H}" fill="url(#vig)"/>')
    parts.append('</svg>')
    (SVG / "bg_sky.svg").write_text("\n".join(parts))


# ---------------------------------------------------------------------------
# Orrery layers (1024x1024, transparent)
# ---------------------------------------------------------------------------
def build_orrery():
    S = 1024
    C = S / 2
    # ---- Outer brass ring
    p = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}">']
    p.append('''<defs>
  <linearGradient id="brass" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0%" stop-color="#fbe3ae"/><stop offset="30%" stop-color="#e0aa57"/>
    <stop offset="62%" stop-color="#a8732f"/><stop offset="82%" stop-color="#e8bb6d"/><stop offset="100%" stop-color="#8f5f26"/>
  </linearGradient>
  <linearGradient id="brassDim" x1="0" y1="1" x2="1" y2="0">
    <stop offset="0%" stop-color="#6e4c22"/><stop offset="50%" stop-color="#c28f47"/><stop offset="100%" stop-color="#7d5827"/>
  </linearGradient>
</defs>''')
    # Outer soft glow ring and main rings
    p.append(f'<circle cx="{C}" cy="{C}" r="486" fill="none" stroke="#e6b35a" stroke-opacity="0.10" stroke-width="18"/>')
    p.append(f'<circle cx="{C}" cy="{C}" r="492" fill="none" stroke="url(#brassDim)" stroke-width="5"/>')
    p.append(f'<circle cx="{C}" cy="{C}" r="470" fill="none" stroke="url(#brass)" stroke-width="10"/>')
    p.append(f'<circle cx="{C}" cy="{C}" r="452" fill="none" stroke="url(#brassDim)" stroke-width="2.5"/>')
    p.append(f'<circle cx="{C}" cy="{C}" r="414" fill="none" stroke="url(#brass)" stroke-width="4"/>')
    p.append(f'<circle cx="{C}" cy="{C}" r="402" fill="none" stroke="#e6b35a" stroke-opacity="0.45" stroke-width="1.5"/>')
    # Tick marks (every 3 degrees; longer every 15; gold accent every 30)
    for i in range(120):
        deg = i * 3.0
        long_tick = (i % 5 == 0)
        mid_tick = (i % 10 == 0)
        r1 = 414
        r2 = 448 if mid_tick else (432 if long_tick else 424)
        x1, y1 = polar(C, C, r1, deg)
        x2, y2 = polar(C, C, r2, deg)
        col = "#f6d58d" if mid_tick else "#d9a24b"
        op = 0.95 if mid_tick else (0.7 if long_tick else 0.45)
        w = 3.2 if mid_tick else (2.2 if long_tick else 1.4)
        p.append(f'<line x1="{x1:.2f}" y1="{y1:.2f}" x2="{x2:.2f}" y2="{y2:.2f}" stroke="{col}" stroke-opacity="{op}" stroke-width="{w}" stroke-linecap="round"/>')
    # Zodiac-like glyphs on the outer band at 12 positions: simple geometric sigils.
    for k in range(12):
        deg = k * 30.0
        x, y = polar(C, C, 372, deg)
        p.append(f'<g transform="translate({x:.2f} {y:.2f}) rotate({deg + 90:.1f})" stroke="#e9c27a" stroke-opacity="0.85" fill="none" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">')
        kind = k % 6
        if kind == 0:
            p.append('<circle r="14"/><circle r="4" fill="#f6d58d" stroke="none"/>')
        elif kind == 1:
            p.append('<path d="M-13 16L0 -17L13 16M-8 6H8"/>')
        elif kind == 2:
            p.append('<path d="M-14 0A14 14 0 0 1 14 0M-14 12H14"/><circle cx="7" cy="-7" r="3.5" fill="#f6d58d" stroke="none"/>')
        elif kind == 3:
            p.append('<rect x="-11" y="-11" width="22" height="22" transform="rotate(45)"/><circle r="5"/>')
        elif kind == 4:
            p.append('<path d="M0 -17V17M-14 -8L14 8M14 -8L-14 8"/>')
        else:
            p.append('<path d="M-15 10C-6 -16 6 -16 15 10M-9 14C-4 0 4 0 9 14"/>')
        p.append('</g>')
    # Cardinal diamonds and orbital "planets" riding the outer ring.
    for k in range(4):
        deg = 45 + k * 90
        x, y = polar(C, C, 470, deg)
        p.append(f'<g transform="translate({x:.2f} {y:.2f}) rotate({deg + 45:.1f})"><rect x="-24" y="-24" width="48" height="48" rx="5" fill="#101a2c" stroke="url(#brass)" stroke-width="6"/><rect x="-10" y="-10" width="20" height="20" transform="rotate(45)" fill="#f6d58d"/></g>')
    for k, (deg, r_col, r_orbit) in enumerate([(22, "#5fd6c8", 470), (108, "#a58bff", 470), (203, "#ffb867", 470), (292, "#f4e9d8", 470)]):
        x, y = polar(C, C, r_orbit, deg)
        p.append(f'<circle cx="{x:.2f}" cy="{y:.2f}" r="22" fill="#0b1220" stroke="{r_col}" stroke-width="5"/>')
        p.append(f'<circle cx="{x:.2f}" cy="{y:.2f}" r="9" fill="{r_col}"/>')
        p.append(f'<circle cx="{x - 3:.2f}" cy="{y - 3:.2f}" r="3" fill="#ffffff" fill-opacity="0.7"/>')
    p.append('</svg>')
    (SVG / "orrery_outer.svg").write_text("\n".join(p))

    # ---- Middle cyan astrolabe ring
    p = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}">']
    p.append('''<defs>
  <linearGradient id="teal" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0%" stop-color="#c8fff7"/><stop offset="35%" stop-color="#5fd6c8"/>
    <stop offset="70%" stop-color="#1c7f88"/><stop offset="100%" stop-color="#8ef0e4"/>
  </linearGradient>
  <radialGradient id="tealGlow" cx="50%" cy="50%" r="50%">
    <stop offset="70%" stop-color="#5fd6c8" stop-opacity="0"/><stop offset="92%" stop-color="#5fd6c8" stop-opacity="0.16"/><stop offset="100%" stop-color="#5fd6c8" stop-opacity="0"/>
  </radialGradient>
</defs>''')
    p.append(f'<circle cx="{C}" cy="{C}" r="340" fill="url(#tealGlow)"/>')
    p.append(f'<circle cx="{C}" cy="{C}" r="334" fill="none" stroke="url(#teal)" stroke-width="7"/>')
    p.append(f'<circle cx="{C}" cy="{C}" r="318" fill="none" stroke="#5fd6c8" stroke-opacity="0.55" stroke-width="2"/>')
    p.append(f'<circle cx="{C}" cy="{C}" r="278" fill="none" stroke="#5fd6c8" stroke-opacity="0.45" stroke-width="2" stroke-dasharray="2 9" stroke-linecap="round"/>')
    # 24 radial spokes with inner teeth (clockwork).
    for i in range(24):
        deg = i * 15.0 + 7.5
        a1 = 290 if i % 2 == 0 else 302
        x1, y1 = polar(C, C, a1, deg)
        x2, y2 = polar(C, C, 318, deg)
        p.append(f'<line x1="{x1:.2f}" y1="{y1:.2f}" x2="{x2:.2f}" y2="{y2:.2f}" stroke="#8ef0e4" stroke-opacity="{0.8 if i % 2 == 0 else 0.45}" stroke-width="{3 if i % 2 == 0 else 1.8}" stroke-linecap="round"/>')
    # Inner gear-teeth ring motif
    teeth = gear_points(C, C, 300, 280, 36, 0.0)
    p.append(poly(teeth).replace('stroke="#ffffff"', 'stroke="#5fd6c8"').replace('stroke-width="1.7"', 'stroke-width="2" opacity="0.55"'))
    # Four larger compass nodes
    for k in range(4):
        deg = k * 90 + 45
        x, y = polar(C, C, 300, deg)
        p.append(f'<g transform="translate({x:.2f} {y:.2f}) rotate({deg + 45:.1f})"><rect x="-21" y="-21" width="42" height="42" rx="4" fill="#0c1524" stroke="url(#teal)" stroke-width="4"/><circle r="7" fill="#5fd6c8"/><circle r="2.5" fill="#eafffb"/></g>')
    # Eight small turquoise jewels on the ring
    for k in range(8):
        x, y = polar(C, C, 334, k * 45 + 22.5)
        p.append(f'<circle cx="{x:.2f}" cy="{y:.2f}" r="8" fill="#0c1524" stroke="#8ef0e4" stroke-width="2.5"/><circle cx="{x:.2f}" cy="{y:.2f}" r="3.2" fill="#c8fff7"/>')
    p.append('</svg>')
    (SVG / "orrery_mid.svg").write_text("\n".join(p))

    # ---- Inner violet armillary
    p = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}">']
    p.append('''<defs>
  <linearGradient id="violet" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0%" stop-color="#e3d6ff"/><stop offset="40%" stop-color="#a58bff"/>
    <stop offset="75%" stop-color="#5a40b8"/><stop offset="100%" stop-color="#c9b8ff"/>
  </linearGradient>
</defs>''')
    p.append(f'<circle cx="{C}" cy="{C}" r="224" fill="none" stroke="url(#violet)" stroke-width="5"/>')
    p.append(f'<circle cx="{C}" cy="{C}" r="204" fill="none" stroke="#a58bff" stroke-opacity="0.5" stroke-width="2"/>')
    # Armillary ellipses at three angles
    for deg, sw, op, col in [(0, 3.2, 0.85, "url(#violet)"), (60, 3.2, 0.8, "url(#violet)"), (120, 3.2, 0.8, "url(#violet)"), (30, 1.8, 0.5, "#d9c7ff"), (150, 1.8, 0.5, "#d9c7ff")]:
        rx = 196 if sw > 2 else 160
        p.append(f'<ellipse cx="{C}" cy="{C}" rx="{rx}" ry="{rx * 0.42:.1f}" fill="none" stroke="{col}" stroke-opacity="{op}" stroke-width="{sw}" transform="rotate({deg} {C} {C})"/>')
    # Compass star
    sp = star_points(C, C, 176, 58, 4, -90)
    p.append(f'<polygon points="{" ".join(f"{x:.1f},{y:.1f}" for x, y in sp)}" fill="#a58bff" fill-opacity="0.10" stroke="#d9c7ff" stroke-opacity="0.65" stroke-width="2.5" stroke-linejoin="round"/>')
    # Little orbit nodes
    for k, (deg, col) in enumerate([(18, "#e9e0cb"), (138, "#5fd6c8"), (258, "#ffb867")]):
        x, y = polar(C, C, 204, deg)
        p.append(f'<circle cx="{x:.2f}" cy="{y:.2f}" r="9" fill="#0c1322" stroke="{col}" stroke-width="3"/><circle cx="{x:.2f}" cy="{y:.2f}" r="3.5" fill="{col}"/>')
    p.append('</svg>')
    (SVG / "orrery_inner.svg").write_text("\n".join(p))

    # ---- Radiant core
    p = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}">']
    p.append('''<defs>
  <radialGradient id="core" cx="50%" cy="50%" r="50%">
    <stop offset="0%" stop-color="#ffffff"/><stop offset="16%" stop-color="#fff3cf"/>
    <stop offset="36%" stop-color="#f6c66d" stop-opacity="0.95"/><stop offset="62%" stop-color="#e08b3a" stop-opacity="0.45"/>
    <stop offset="100%" stop-color="#a4582a" stop-opacity="0"/>
  </radialGradient>
  <radialGradient id="coreHalo" cx="50%" cy="50%" r="50%">
    <stop offset="0%" stop-color="#a58bff" stop-opacity="0.5"/><stop offset="55%" stop-color="#6a4bd0" stop-opacity="0.14"/><stop offset="100%" stop-color="#6a4bd0" stop-opacity="0"/>
  </radialGradient>
</defs>''')
    p.append(f'<circle cx="{C}" cy="{C}" r="250" fill="url(#coreHalo)"/>')
    # Rays: 16 alternating long/short tapered beams
    rays = []
    for i in range(32):
        deg = i * 11.25 - 90
        L = 196 if i % 4 == 0 else (150 if i % 2 == 0 else 104)
        w_deg = 1.5 if i % 4 == 0 else 2.2
        a = polar(C, C, L, deg)
        b = polar(C, C, 30, deg - w_deg)
        c = polar(C, C, 30, deg + w_deg)
        rays.append(f"{a[0]:.1f},{a[1]:.1f} {b[0]:.1f},{b[1]:.1f} {c[0]:.1f},{c[1]:.1f}")
    p.append(f'<g fill="#f6d58d" fill-opacity="0.5">')
    for t in rays:
        p.append(f'<polygon points="{t}"/>')
    p.append('</g>')
    p.append(f'<circle cx="{C}" cy="{C}" r="210" fill="url(#core)"/>')
    p.append(f'<circle cx="{C}" cy="{C}" r="66" fill="none" stroke="#fff3cf" stroke-opacity="0.9" stroke-width="3"/>')
    p.append(f'<circle cx="{C}" cy="{C}" r="84" fill="none" stroke="#f6c66d" stroke-opacity="0.5" stroke-width="2" stroke-dasharray="3 10" stroke-linecap="round"/>')
    p.append('</svg>')
    (SVG / "orrery_core.svg").write_text("\n".join(p))


# ---------------------------------------------------------------------------
# Meridian gate (Ascension hero art)
# ---------------------------------------------------------------------------
def build_gate():
    S = 900
    C = S / 2
    p = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}">']
    p.append('''<defs>
  <radialGradient id="sun" cx="50%" cy="50%" r="50%">
    <stop offset="0%" stop-color="#fffbe9"/><stop offset="30%" stop-color="#ffe3a1"/>
    <stop offset="55%" stop-color="#f0a94d" stop-opacity="0.85"/><stop offset="100%" stop-color="#a55d2a" stop-opacity="0"/>
  </radialGradient>
  <radialGradient id="halo" cx="50%" cy="50%" r="50%">
    <stop offset="0%" stop-color="#a58bff" stop-opacity="0.35"/><stop offset="60%" stop-color="#5a40b8" stop-opacity="0.10"/><stop offset="100%" stop-color="#5a40b8" stop-opacity="0"/>
  </radialGradient>
  <linearGradient id="gold" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0%" stop-color="#fbe3ae"/><stop offset="45%" stop-color="#d9a24b"/><stop offset="100%" stop-color="#8a5a24"/>
  </linearGradient>
  <linearGradient id="pillar" x1="0" y1="0" x2="1" y2="0">
    <stop offset="0%" stop-color="#4a3720"/><stop offset="35%" stop-color="#c7934a"/><stop offset="60%" stop-color="#8f642d"/><stop offset="100%" stop-color="#33261a"/>
  </linearGradient>
  <linearGradient id="void" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0%" stop-color="#0a0f1f" stop-opacity="0.9"/><stop offset="100%" stop-color="#1a1236" stop-opacity="0.95"/>
  </linearGradient>
</defs>''')
    p.append(f'<circle cx="{C}" cy="400" r="430" fill="url(#halo)"/>')
    # Back rings
    for r, op, dash, sw in [(392, 0.5, "", 2.2), (356, 0.35, "3 10", 2.0), (300, 0.28, "", 1.5)]:
        d = f' stroke-dasharray="{dash}"' if dash else ""
        p.append(f'<circle cx="{C}" cy="400" r="{r}" fill="none" stroke="#e6b35a" stroke-opacity="{op}" stroke-width="{sw}"{d}/>')
    # Rising sun behind the arch
    p.append(f'<circle cx="{C}" cy="370" r="250" fill="url(#sun)"/>')
    for i in range(24):
        deg = i * 15.0 - 90
        L = 240 if i % 2 == 0 else 196
        x1, y1 = polar(C, 400, 132, deg)
        x2, y2 = polar(C, 400, L, deg)
        p.append(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="#ffd98f" stroke-opacity="{0.5 if i % 2 == 0 else 0.28}" stroke-width="{4 if i % 2 == 0 else 2.2}" stroke-linecap="round"/>')
    # Horizon line / steps
    p.append(f'<path d="M70 760H830" stroke="url(#gold)" stroke-width="4" stroke-linecap="round"/>')
    for i, w in enumerate([330, 260, 190]):
        p.append(f'<rect x="{C - w}" y="{742 + i * 0}" width="{w * 2}" height="0" fill="none"/>')
    # Gate: two pillars + arch (drawn as thick stroked path with inner void)
    arch = f"M270 760V400A180 180 0 0 1 630 400V760"
    p.append(f'<path d="{arch}" fill="none" stroke="#0b1220" stroke-width="74" stroke-linejoin="round"/>')
    p.append(f'<path d="{arch}" fill="none" stroke="url(#pillar)" stroke-width="58" stroke-linejoin="round"/>')
    p.append(f'<path d="{arch}" fill="none" stroke="#f6d58d" stroke-opacity="0.35" stroke-width="2" stroke-linejoin="round" transform="translate(-14 0)"/>')
    # Inner doorway glow
    p.append(f'<path d="M300 760V404A150 150 0 0 1 600 404V760Z" fill="url(#void)"/>')
    inner_stars = [(350, 610, 3), (402, 520, 2), (470, 470, 4), (540, 540, 2.2), (560, 640, 3), (430, 640, 1.8), (500, 580, 2.6), (378, 470, 1.8), (322, 690, 2.4)]
    for x, y, r in inner_stars:
        p.append(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#f6e6c0" fill-opacity="0.8"/>')
    # A small rising star inside the doorway
    spts = star_points(450, 600, 46, 15, 4, -90)
    p.append(f'<polygon points="{" ".join(f"{x:.1f},{y:.1f}" for x, y in spts)}" fill="#fff3cf" fill-opacity="0.92"/>')
    p.append(f'<circle cx="450" cy="600" r="64" fill="none" stroke="#a58bff" stroke-opacity="0.5" stroke-width="2" stroke-dasharray="2 8" stroke-linecap="round"/>')
    # Column capitals and bases
    for x in (270, 630):
        p.append(f'<rect x="{x - 62}" y="388" width="124" height="26" rx="6" fill="url(#gold)"/>')
        p.append(f'<rect x="{x - 68}" y="738" width="136" height="34" rx="6" fill="url(#gold)"/>')
        p.append(f'<rect x="{x - 48}" y="722" width="96" height="18" rx="4" fill="#8f642d"/>')
    # Keystone gem
    p.append(f'<circle cx="{C}" cy="220" r="34" fill="#0b1220" stroke="url(#gold)" stroke-width="7"/>')
    p.append(f'<polygon points="450,200 470,220 450,240 430,220" fill="#5fd6c8"/>')
    p.append(f'<circle cx="450" cy="220" r="5" fill="#eafffb"/>')
    # Wing ornament arcs
    for side in (-1, 1):
        p.append(f'<path d="M{C + side * 230} 760C{C + side * 300} 640 {C + side * 330} 520 {C + side * 320} 430" fill="none" stroke="#d9a24b" stroke-opacity="0.45" stroke-width="2.5"/>')
        p.append(f'<path d="M{C + side * 260} 760C{C + side * 320} 670 {C + side * 350} 580 {C + side * 352} 486" fill="none" stroke="#5fd6c8" stroke-opacity="0.35" stroke-width="2" stroke-dasharray="2 8"/>')
    p.append('</svg>')
    (SVG / "gate.svg").write_text("\n".join(p))


# ---------------------------------------------------------------------------
# Emblem, ornaments, small presentation assets
# ---------------------------------------------------------------------------
def build_emblem():
    S = 256
    C = S / 2
    p = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}">']
    p.append('''<defs>
  <radialGradient id="bg" cx="50%" cy="40%" r="70%"><stop offset="0%" stop-color="#1e2b4a"/><stop offset="100%" stop-color="#070b14"/></radialGradient>
  <linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0%" stop-color="#fbe3ae"/><stop offset="50%" stop-color="#d9a24b"/><stop offset="100%" stop-color="#8a5a24"/></linearGradient>
  <radialGradient id="c" cx="50%" cy="50%" r="50%"><stop offset="0%" stop-color="#fffbe9"/><stop offset="45%" stop-color="#f6c66d"/><stop offset="100%" stop-color="#e08b3a" stop-opacity="0"/></radialGradient>
</defs>''')
    p.append(f'<rect width="{S}" height="{S}" rx="48" fill="url(#bg)"/>')
    p.append(f'<rect x="10" y="10" width="{S - 20}" height="{S - 20}" rx="40" fill="none" stroke="url(#g)" stroke-width="4"/>')
    p.append(f'<circle cx="{C}" cy="{C}" r="96" fill="none" stroke="url(#g)" stroke-width="7"/>')
    p.append(f'<circle cx="{C}" cy="{C}" r="80" fill="none" stroke="#5fd6c8" stroke-opacity="0.7" stroke-width="3" stroke-dasharray="3 8" stroke-linecap="round"/>')
    for i in range(12):
        deg = i * 30
        x1, y1 = polar(C, C, 84, deg)
        x2, y2 = polar(C, C, 94, deg)
        p.append(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="#f6d58d" stroke-width="4" stroke-linecap="round"/>')
    p.append(f'<ellipse cx="{C}" cy="{C}" rx="70" ry="26" fill="none" stroke="#a58bff" stroke-width="4" transform="rotate(-24 {C} {C})"/>')
    p.append(f'<ellipse cx="{C}" cy="{C}" rx="70" ry="26" fill="none" stroke="#a58bff" stroke-width="4" transform="rotate(36 {C} {C})"/>')
    p.append(f'<circle cx="{C}" cy="{C}" r="52" fill="url(#c)"/>')
    sp = star_points(C, C, 46, 17, 4, -90)
    p.append(f'<polygon points="{" ".join(f"{x:.1f},{y:.1f}" for x, y in sp)}" fill="#fff6dc"/>')
    p.append(f'<circle cx="{C}" cy="{C}" r="8" fill="#ffffff"/>')
    p.append(f'<circle cx="212" cy="57" r="9" fill="#0b1220" stroke="#5fd6c8" stroke-width="4"/><circle cx="212" cy="57" r="3.5" fill="#5fd6c8"/>')
    p.append(f'<circle cx="46" cy="196" r="8" fill="#0b1220" stroke="#ffb867" stroke-width="4"/><circle cx="46" cy="196" r="3" fill="#ffb867"/>')
    p.append('</svg>')
    (SVG / "emblem.svg").write_text("\n".join(p))


def build_ornaments():
    # Corner filigree 160x160, drawn for top-left; flipped in-engine for other corners.
    p = ['<svg xmlns="http://www.w3.org/2000/svg" width="160" height="160" viewBox="0 0 160 160">']
    p.append('<g fill="none" stroke="#e6b35a" stroke-linecap="round" stroke-linejoin="round">')
    p.append('<path d="M6 62V20a8 8 0 0 1 8-8h42" stroke-width="2.2" stroke-opacity="0.9"/>')
    p.append('<path d="M12 70V30a10 10 0 0 1 10-10h48" stroke-width="1" stroke-opacity="0.5"/>')
    p.append('<path d="M20 46c16-2 26-12 28-28 2 12 10 16 24 16-12 4-18 10-18 24-4-10-10-14-22-12z" fill="#e6b35a" fill-opacity="0.9" stroke="none"/>')
    p.append('<circle cx="54" cy="54" r="5" fill="#0b1220" stroke-width="2"/>')
    p.append('<path d="M62 20c16 0 24 8 24 22M20 62c0 16 8 24 22 24" stroke-width="1.4" stroke-opacity="0.55"/>')
    p.append('<path d="M86 20c10 0 14 5 14 12M20 86c0 10 5 14 12 14" stroke-width="1" stroke-opacity="0.4"/>')
    p.append('</g></svg>')
    (SVG / "ornament_corner.svg").write_text("\n".join(p))
    # Horizontal divider with centre diamond.
    p = ['<svg xmlns="http://www.w3.org/2000/svg" width="360" height="16" viewBox="0 0 360 16">']
    p.append('<g fill="none" stroke="#d9a24b" stroke-linecap="round">')
    p.append('<path d="M4 8H150" stroke-opacity="0.55" stroke-width="1.2"/><path d="M210 8H356" stroke-opacity="0.55" stroke-width="1.2"/>')
    p.append('<path d="M150 8l10-4 10 4-10 4z" fill="#d9a24b" fill-opacity="0.85" stroke="none" transform="translate(10 0)"/>')
    p.append('<circle cx="166" cy="8" r="1.6" fill="#f6d58d" stroke="none"/><circle cx="194" cy="8" r="1.6" fill="#f6d58d" stroke="none"/>')
    p.append('<path d="M138 8l6-2.4M222 8l-6-2.4M138 8l6 2.4M222 8l-6 2.4" stroke-opacity="0.7" stroke-width="1.2"/>')
    p.append('</g></svg>')
    (SVG / "divider.svg").write_text("\n".join(p))
    # Tag ribbon / plate frame 480x96
    p = ['<svg xmlns="http://www.w3.org/2000/svg" width="480" height="96" viewBox="0 0 480 96">']
    p.append('<g fill="none" stroke="#e6b35a" stroke-linejoin="round">')
    p.append('<path d="M10 48L36 16H444L470 48 444 80H36Z" fill="#0e1626" fill-opacity="0.72" stroke-width="1.6" stroke-opacity="0.8"/>')
    p.append('<path d="M42 48L58 28H422L438 48 422 68H58Z" stroke-width="0.9" stroke-opacity="0.35"/>')
    p.append('<circle cx="22" cy="48" r="2.4" fill="#f6d58d" stroke="none"/><circle cx="458" cy="48" r="2.4" fill="#f6d58d" stroke="none"/>')
    p.append('</g></svg>')
    (SVG / "ribbon.svg").write_text("\n".join(p))


def render():
    # Icons rendered white at 96px for crisp downscaling.
    for name in sorted(ICONS_SRC):
        write_icon(name, ICONS_SRC[name])
        subprocess.run(["rsvg-convert", "-w", "96", "-h", "96", str(SVG / "icons" / f"{name}.svg"), "-o", str(ICONS / f"{name}.png")], check=True)
    # Large art at 2x or native target sizes.
    jobs = [
        ("bg_sky.svg", UI / "bg_sky.png", 1920),
        ("orrery_outer.svg", UI / "orrery_outer.png", 1024),
        ("orrery_mid.svg", UI / "orrery_mid.png", 1024),
        ("orrery_inner.svg", UI / "orrery_inner.png", 1024),
        ("orrery_core.svg", UI / "orrery_core.png", 1024),
        ("gate.svg", UI / "gate.png", 1000),
        ("emblem.svg", UI / "emblem.png", 512),
        ("ornament_corner.svg", UI / "ornament_corner.png", 160),
        ("divider.svg", UI / "divider.png", 720),
        ("ribbon.svg", UI / "ribbon.png", 960),
    ]
    for src, dst, width in jobs:
        subprocess.run(["rsvg-convert", "-w", str(width), str(SVG / src), "-o", str(dst)], check=True)
    # App icon (with opaque rounded-square backdrop for stores).
    subprocess.run(["rsvg-convert", "-w", "512", "-h", "512", str(SVG / "emblem.svg"), "-o", str(UI / "icon.png")], check=True)
    print(f"Rendered {len(ICONS_SRC)} icons and {len(jobs) + 1} illustrations.")


if __name__ == "__main__":
    build_background()
    build_orrery()
    build_gate()
    build_emblem()
    build_ornaments()
    render()
