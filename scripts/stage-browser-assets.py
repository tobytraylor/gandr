#!/usr/bin/env python3
"""Stage authored browser capabilities/demo assets into the generated asset tree."""
from pathlib import Path
import shutil
root=Path(__file__).resolve().parents[1]
public=root/'build/public';public.mkdir(parents=True,exist_ok=True)
for source in [root/'packages/browser',root/'website/host/demo-assets']:
    for path in source.rglob('*'):
        if not path.is_file():continue
        target=public/path.relative_to(source);target.parent.mkdir(parents=True,exist_ok=True)
        if not target.exists() or target.read_bytes()!=path.read_bytes():shutil.copy2(path,target)
