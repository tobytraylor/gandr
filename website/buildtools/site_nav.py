#!/usr/bin/env python3
"""Compile and render the canonical GSX navbar for the native Source shell."""
from pathlib import Path
import subprocess

root=Path(__file__).resolve().parents[2]
out=root/'build/site-nav'
out.mkdir(parents=True,exist_ok=True)
subprocess.run([str(root/'scripts/gsxc'),'website/components.gsx','--root','SiteNav',
                '--namespace','site_nav_model','--out',str(out)],cwd=root,check=True)
subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(out/'render'),
                'tools/render-site-nav.goose'],cwd=root,check=True)
subprocess.run([str(out/'render'),str(out/'navbar.html')],cwd=root,check=True)
