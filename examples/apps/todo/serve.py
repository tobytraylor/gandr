#!/usr/bin/env python3
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
import os

os.chdir(Path(__file__).resolve().parents[3] / "build/apps/todo")
ThreadingHTTPServer(("127.0.0.1", 5590), SimpleHTTPRequestHandler).serve_forever()
