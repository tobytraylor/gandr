"""Wake a contributor source producer through Gandr's native watcher capability."""
from pathlib import Path
import os
import select
import subprocess
import time


class Changes:
    def __init__(self, root, output):
        self.root = root
        self.file = output / f'notification-directories-{os.getpid()}.txt'
        self.tool = Path(os.environ.get('GANDR_NOTIFICATION_TOOL', root / 'build/gandr'))
        self.process = None
        self.directories = None

    def update(self, selected):
        directories = {self.root}
        for path in selected.values():
            parent = path.parent
            while parent.is_relative_to(self.root) and parent != self.root:
                if parent.is_dir():
                    directories.add(parent)
                parent = parent.parent
        key = '\n'.join(map(str, sorted(directories))) + '\n'
        if key == self.directories and self.process and self.process.poll() is None:
            return
        self.close()
        self.directories = key
        if not self.tool.is_file():
            return  # Preparation-free contributor use keeps polling fallback.
        self.file.write_text(key)
        try:
            self.process = subprocess.Popen(
                [str(self.tool), '--notify-directories', str(self.file)],
                cwd=self.root, stdout=subprocess.PIPE, stderr=None, bufsize=0)
        except OSError:
            self.file.unlink(missing_ok=True)

    def wait(self, timeout):
        if not self.process or self.process.poll() is not None:
            time.sleep(timeout)
            return False
        # Read raw pipe bytes: a buffered readline could hide queued events from
        # select. Event contents are only wakeups; the producer checks snapshots.
        ready, _, _ = select.select([self.process.stdout], [], [], timeout)
        if not ready:
            return False
        return bool(os.read(self.process.stdout.fileno(), 65536))

    def settle(self):
        # A new event restarts the quiet window. There is no batching maximum.
        while self.wait(.025):
            pass

    def close(self):
        if self.process:
            if self.process.poll() is None:
                self.process.terminate()
                self.process.wait(timeout=5)
            self.process.stdout.close()
            self.process = None
        self.file.unlink(missing_ok=True)
