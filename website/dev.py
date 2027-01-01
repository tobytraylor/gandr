#!/usr/bin/env python3
"""Supervise a source-only website producer and the ordinary native Gandr watcher."""
from pathlib import Path
import argparse
import fcntl
import importlib.util
import json
import os
import signal
import subprocess
import sys
import time
from buildtools.source_project import ROOT, DEFAULT, export, publish_host
from generate import environment


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--port', type=int, default=5575)
    parser.add_argument('--project', type=Path, default=DEFAULT, help='Generated source project below build/; default build/website-source')
    parser.add_argument('--jobs', type=int, default=min(4, os.cpu_count() or 1), help='Compatibility prerequisite setting; native route builds are sequential')
    parser.add_argument('--prepared', action='store_true', help='Reuse prepared specialized demo inputs')
    parser.add_argument('--once', action='store_true', help='Export source and run one normal Gandr build without listeners')
    args = parser.parse_args()
    if not args.once and importlib.util.find_spec('doit') is None:
        parser.error('Website watch requires doit; run make setup-website, then make dev')
    ports = json.loads((ROOT/'config/ports.json').read_text())['reservedRange']
    if not ports['start'] <= args.port <= ports['end'] or not 1 <= args.jobs <= 16:
        parser.error('Use a reserved port and 1–16 jobs')
    project = args.project.resolve()
    if not project.is_relative_to(ROOT/'build') or project == ROOT/'build':
        parser.error('Generated project must be a directory below build/')
    out = ROOT/'build/website-dev'
    out.mkdir(parents=True, exist_ok=True)
    lock = (out/'native-watch.lock').open('a+')
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    env = environment() | {'GANDR_DEV_PORT': str(args.port)}
    env.pop('GANDR_WEBSITE_DEV', None)
    if not args.prepared:
        subprocess.run([sys.executable, str(ROOT/'website/build.py'), '--prepare-only', '--bootstrap-examples', '--sync-docs', '--jobs', str(args.jobs)], cwd=ROOT, env=env, check=True)
    tool = Path(os.environ.get('GANDR_WEBSITE_TOOL', str(ROOT/'scripts/gandr')))
    if args.once:
        report = export(project)
        subprocess.run([str(tool), 'build', str(project)], cwd=ROOT, env=env, check=True)
        publish_host(report)
        return
    children = []
    def stopped(*_):
        raise KeyboardInterrupt
    signal.signal(signal.SIGTERM, stopped)
    signal.signal(signal.SIGINT, stopped)
    def start(name, command, pass_fds=()):
        with (out/(name+'.log')).open('ab') as log:
            child = subprocess.Popen(command, cwd=ROOT, env=env, stdout=log,
                                     stderr=subprocess.STDOUT, start_new_session=True,
                                     pass_fds=pass_fds)
        children.append(child)
        return child

    try:
        # Initial discovery hashes the generated input tree through native link.
        # Start it only after the producer's first export has published.
        reader, writer = os.pipe()
        try:
            try:
                producer = start('producer', [sys.executable, str(ROOT/'website/generate.py'),
                                 '--watch', '--output', str(project), '--ready-fd', str(writer)],
                                 pass_fds=(writer,))
            finally:
                os.close(writer)
            if os.read(reader, 1) != b'\x01':
                raise RuntimeError('Website producer exited before its first export; see build/website-dev/producer.log')
        finally:
            os.close(reader)
        compiler = start('compiler', [str(tool), 'dev', '--watch', str(project)])
        (out/'coordinator.json').write_text(json.dumps({'supervisor': os.getpid(), 'producer': producer.pid, 'compiler': compiler.pid, 'port': args.port, 'project': str(project)}, indent=2)+'\n')
        print(f'Website source producer + native Gandr watcher: http://localhost:{args.port}', flush=True)
        while True:
            for child in children:
                if child.poll() is not None:
                    raise RuntimeError('Website child exited; see build/website-dev/{producer,compiler}.log')
            time.sleep(.25)
    except KeyboardInterrupt:
        pass
    finally:
        for child in reversed(children):
            if child.poll() is None:
                os.killpg(child.pid, signal.SIGTERM)
                try:
                    child.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    os.killpg(child.pid, signal.SIGKILL)
                    child.wait()

if __name__ == '__main__':
    main()
