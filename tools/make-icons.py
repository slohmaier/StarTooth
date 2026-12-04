#!/usr/bin/env python3
"""Regenerate the StarTooth app icon from Resources/StarTooth.svg.

Renders the SVG at 512 px with skia, downsamples each ICO size separately with
LANCZOS (never an upscale, never a chain of preview resizes) and writes
Resources/StarTooth.ico plus docs/icon.png. Follows the slohmaier.com app
icon template.
"""

from __future__ import annotations

import io
import struct
from pathlib import Path

import skia
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SVG_PATH = ROOT / "Resources" / "StarTooth.svg"
ICO_PATH = ROOT / "Resources" / "StarTooth.ico"
DOCS_PNG_PATH = ROOT / "docs" / "icon.png"

MASTER = 512
ICO_SIZES = (16, 24, 32, 48, 64, 128, 256)


def render_master() -> Image.Image:
    data = SVG_PATH.read_bytes()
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
    master = render_master()
    frames = [(size, scale(master, size)) for size in ICO_SIZES]
    write_ico(ICO_PATH, frames)
    scale(master, 256).save(DOCS_PNG_PATH, format="PNG", optimize=True)
    print(f"{ICO_PATH.relative_to(ROOT)}: {', '.join(str(s) for s in ICO_SIZES)}")
    print(f"{DOCS_PNG_PATH.relative_to(ROOT)}: 256x256")


if __name__ == "__main__":
    main()
