#!/usr/bin/env python3
"""Generate the NicoOS application icons (SVG, deterministic).

The upstream applications keep their own icons; these are the icons of the
NicoOS-branded entries. They share the NicoOS hexagon and accent so the
launcher feels like one system. No network, no external libraries.
"""

from __future__ import annotations

import argparse
import math
from pathlib import Path

ACCENT = "#e3272b"
BADGE = "#111820"
GLYPH = "#f3f6fa"

GLYPHS: dict[str, str] = {
    "settings": (
        '<circle cx="64" cy="64" r="13"/>'
        '<path d="M64 30v12M64 86v12M30 64h12M86 64h12'
        'M40 40l9 9M79 79l9 9M88 40l-9 9M49 79l-9 9"/>'
    ),
    "update": (
        '<path d="M38 55a27 27 0 1 1 5 27"/>'
        '<path d="M38 55V39M38 55h16"/>'
    ),
    "rollback": (
        '<path d="M86 52a27 27 0 1 0 3 24"/>'
        '<path d="M88 34v18H70"/>'
        '<path d="M64 48v18l12 7"/>'
    ),
    "storage": (
        '<path d="M64 30a34 34 0 1 0 34 34H64z"/>'
        '<path d="M64 30v34h34"/>'
    ),
    "network": (
        '<path d="M31 58a47 47 0 0 1 66 0"/>'
        '<path d="M42 70a32 32 0 0 1 44 0"/>'
        '<path d="M53 82a17 17 0 0 1 22 0"/>'
        f'<circle cx="64" cy="92" r="3" fill="{GLYPH}" stroke="none"/>'
    ),
    "logs": (
        '<rect x="38" y="27" width="52" height="74" rx="6"/>'
        '<path d="M50 46h28M50 58h28M50 70h19M50 82h14"/>'
    ),
    "recovery": (
        '<circle cx="64" cy="64" r="31"/>'
        '<circle cx="64" cy="64" r="11"/>'
        '<path d="M42 42l15 15M86 42L71 57M42 86l15-15M86 86L71 71"/>'
    ),
    "store": (
        '<path d="M40 48h48l6 50H34z"/>'
        '<path d="M50 48v-9a14 14 0 0 1 28 0v9"/>'
    ),
    "packages": (
        '<path d="M64 29l31 17v37L64 100 33 83V46z"/>'
        '<path d="M33 46l31 17 31-17M64 63v37"/>'
    ),
    "file": '<path d="M29 44h27l8 10h35v43H29z"/>',
    "terminal": (
        '<path d="M42 46l21 18-21 18"/>'
        '<path d="M68 82h22"/>'
    ),
    "backup": (
        '<path d="M64 27l29 13v23c0 21-12 33-29 39-17-6-29-18-29-39V40z"/>'
        '<path d="M64 84V54M54 64l10-10 10 10"/>'
    ),
    "welcome": (
        '<circle cx="64" cy="64" r="17"/>'
        '<path d="M64 29v12M64 87v12M29 64h12M87 64h12'
        'M40 40l9 9M79 79l9 9M88 40l-9 9M49 79l-9 9"/>'
    ),
    "share": (
        '<circle cx="42" cy="64" r="10"/>'
        '<circle cx="86" cy="43" r="10"/>'
        '<circle cx="86" cy="85" r="10"/>'
        '<path d="M51 59l26-11M51 69l26 11"/>'
    ),
    "clipboard": (
        '<rect x="40" y="36" width="48" height="65" rx="6"/>'
        '<rect x="52" y="27" width="24" height="15" rx="4"/>'
        '<path d="M52 58h24M52 70h24M52 82h16"/>'
    ),
    "theme": (
        '<path d="M64 29a35 35 0 1 0 0 70c7 0 9-4 9-9 0-3-2-5-2-8 0-5 4-9 10-9h9'
        'a13 13 0 0 0 13-13c0-17-17-31-39-31z"/>'
        '<circle cx="47" cy="52" r="4" fill="#e3272b" stroke="none"/>'
        '<circle cx="63" cy="43" r="4" fill="#e3272b" stroke="none"/>'
        '<circle cx="79" cy="52" r="4" fill="#e3272b" stroke="none"/>'
        '<circle cx="48" cy="72" r="4" fill="#e3272b" stroke="none"/>'
    ),
    "security": (
        '<path d="M64 27l29 13v23c0 21-12 33-29 39-17-6-29-18-29-39V40z"/>'
        '<path d="M51 66l9 9 18-20"/>'
    ),
    "hardware": (
        '<rect x="40" y="40" width="48" height="48" rx="6"/>'
        '<rect x="54" y="54" width="20" height="20" rx="2"/>'
        '<path d="M40 52H30M40 64H30M40 76H30M98 52H88M98 64H88M98 76H88'
        'M52 40V30M64 40V30M76 40V30M52 98V88M64 98V88M76 98V88"/>'
    ),
    "hardware-info": (
        '<rect x="27" y="35" width="74" height="50" rx="6"/>'
        '<path d="M64 85v13M47 98h34"/>'
    ),
}


def hexagon(cx: float, cy: float, radius: float) -> str:
    points = []
    for index in range(6):
        angle = math.radians(60 * index - 90)
        points.append(f"{cx + radius * math.cos(angle):.2f},{cy + radius * math.sin(angle):.2f}")
    return " ".join(points)


def svg(name: str) -> str:
    title = name.replace("nicoos-", "").replace("-", " ").title()
    glyph = GLYPHS[name.removeprefix("nicoos-")]
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
  <title>NicoOS {title}</title>
  <defs>
    <linearGradient id="badge" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#17212b"/>
      <stop offset="1" stop-color="#0a0e13"/>
    </linearGradient>
  </defs>
  <polygon points="{hexagon(64, 64, 54)}" fill="url(#badge)" stroke="{ACCENT}" stroke-width="5"/>
  <circle cx="64" cy="64" r="44" fill="none" stroke="{ACCENT}" stroke-width="1" opacity="0.35"/>
  <g fill="none" stroke="{GLYPH}" stroke-width="5.5" stroke-linecap="round" stroke-linejoin="round">
    {glyph}
  </g>
  <rect x="52" y="106" width="24" height="3" rx="1.5" fill="{ACCENT}"/>
</svg>
"""


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--dest",
        default="integration/usr/share/icons/hicolor/scalable/apps",
        help="output directory (default: integration tree)",
    )
    args = parser.parse_args()
    dest = Path(args.dest)
    dest.mkdir(parents=True, exist_ok=True)
    for name in sorted(GLYPHS):
        path = dest / f"nicoos-{name}.svg"
        path.write_text(svg(f"nicoos-{name}"), encoding="utf-8")
    print(f"Generated {len(GLYPHS)} NicoOS icons in {dest}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
