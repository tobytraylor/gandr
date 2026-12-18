#!/usr/bin/env python3
"""Compile generated bounded benchmark-history GSX pages.

The benchmark publisher owns validation and page partitioning.  This helper is
the small build step used by the native site build to compile each generated
page with the normal Goose-written GSX compiler; the reactor can then dispatch
the resulting page modules by `/benchmarks/history/page/N`.
"""
from pathlib import Path
import hashlib
import json
import subprocess

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "build/benchmark-site/history"
OUT = ROOT / "build/benchmark-site/history-compiled"
SHARED = ROOT / "website/components.gsx"


def goose_literal(data: bytes) -> str:
    """Return a Goose string literal for exact UTF-8 source bytes."""
    import json as _json
    return _json.dumps(data.decode("utf-8"), ensure_ascii=False)


def main():
    index = json.loads((ROOT / "build/benchmark-site/index.json").read_text())
    pages = index.get("historyPages", [])
    source_snapshots = {
        int(page["number"]): (SOURCE / f"page-{int(page['number'])}.gsx").read_bytes()
        for page in pages
    }
    template_path = ROOT / "website/routes/benchmarks/history.gsx"
    template_snapshot = template_path.read_bytes()
    OUT.mkdir(parents=True, exist_ok=True)
    compiler = ROOT / "scripts/gsxc"
    for page in pages:
        number = int(page["number"])
        source = SOURCE / f"page-{number}.gsx"
        target = OUT / f"page-{number}"
        target.mkdir(parents=True, exist_ok=True)
        subprocess.run([
            str(compiler), str(source), "--include", str(SHARED),
            "--root", "Page", "--namespace", f"benchmark_history_page_{number}",
            "--out", str(target),
        ], cwd=ROOT, check=True)
        # Keep a flat package set beside the registry, matching the generated
        # site-routes package convention so the native root needs one import.
        compiled = target / f"benchmark_history_page_{number}.goose"
        (OUT / compiled.name).write_bytes(compiled.read_bytes())
    imports = []
    dispatch = []
    renderers = []
    for page in pages:
        number = int(page["number"])
        imports.append(f'import benchmark_history_page_{number};')
        renderers.append(f'''fn render_page_{number}(out:u8[>..]&) {{
    out.append("<!doctype html><html lang=\\"en\\"><head><meta charset=\\"utf-8\\"><base target=\\"_top\\"><meta name=\\"viewport\\" content=\\"width=device-width, initial-scale=1\\"><link rel=\\"icon\\" href=\\"/logo.png\\" type=\\"image/png\\"><link rel=\\"stylesheet\\" href=\\"/site.css\\"><script src=\\"/site-chrome.js\\" defer></script>");
    var state=benchmark_history_page_{number}::initial(); benchmark_history_page_{number}::head(out); out.append("</head><body>");
    var rendered:u8[>..]=[]; benchmark_history_page_{number}::html(rendered,state);
    let marker="class=\\"nav-source\\" href=\\"/source\\""; let at=find(rendered,marker);
    if at>=0 {{ var linked:u8[>..]=[]; linked.append(rendered[..at]); linked.append("class=\\"nav-source\\" href=\\"/source/benchmark-history/{number}\\""); linked.append(rendered[at+marker.len..]); rendered.clear(); rendered.append(linked); }}
    out.append(rendered); out.append("</body></html>");
}}
''')
        dispatch.append(f'    if path == "/benchmarks/history/page/{number}" {{ render_page_{number}(out); return true; }}')
    # A single generated registry keeps the native server import/dispatch
    # stable as the number of bounded pages changes.
    registry = '''// Generated benchmark history page registry. Do not edit.\n'''
    registry += 'namespace benchmark_history_routes;\nimport std;\n'
    registry += '\n'.join(imports) + '\n'
    registry += '\n'.join(renderers) + '\nfn read(path:const u8[:], out:u8[>..]&) -> bool {\n'
    # The alias intentionally resolves to page one for existing bookmarks.
    first = int(pages[0]["number"]) if pages else 1
    registry += f'    if path == "/benchmarks/history" || path == "/benchmarks/history/" {{ render_page_{first}(out); return true; }}\n'
    registry += '\n'.join(dispatch) + '\n    return false;\n}\nfn handle(path:const u8[:], out:u8[>..]&) -> bool { return read(path,out); }\n'
    registry += 'fn source(path:const u8[:], out:u8[>..]&) -> bool {\n'
    for page in pages:
        number = int(page["number"])
        source = source_snapshots[number]
        registry += f'    if path == "/source/benchmark-history/{number}" {{ out.append({goose_literal(source)}); return true; }}\n'
    registry += f'    if path == "/source/benchmark-history/template" {{ out.append({goose_literal(template_snapshot)}); return true; }}\n    return false;\n}}\n'
    (OUT / "registry.goose").write_text(registry)
    for number, captured in source_snapshots.items():
        if (SOURCE / f"page-{number}.gsx").read_bytes() != captured:
            raise RuntimeError(f"history source changed while compiling page {number}")
    if template_path.read_bytes() != template_snapshot:
        raise RuntimeError("history template changed while compiling")
    manifest = {
        "format": 1,
        "pageSize": index.get("historyPageSize", 8),
        "pages": [
            {
                **page,
                "module": f"benchmark_history_page_{int(page['number'])}",
                "sourceSha256": hashlib.sha256(
                    source_snapshots[int(page['number'])]
                ).hexdigest(),
                "compiledSha256": hashlib.sha256(
                    (OUT / f"benchmark_history_page_{int(page['number'])}.goose").read_bytes()
                ).hexdigest(),
            }
            for page in pages
        ],
    }
    manifest["registrySha256"] = hashlib.sha256((OUT / "registry.goose").read_bytes()).hexdigest()
    manifest["templateSha256"] = hashlib.sha256(template_snapshot).hexdigest()
    manifest["outputs"] = {
        "registry.goose": manifest["registrySha256"],
        **{f"benchmark_history_page_{int(page['number'])}.goose": page["compiledSha256"] for page in manifest["pages"]},
    }
    manifest["sources"] = {
        **{f"page-{int(page['number'])}.gsx": page["sourceSha256"] for page in manifest["pages"]},
        "website/routes/benchmarks/history.gsx": manifest["templateSha256"],
    }
    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"Compiled {len(pages)} bounded benchmark history pages")


if __name__ == "__main__":
    main()
