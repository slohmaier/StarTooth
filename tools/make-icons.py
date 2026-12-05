#!/usr/bin/env python3
"""Regenerate the StarTooth app icon from the two SVG masters.

Resources/StarTooth.svg carries the rune with its two counters (the holes of the
"B") and is used from 64 px up. Resources/StarTooth-small.svg is the same motif
with a bolder rune for 16-48 px, where a 20-unit stroke plus holes collapses
into speckles.

Each ICO size is rendered from the matching master and downsampled separately
with LANCZOS (never an upscale, never a chain of preview resizes). Also writes
docs/icon.png. Follows the slohmaier.com app icon template.
"""

from __future__ import annotations

import io
import struct
from pathlib import Path

import skia
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
DETAIL_SVG = ROOT / "Resources" / "StarTooth.svg"
SMALL_SVG = ROOT / "Resources" / "StarTooth-small.svg"
ICO_PATH = ROOT / "Resources" / "StarTooth.ico"
DOCS_PNG_PATH = ROOT / "docs" / "icon.png"

MASTER = 512
ICO_SIZES = (16, 24, 32, 48, 64, 128, 256)
DETAIL_FROM = 64


def render_master(path: Path) -> Image.Image:
    data = path.read_bytes()
    dom = skia.SVGDOM.MakeFromStream(skia.MemoryStream(data))
    surface = skia.Surface(MASTER, MASTER)
    canvas = surface.getCanvas()
    canvas.clear(skia.ColorTRANSPARENT)
    dom.setContainerSize(skia.Size(MASTER, MASTER))
    dom.render(canvas)
    encoded = bytes(surface.makeImageSnapshot().encodeToData())
    return Image.open(io.BytesIO(encoded)).convert("RGBA")


def scale(master: Image.Image, size: int) -> Image.Image:
    return master if size == MASTER else master.resize((size, size), Image.LANCZOS)


def png_bytes(image: Image.Image) -> bytes:
    buffer = io.BytesIO()
    image.save(buffer, format="PNG", optimize=True)
    return buffer.getvalue()


def write_ico(path: Path, frames: list[tuple[int, Image.Image]]) -> None:
    blobs = [(size, png_bytes(image)) for size, image in frames]
    header = struct.pack("<HHH", 0, 1, len(blobs))
    offset = 6 + 16 * len(blobs)
    entries = b""
    payload = b""
    for size, blob in blobs:
        dimension = 0 if size >= 256 else size
        entries += struct.pack(
            "<BBBBHHII", dimension, dimension, 0, 0, 1, 32, len(blob), offset
        )
        offset += len(blob)
        payload += blob
    path.write_bytes(header + entries + payload)


def main() -> None:
    detail = render_master(DETAIL_SVG)
    small = render_master(SMALL_SVG)

    frames = [
        (size, scale(detail if size >= DETAIL_FROM else small, size))
        for size in ICO_SIZES
    ]
    write_ico(ICO_PATH, frames)
    scale(detail, 256).save(DOCS_PNG_PATH, format="PNG", optimize=True)

    print(f"{ICO_PATH.relative_to(ROOT)}: {', '.join(str(s) for s in ICO_SIZES)}")
    print(f"{DOCS_PNG_PATH.relative_to(ROOT)}: 256x256")
    print(f"detail master from {DETAIL_FROM} px, small master below")


if __name__ == "__main__":
    main()
