"""Website build fingerprints: bounded to one build or one running watcher."""
from pathlib import Path
import hashlib
import json
import os
import threading


def identity(path):
    stat = Path(path).stat()
    return (stat.st_dev, stat.st_ino, stat.st_size, stat.st_mtime_ns, stat.st_ctime_ns)


class FileDigests:
    def __init__(self):
        self._values = {}
        self._lock = threading.RLock()
        self.calls = self.hits = self.reads = self.bytes_read = 0

    def _read(self, path, before):
        data = path.read_bytes()
        if identity(path) != before:
            raise ValueError('File changed while hashing: ' + str(path))
        value = hashlib.sha256(data).hexdigest()
        self._values[path] = (before, value)
        self.reads += 1
        self.bytes_read += len(data)
        return data, value

    def digest(self, path, *, fresh=False):
        path = Path(os.path.abspath(path))
        with self._lock:
            self.calls += 1
            before = identity(path)
            prior = self._values.get(path)
            if not fresh and prior and prior[0] == before:
                self.hits += 1
                return prior[1]
            return self._read(path, before)[1]

    def read_bytes(self, path):
        path = Path(os.path.abspath(path))
        with self._lock:
            self.calls += 1
            return self._read(path, identity(path))[0]

    def verify(self, expected, *, fresh=False):
        unique = {}
        for path, value in expected:
            path = Path(os.path.abspath(path))
            if path in unique and unique[path] != value:
                raise ValueError('Conflicting source identities: ' + str(path))
            unique[path] = value
        for path, value in unique.items():
            try:
                if self.digest(path, fresh=fresh) != value:
                    raise ValueError('Build input changed: ' + str(path))
            except OSError as error:
                raise ValueError('Build input missing or unreadable: ' + str(path)) from error

    def report(self):
        with self._lock:
            return {'calls': self.calls, 'cacheHits': self.hits, 'contentReads': self.reads,
                    'bytesRead': self.bytes_read, 'uniqueFiles': len(self._values)}


def wasm_state(tool):
    tool = Path(tool)
    files = [tool/'bin/goosew', *sorted(p for p in (tool/'stdlib-web').rglob('*') if p.is_file())]
    state = [(str(p.relative_to(tool)), identity(p)) for p in files]
    token = hashlib.sha256(json.dumps([str(tool.resolve()), state], separators=(',', ':')).encode()).hexdigest()
    return files, token


class WasmSDK:
    def __init__(self):
        self._prior = None
        self.computed = self.reused = 0

    def invalidate(self):
        self._prior = None

    def fingerprint(self, tool, *, fresh=False):
        tool = Path(tool)
        files, token = wasm_state(tool)
        if not fresh and self._prior and self._prior[0] == token:
            self.reused += 1
            return self._prior[1], token
        result = hashlib.sha256()
        for path in files:
            result.update(str(path.relative_to(tool)).encode())
            result.update(path.read_bytes())
        if wasm_state(tool)[1] != token:
            raise ValueError('Wasm SDK changed while fingerprinting')
        value = result.hexdigest()
        self._prior = token, value
        self.computed += 1
        return value, token

    def report(self):
        return {'computed': self.computed, 'reused': self.reused}
