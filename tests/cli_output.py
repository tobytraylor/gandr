#!/usr/bin/env python3
"""Focused contract check for the CLI's TTY-aware build progress output."""
from pathlib import Path
import os
import re
import pty
import select
import subprocess
import termios

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "cli-output"
OUT.mkdir(parents=True, exist_ok=True)
PROBE = OUT / "probe.goose"
BINARY = OUT / "probe"

# Keep this probe deliberately small: the CLI owns the integration, while this
# test only fixes the observable contract for the output package.
PROBE.write_text(f'''import std;
import os;
import output from "{ROOT / "packages/cli/output"}";
import terminal from "{ROOT / "packages/cli/third_party/goose_terminal"}";

fn main() {{
    build_output::begin(2);
    build_output::stage("GSX");
    build_output::tick();
    build_output::advance("GSX");
    build_output::stage("Wasm");
    build_output::advance("Wasm");
    var failure: u8[>..] = [];
    let failed = env("GANDR_CLI_OUTPUT_FAILURE", failure) && failure == "1";
    build_output::finish(!failed);
    print(if failed {{ "CLI_OUTPUT_FAILURE_OK" }} else {{ "CLI_OUTPUT_OK" }});
}}
''')

subprocess.run(
    [str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(BINARY), str(PROBE)],
    cwd=ROOT,
    check=True,
)


def run_pipe(failure=False):
    env = dict(os.environ)
    if failure:
        env["GANDR_CLI_OUTPUT_FAILURE"] = "1"
    else:
        env.pop("GANDR_CLI_OUTPUT_FAILURE", None)
    result = subprocess.run(
        [str(BINARY)], cwd=ROOT, env=env, capture_output=True, check=True, timeout=10
    )
    assert result.stdout == (b"CLI_OUTPUT_FAILURE_OK\n" if failure else b"CLI_OUTPUT_OK\n")
    assert result.stderr == b"", result.stderr


def run_pty(term="xterm-256color", no_color=False, failure=False):
    env = dict(os.environ, TERM=term)
    env.pop("GANDR_TRACE_BUILD", None)
    if no_color:
        env["NO_COLOR"] = "1"
    else:
        env.pop("NO_COLOR", None)
    if failure:
        env["GANDR_CLI_OUTPUT_FAILURE"] = "1"
    else:
        env.pop("GANDR_CLI_OUTPUT_FAILURE", None)
    master, slave = pty.openpty()
    # The width is part of the contract: a valid width enables redraw.
    termios.tcsetwinsize(slave, (24, 100))
    child = subprocess.Popen(
        [str(BINARY)], cwd=ROOT, env=env, stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE, stderr=slave,
    )
    os.close(slave)
    stderr = bytearray()
    try:
        while True:
            ready, _, _ = select.select([master], [], [], 0.2)
            if ready:
                try:
                    stderr.extend(os.read(master, 8192))
                except OSError:
                    break
            if child.poll() is not None:
                # Drain any bytes already queued by the PTY.
                while True:
                    try:
                        stderr.extend(os.read(master, 8192))
                    except (BlockingIOError, OSError):
                        break
                    if not select.select([master], [], [], 0)[0]:
                        break
                break
            assert len(stderr) < 65536, "progress output exceeded bounded test capture"
        assert child.wait(timeout=10) == 0
    finally:
        os.close(master)
    expected = b"CLI_OUTPUT_FAILURE_OK\n" if failure else b"CLI_OUTPUT_OK\n"
    # stdout is a pipe and must never contain progress frames.
    assert child.stdout is not None
    assert child.stdout.read() == expected
    return bytes(stderr)


run_pipe()
run_pipe(failure=True)
colored = run_pty()
assert b"GSX" in colored and b"Wasm" in colored
assert b"\x1b[36m" in colored, colored
assert b"\r" in colored and b"\x1b[" in colored, colored
nocolor = run_pty(no_color=True)
assert b"\r" in nocolor and re.search(rb"\x1b\[[0-9;]*m", nocolor) is None, nocolor
failed = run_pty(failure=True)
assert b"Build failed" in failed and b"\x1b[31m" in failed, failed
assert run_pty(term="dumb") == b""
print("PASS CLI terminal output: pipe, PTY color/redraw, NO_COLOR, dumb TERM, failure")
