#!/usr/bin/env python3
"""Trace the supplied logo PNG into a transparent, shape-only SVG.

This deliberately emits SVG rectangles (not an embedded raster).  Quantizing
at a reduced working size makes the resulting vector compact while retaining
the source's antialiased silhouette, shading, and small orange accents.
"""
import argparse
import re
import subprocess
from pathlib import Path

PIXEL = re.compile(r"^(\d+),(\d+): \([^)]*\)\s+#([0-9A-Fa-f]{8})")


def trace(src: Path, out: Path, percent: int, colors: int, overlap: float) -> tuple[int, int]:
    cmd = ["convert", str(src), "-resize", f"{percent}%", "-colors", str(colors), "txt:-"]
    lines = subprocess.run(cmd, check=True, text=True, stdout=subprocess.PIPE).stdout.splitlines()
    width = height = 0
    pixels: dict[tuple[int, int], str] = {}
    for line in lines:
        if line.startswith("# ImageMagick"):
            m = re.search(r"pixel enumeration: (\d+),(\d+),", line)
            if m:
                width, height = map(int, m.groups())
            continue
        m = PIXEL.match(line)
        if m:
            x, y, color = int(m.group(1)), int(m.group(2)), m.group(3).upper()
            pixels[x, y] = color
    if not width or not height:
        raise RuntimeError("could not determine traced image dimensions")

    # Collapse each row into maximal runs.  Transparent runs are omitted.
    rects: list[tuple[int, int, int, int, str]] = []
    for y in range(height):
        x = 0
        while x < width:
            color = pixels.get((x, y), "FFFFFF00")
            start = x
            x += 1
            while x < width and pixels.get((x, y), "FFFFFF00") == color:
                x += 1
            if color[6:] != "00":
                rects.append((start, y, x - start, 1, color))

    out.parent.mkdir(parents=True, exist_ok=True)
    with out.open("w", encoding="utf-8") as f:
        f.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="1254" height="1254" viewBox="0 0 {width} {height}">\n')
        # Leave antialiasing enabled: the browser/renderer smooths the traced
        # run boundaries back into the same soft silhouette as the PNG.
        # Crisp raster boundaries avoid subpixel seams/banding between the
        # thousands of independent scanline shapes at the 520px hero size.
        f.write('  <title>Gandr logo</title>\n  <g shape-rendering="crispEdges">\n')
        for x, y, w, h, rgba in rects:
            rgb, alpha = rgba[:6], int(rgba[6:], 16) / 255
            # Tiny overlap closes antialiased seams between neighboring runs.
            # It is far below one output pixel at the supported hero size.
            x0 = x - overlap / 2
            # Cover a little beyond each scanline vertically. Without this,
            # independent row antialiasing leaves visible horizontal seams
            # when the 627-unit trace is rasterized at 520px.
            vertical_overlap = 1.2
            y0 = y - vertical_overlap / 2
            f.write(f'    <rect x="{x0:.4f}" y="{y0:.4f}" width="{w + overlap:.4f}" height="{h + vertical_overlap:.4f}" fill="#{rgb}"')
            if alpha < 1:
                f.write(f' fill-opacity="{alpha:.4f}"')
            f.write('/>\n')
        f.write('  </g>\n</svg>\n')
    return width, len(rects)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("source", type=Path)
    ap.add_argument("output", type=Path)
    ap.add_argument("--percent", type=int, default=50)
    ap.add_argument("--colors", type=int, default=1024)
    ap.add_argument("--overlap", type=float, default=0.2)
    args = ap.parse_args()
    width, rects = trace(args.source, args.output, args.percent, args.colors, args.overlap)
    print(f"traced {width}x{width} into {rects} vector shapes: {args.output}")


if __name__ == "__main__":
    main()
