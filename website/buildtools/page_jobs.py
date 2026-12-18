"""Bound independent website compiler processes; publish in discovery order."""
from concurrent.futures import ThreadPoolExecutor, as_completed
import os
import signal
import subprocess
import threading


class PageJobs:
    def __init__(self, jobs, cwd, env):
        self.jobs, self.cwd, self.env = jobs, cwd, env
        self.lock = threading.Lock()
        self.stopped = False
        self.processes = set()

    def run(self, command, log):
        # Register while holding the cancellation lock: no child may escape a
        # failure that races with its launch. Each process has an owned group.
        with self.lock:
            if self.stopped:
                raise RuntimeError('Page compilation cancelled')
            process = subprocess.Popen(command, cwd=self.cwd, env=self.env,
                                       stdout=log, stderr=subprocess.STDOUT,
                                       start_new_session=True)
            self.processes.add(process)
        try:
            code = process.wait()
            if code:
                raise subprocess.CalledProcessError(code, command)
        finally:
            with self.lock:
                self.processes.discard(process)

    def cancel(self):
        with self.lock:
            self.stopped = True
            running = list(self.processes)
            for process in running:
                if process.poll() is None:
                    try:
                        os.killpg(process.pid, signal.SIGTERM)
                    except ProcessLookupError:
                        pass
        for process in running:
            try:
                process.wait(timeout=2)
            except subprocess.TimeoutExpired:
                try:
                    os.killpg(process.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
                process.wait()

    def map(self, function, routes):
        pool = ThreadPoolExecutor(max_workers=self.jobs)
        futures = []
        try:
            futures = [pool.submit(function, route) for route in routes]
            by_future = {future: i for i, future in enumerate(futures)}
            results = [None] * len(futures)
            for future in as_completed(futures):
                results[by_future[future]] = future.result()
            return results
        except BaseException:
            self.cancel()
            for future in futures:
                future.cancel()
            raise
        finally:
            pool.shutdown(wait=True, cancel_futures=True)
