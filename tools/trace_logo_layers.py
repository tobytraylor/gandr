#!/usr/bin/env python3
"""Extract and fit the three principal goose contour layers.

The masks are derived from the supplied PNG (not hand-guessed coordinates),
then VTracer fits smooth polygon contours.  The wordmark/echo/wheel area is
excluded by the documented goose crop; detail layers are intentionally absent.
Requires the isolated build/logo-svg/venv VTracer install.
"""
import re
import subprocess
from collections import deque
from pathlib import Path

PIXEL = re.compile(r"^(\d+),(\d+): \((\d+),(\d+),(\d+),(\d+)\)")
PATH = re.compile(r"<path\b[^>]*>")
DS = re.compile(r'\bd="([^"]+)"')


def source_pixels(source: Path):
    lines = subprocess.run(["convert", str(source), "txt:-"], check=True, text=True, stdout=subprocess.PIPE).stdout.splitlines()
    header = re.search(r"pixel enumeration: (\d+),(\d+)", lines[0])
    width, height = map(int, header.groups())
    pixels = {}
    for line in lines[1:]:
        m = PIXEL.match(line)
        if m:
            x, y, r, g, b, a = map(int, m.groups())
            pixels[x, y] = (r, g, b, a)
    return width, height, pixels


def write_mask(path: Path, width: int, height: int, pixels, kind: str) -> None:
    # VTracer treats dark pixels as foreground; keep the canvas white.
    data = bytearray([255]) * (width * height)
    for (x, y), (r, g, b, a) in pixels.items():
        # Goose crop: avoid wordmark/echo/wheel while retaining the neck.
        if not (240 <= x <= 980 and 70 <= y < 850) or a < 48:
            continue
        avg = (r + g + b) // 3
        sat = max(r, g, b) - min(r, g, b)
        if kind == "silhouette":
            hit = True
        elif kind == "orange":
            # The bill ends around x=650; this excludes disconnected orange
            # echo accents at the right side of the source logo.
            hit = x < 700 and y > 270 and r > 145 and r > g * 1.28 and g > b * 1.15
        else:
            # Base fill follows the complete goose alpha silhouette. It is
            # eroded below, so the black group remains a visible outer edge.
            hit = True
        if hit:
            data[y * width + x] = 0
    path.write_bytes(f"P5\n{width} {height}\n255\n".encode() + data)


def fit(mask: Path, out: Path) -> list[str]:
    subprocess.run([
        "build/logo-svg/venv/bin/python", "-c",
        "import vtracer,sys; vtracer.convert_file(sys.argv[1],sys.argv[2],vtracer.Config(mode='spline',filter_speckle=6,color_precision=8,path_precision=3,simplify=False,optimize=2))",
        str(mask), str(out),
    ], check=True)
    paths = []
    # VTracer emits one full-canvas white background path first, followed by
    # the dark foreground contours in the mask.
    for tag in PATH.findall(out.read_text(encoding="utf-8"))[1:]:
        match = DS.search(tag)
        if match:
            paths.append(match.group(1))
    return paths


def main() -> None:
    root = Path("build/logo-layers")
    root.mkdir(parents=True, exist_ok=True)
    width, height, pixels = source_pixels(Path("website/public/logo.png"))
    groups = {"black-outline": ("silhouette", "#27282d"), "light-gray-head": ("gray", "#e0dcdd"), "orange-beak": ("orange", "#de5e03")}
    fitted = {}
    for name, (kind, color) in groups.items():
        mask = root / f"mask-{kind}.pgm"
        raw = root / f"fit-{kind}.svg"
        write_mask(mask, width, height, pixels, kind)
        if kind in ("orange", "silhouette", "gray"):
            # Keep only the largest connected region. This removes the
            # disconnected echo while retaining the actual right neck edge.
            pixels_data = bytearray(mask.read_bytes().split(b"\n", 3)[3])
            seen = bytearray(len(pixels_data))
            components = []
            for i, value in enumerate(pixels_data):
                if value != 0 or seen[i]:
                    continue
                q, comp = deque([i]), []
                seen[i] = 1
                while q:
                    p = q.popleft(); comp.append(p)
                    x, y = p % width, p // width
                    for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                        if 0 <= nx < width and 0 <= ny < height:
                            n = ny * width + nx
                            if pixels_data[n] == 0 and not seen[n]:
                                seen[n] = 1; q.append(n)
                components.append(comp)
            keep = set(max(components, key=len)) if components else set()
            for i in range(len(pixels_data)):
                pixels_data[i] = 0 if i in keep else 255
            mask.write_bytes(b"P5\n%d %d\n255\n" % (width, height) + pixels_data)
        if kind == "gray":
            # Inset the base fill, converting dark interior tufts into the
            # requested flat gray while retaining a narrow black outline.
            tmp = mask.with_suffix(".eroded.pgm")
            subprocess.run(["convert", str(mask), "-negate", "-morphology", "Erode", "Disk:6", "-negate", str(tmp)], check=True)
            tmp.replace(mask)
        fitted[name] = (color, fit(mask, raw))
    out = Path("website/public/logo-layers.svg")
    with out.open("w", encoding="utf-8") as f:
        f.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">\n')
        f.write("  <title>Gandr goose — three mask-fitted contour layers</title>\n")
        for name, (color, paths) in fitted.items():
            extra = ''
            if name == 'black-outline':
                extra = ' stroke="#27282d" stroke-width="12" stroke-linejoin="round"'
            elif name == 'orange-beak':
                extra = ' stroke="#27282d" stroke-width="10" stroke-linejoin="round"'
            f.write(f'  <g id="{name}" fill="{color}"{extra}>\n')
            for d in paths:
                f.write(f'    <path d="{d}"/>\n')
            f.write("  </g>\n")
        f.write("</svg>\n")
    print("wrote", out, " ".join(f"{k}={len(v[1])}" for k, v in fitted.items()))


if __name__ == "__main__":
    main()
