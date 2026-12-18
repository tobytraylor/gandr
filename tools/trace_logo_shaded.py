#!/usr/bin/env python3
"""Add a cumulative gray layer: this shade covers all darker neutral regions."""
import gzip
import hashlib
import json
import re
import subprocess
from pathlib import Path

PIXEL = re.compile(r"^(\d+),(\d+): \((\d+),(\d+),(\d+),(\d+)\)")
TAG = re.compile(r"<path\b[^>]*>")
DS = re.compile(r'\bd="([^"]+)"')


def main() -> None:
    root = Path("build/logo-layers-gray"); root.mkdir(parents=True, exist_ok=True)
    txt = subprocess.run(["convert", "website/public/logo.png", "txt:-"], check=True, text=True, stdout=subprocess.PIPE).stdout.splitlines()
    wh = re.search(r"pixel enumeration: (\d+),(\d+)", txt[0]); width, height = map(int, wh.groups())
    pixels = {}
    for line in txt[1:]:
        m = PIXEL.match(line)
        if m: pixels[tuple(map(int, m.groups()[:2]))] = tuple(map(int, m.groups()[2:]))
    # Intersect with the existing connected base-goose mask. This preserves
    # the true right neck and excludes disconnected echo/wordmark components.
    base_mask = Path("build/logo-layers/mask-gray.pgm").read_bytes().split(b"\n", 3)[3]
    data = bytearray([255]) * (width * height); colors = []
    for (x, y), (r, g, b, a) in pixels.items():
        avg = (r + g + b) // 3; sat = max(r, g, b) - min(r, g, b)
        allowed = base_mask[y * width + x] < 128
        # Cumulative paint, not a brightness band: include every neutral pixel
        # at or below this threshold, including darker grays/black that future
        # layers will overpaint. The base mask clips this to the goose fill;
        # the existing orange foreground group still paints over the bill.
        if allowed and 70 <= y < 850 and a >= 48 and avg <= 205 and sat < 45:
            data[y * width + x] = 0; colors.append((r, g, b))
    mask = root / "mask-dark-gray.pgm"; mask.write_bytes(f"P5\n{width} {height}\n255\n".encode() + data)
    fitted = root / "fit-dark-gray.svg"
    subprocess.run(["build/logo-svg/venv/bin/python", "-c", "import vtracer,sys; vtracer.convert_file(sys.argv[1],sys.argv[2],vtracer.Config(mode='spline',filter_speckle=10,color_precision=8,path_precision=3,simplify=False,optimize=2))", str(mask), str(fitted)], check=True)
    paths = [m.group(1) for tag in TAG.findall(fitted.read_text(encoding="utf-8"))[1:] if (m := DS.search(tag))]
    base = Path("website/public/logo-layers.svg").read_text(encoding="utf-8")
    color = "#c1bdbf"
    # Binary tracing emits alternating foreground and hole contours. Combine
    # them with even-odd fill so lighter islands remain unpainted; painting
    # every contour gray would incorrectly fill those holes.
    compound = " ".join(paths)
    group = f'  <g id="dark-gray-shading" aria-label="Cumulative medium gray: this shade and all darker neutral regions" fill="{color}">\n    <path fill-rule="evenodd" d="{compound}"/>\n  </g>\n'
    out = Path("website/public/logo-layers-gray.svg"); out.write_text(base.replace('  <g id="orange-beak"', group + '  <g id="orange-beak"'), encoding="utf-8")
    # Deterministic metadata: exact bytes, gzip(mtime=0), source hashes, and
    # the diagnostic source-color mean within the cumulative mask.
    raw = out.read_bytes(); gz = gzip.compress(raw, compresslevel=9, mtime=0); (root / "logo-layers-gray.svg.gz").write_bytes(gz)
    isolated = root / "isolated-dark-gray.svg"; isolated.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">{group}</svg>\n', encoding="utf-8")
    isolated_png = root / "isolated-dark-gray-1254.png"
    subprocess.run(["inkscape", str(isolated), "--export-filename=" + str(isolated_png), "--export-width=1254", "--export-height=1254"], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    source_mask = root / "source-dark-mask.png"; candidate_mask = root / "candidate-dark-mask.png"
    subprocess.run(["convert", str(mask), "-threshold", "50%", "-negate", str(source_mask)], check=True)
    subprocess.run(["convert", str(isolated_png), "-alpha", "extract", "-threshold", "50%", str(candidate_mask)], check=True)
    def fx(expr): return float(subprocess.check_output(["convert", str(source_mask), str(candidate_mask), "-fx", expr, "-format", "%[fx:mean]", "info:"]).decode())
    intersection, union = fx("u[0]*u[1]"), fx("u[0]+u[1]-u[0]*u[1]")
    manifest = {"output": str(out), "base": "website/public/logo-layers.svg", "dark_gray": color, "mask_mode": "cumulative", "maximum_gray_value": 205, "minimum_gray_value": None, "neutral_chroma_limit": 45, "paths": 1, "contours": len(paths), "bytes": len(raw), "gzip_bytes": len(gz), "sha256": hashlib.sha256(raw).hexdigest(), "base_sha256": hashlib.sha256(base.encode()).hexdigest(), "source_sha256": hashlib.sha256(Path("website/public/logo.png").read_bytes()).hexdigest(), "source_mean_rgb": [round(sum(c[i] for c in colors) / max(1, len(colors)), 2) for i in range(3)], "mask_intersection": intersection, "mask_union": union, "mask_iou": intersection / union if union else 0.0}
    (root / "metadata.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {out} dark-gray paths=1 contours={len(paths)} bytes={len(raw)} gzip={len(gz)}")


if __name__ == "__main__": main()
