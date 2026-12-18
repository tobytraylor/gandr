#!/usr/bin/env python3
"""Compatibility entry point for generated benchmark-history compilation."""
from pathlib import Path

_implementation = Path(__file__).resolve().parents[1] / 'website/buildtools/benchmark_history.py'
_wrapper_file = __file__
__file__ = str(_implementation)
exec(compile(_implementation.read_bytes(), str(_implementation), 'exec'), globals())
__file__ = _wrapper_file
