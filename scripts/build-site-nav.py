#!/usr/bin/env python3
"""Compatibility entry point for the website navigation build."""
from pathlib import Path

_implementation = Path(__file__).resolve().parents[1] / 'website/buildtools/site_nav.py'
_wrapper_file = __file__
__file__ = str(_implementation)
exec(compile(_implementation.read_bytes(), str(_implementation), 'exec'), globals())
__file__ = _wrapper_file
