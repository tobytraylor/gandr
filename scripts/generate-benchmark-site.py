#!/usr/bin/env python3
"""Compatibility module for the website benchmark publisher."""
from pathlib import Path

_implementation = Path(__file__).resolve().parents[1] / 'website/buildtools/benchmark_site.py'
_wrapper_file = __file__
__file__ = str(_implementation)
exec(compile(_implementation.read_bytes(), str(_implementation), 'exec'), globals())
__file__ = _wrapper_file
