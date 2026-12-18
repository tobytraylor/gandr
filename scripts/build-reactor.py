#!/usr/bin/env python3
"""Compatibility entry point for the website-owned application build."""
from pathlib import Path
import runpy

runpy.run_path(str(Path(__file__).resolve().parent.parent / 'website' / 'build.py'), run_name='__main__')
