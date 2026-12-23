#!/usr/bin/env python3
"""Bounded libuv wake stress proof (native C plus Goose interop).

This is deliberately separate from the server integration suite.  It exercises
the frozen native wake adapter under ASan/UBSan and records only build-local
evidence.
"""
from pathlib import Path
import hashlib
import json
import os
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "stream-native-wake-stress"
OUT.mkdir(parents=True, exist_ok=True)
ADAPTER = ROOT / "packages/runtime/streams/native_wake.c"
STRESS = ROOT / "tests/stream_native_wake_stress.c"
CC = shutil.which("gcc") or shutil.which("cc")
if not CC:
    raise SystemExit("gcc/cc is required")

def run(cmd, *, env=None, capture=False):
    return subprocess.run(cmd, cwd=ROOT, check=True, env=env, text=True,
                          capture_output=capture)

wrapper = OUT / "cc-sanitize"
wrapper.write_text(f"#!/bin/sh\nexec {CC} -fsanitize=address,undefined -fno-omit-frame-pointer \"$@\"\n")
wrapper.chmod(0o755)
san_env = dict(os.environ, ASAN_OPTIONS="detect_leaks=0:halt_on_error=1",
               UBSAN_OPTIONS="halt_on_error=1:print_stacktrace=1")

native = OUT / "stress-asan"
run([str(wrapper), "-std=c11", "-DGANDR_STREAM_WAKE_STRESS_MAIN", "-I/usr/include",
     str(STRESS), str(ADAPTER), "-luv", "-lpthread", "-ldl", "-o", str(native)])
result = subprocess.run([str(native)], cwd=ROOT, env=san_env, text=True,
                        capture_output=True)
(OUT / "native-sanitizer.log").write_text(result.stdout + result.stderr)
if result.returncode != 0:
    raise SystemExit("native ASan/UBSan wake stress failed; see " + str(OUT / "native-sanitizer.log"))
if result.stderr:
    raise SystemExit("native sanitizer emitted diagnostics; see " + str(OUT / "native-sanitizer.log"))

# The Goose wrapper links the same frozen C adapter and makes queue overflow
# observable through an extern call, rather than treating C-only execution as
# proof of the Goose/native boundary.
host = OUT / "goose_wake_host.c"
host.write_text(f'''#include <stdint.h>\n#include <uv.h>\nextern bool gandr_stream_wake_attach(void *loop);\nextern int64_t gandr_stream_wake_now(void);\nextern bool gandr_stream_wake_arm(int64_t, int64_t, int64_t);\nextern uint32_t gandr_stream_wake_debug_count(void);\nextern uint32_t gandr_stream_wake_overflow(void);\nextern void gandr_stream_wake_close(void);\nint64_t gandr_stream_wake_stress_overflow(void) {{
    uv_loop_t *loop = uv_default_loop();
    if (!gandr_stream_wake_attach(loop)) return -1;
    int64_t now = gandr_stream_wake_now();
    for (int i = 0; i < 64; ++i) if (!gandr_stream_wake_arm(9000 + i, 1, now)) return -2;
    uv_run(loop, UV_RUN_ONCE);
    for (int i = 0; i < 64; ++i) if (!gandr_stream_wake_arm(9000 + i, 1, gandr_stream_wake_now())) return -3;
    uv_run(loop, UV_RUN_ONCE);
    for (int i = 0; i < 64; ++i) if (!gandr_stream_wake_arm(9000 + i, 1, gandr_stream_wake_now())) return -4;
    uv_run(loop, UV_RUN_ONCE);
    int64_t result = (int64_t)gandr_stream_wake_debug_count() * 1000 + (int64_t)gandr_stream_wake_overflow();
    gandr_stream_wake_close(); uv_run(loop, UV_RUN_DEFAULT); uv_loop_close(loop);
    return result;
}}\n''')
host.write_text(host.read_text().replace("extern bool", "extern _Bool"))
host.write_text(host.read_text() + '\nvoid gandr_stream_wake_run_once(void) { uv_run(uv_default_loop(), UV_RUN_ONCE); }\nvoid gandr_stream_wake_prepare(void) { gandr_stream_wake_attach(uv_default_loop()); }\n')
source = OUT / "goose_wake_wrapper.goose"
source.write_text(f'''import std;\nimport streams from "{ROOT / 'packages/runtime/streams'}";\nimport stream_native_wake from "{ROOT / 'packages/runtime/streams/native_wake'}";\nnamespace wake = stream_native_wake;\nextern fn gandr_stream_wake_stress_overflow() -> i64;\nfn main() {{ let value = gandr_stream_wake_stress_overflow(); assert(value == 128064); assert(wake::overflowed()); print("PASS Goose wake overflow value=", value); }}\n''')
build = OUT / "goose_wake_wrapper.build"
build.write_text(f'c_sources = ["{host}"];\nc_libs = ["uv", "pthread", "dl"];\n')
goose = OUT / "goose-wake-asan"
run([str(ROOT / "scripts/goose"), "build", "--debug", "--cc", str(wrapper),
     "-o", str(goose), str(source)])
goose_result = subprocess.run([str(goose)], cwd=ROOT, env=san_env, text=True,
                              capture_output=True)
(OUT / "goose-sanitizer.log").write_text(goose_result.stdout + goose_result.stderr)
if goose_result.returncode != 0 or goose_result.stderr or "PASS Goose wake overflow" not in goose_result.stdout:
    raise SystemExit("Goose/native ASan/UBSan wake proof failed; see " + str(OUT / "goose-sanitizer.log"))

# This probe intentionally remains a hard acceptance assertion: the current
# adapter is expected to fail it until cancel() handles generation LIMIT-1
# without leaving its old timer armed.
boundary_source = OUT / "goose_wake_generation_boundary.goose"
boundary_source.write_text(f'''import std;\nimport streams from "{ROOT / 'packages/runtime/streams'}";\nimport stream_native_wake from "{ROOT / 'packages/runtime/streams/native_wake'}";\nnamespace wake = stream_native_wake;\nextern fn gandr_stream_wake_now() -> i64;\nextern fn gandr_stream_wake_arm(owner: i64, generation: i64, deadline_ms: i64) -> bool;\nextern fn gandr_stream_wake_debug_count() -> i32;\nextern fn gandr_stream_wake_run_once();\nfn main() {{ var scope = streams::scope(); var value = wake::Wake {{ owner: scope.owner, generation: streams::LIMIT - 1, origin_set: true, armed: true }}; let armed = gandr_stream_wake_arm(scope.owner, streams::LIMIT - 1, gandr_stream_wake_now()); let canceled = wake::cancel(value); gandr_stream_wake_run_once(); print("BOUNDARY", armed, canceled, gandr_stream_wake_debug_count()); }}\n''')
boundary_source.write_text(boundary_source.read_text().replace("fn main() {", "extern fn gandr_stream_wake_prepare();\nfn main() {").replace("fn main() { var scope", "fn main() { gandr_stream_wake_prepare(); var scope"))
boundary_build = OUT / "goose_wake_generation_boundary.build"
boundary_build.write_text(f'c_sources = ["{host}"];\nc_libs = ["uv", "pthread", "dl"];\n')
boundary = OUT / "goose-wake-generation-boundary-asan"
run([str(ROOT / "scripts/goose"), "build", "--debug", "--cc", str(wrapper),
     "-o", str(boundary), str(boundary_source)])
boundary_result = subprocess.run([str(boundary)], cwd=ROOT, env=san_env, text=True,
                                 capture_output=True)
(OUT / "generation-boundary.log").write_text(boundary_result.stdout + boundary_result.stderr)
if boundary_result.returncode != 0 or "BOUNDARYtruetrue0" not in boundary_result.stdout:
    raise SystemExit("generation LIMIT-1 cancellation failed; see " + str(OUT / "generation-boundary.log"))
print("PASS generation LIMIT-1 cancellation; see", OUT / "generation-boundary.log")

ownership_source = OUT / "goose_wake_ownership.goose"
ownership_source.write_text(f'''import std;\nimport streams from "{ROOT / 'packages/runtime/streams'}";\nimport stream_native_wake from "{ROOT / 'packages/runtime/streams/native_wake'}";\nnamespace wake = stream_native_wake;\nextern fn gandr_stream_wake_prepare();\nextern fn gandr_stream_wake_run_once();\nextern fn gandr_stream_wake_close();\nfn delayed(scope: streams::Scope&, value: i64) {{ let input = streams::source(scope); let output = streams::delay(scope, input, 1, 2); assert(streams::listen(scope, output)); assert(streams::send(scope, input, value)); }}\nfn main() {{ var no_loop = streams::scope(); delayed(no_loop, 1); var no_wake = wake::Wake {{}}; gandr_stream_wake_close(); assert(!wake::attach(no_wake, no_loop)); assert(!no_wake.origin_set); gandr_stream_wake_prepare(); assert(wake::attach(no_wake, no_loop)); gandr_stream_wake_close(); var one = streams::scope(); var two = streams::scope(); delayed(one, 1); delayed(two, 2); var first = wake::Wake {{}}; var second = wake::Wake {{}}; assert(wake::attach(first, one)); assert(wake::attach(second, two)); gandr_stream_wake_run_once(); assert(!wake::pump(first, two)); assert(wake::pump(first, one)); gandr_stream_wake_close(); print("PASS Goose wake ownership and attach guards"); }}\n''')
ownership_source.write_text(ownership_source.read_text()
    .replace("assert(!wake::attach(no_wake, no_loop));", 'print("A"); assert(!wake::attach(no_wake, no_loop));')
    .replace("assert(!no_wake.origin_set);", 'print("B"); assert(!no_wake.origin_set);')
    .replace("assert(wake::attach(no_wake, no_loop));", 'print("C"); assert(wake::attach(no_wake, no_loop));')
    .replace("assert(wake::attach(first, one));", 'gandr_stream_wake_prepare(); print("D"); assert(wake::attach(first, one));')
    .replace("assert(wake::attach(second, two));", 'print("E"); assert(wake::attach(second, two));')
    .replace("assert(!wake::pump(first, two));", 'print("F"); assert(!wake::pump(first, two));')
    .replace("assert(wake::pump(first, one));", 'gandr_stream_wake_run_once(); print("G"); assert(wake::pump(first, one));'))
ownership_build = OUT / "goose_wake_ownership.build"
ownership_build.write_text(f'c_sources = ["{host}"];\nc_libs = ["uv", "pthread", "dl"];\n')
ownership = OUT / "goose-wake-ownership-asan"
run([str(ROOT / "scripts/goose"), "build", "--debug", "--cc", str(wrapper),
     "-o", str(ownership), str(ownership_source)])
ownership_result = subprocess.run([str(ownership)], cwd=ROOT, env=san_env, text=True,
                                  capture_output=True)
(OUT / "ownership-sanitizer.log").write_text(ownership_result.stdout + ownership_result.stderr)
if ownership_result.returncode != 0 or ownership_result.stderr or "PASS Goose wake ownership" not in ownership_result.stdout:
    raise SystemExit("Goose wake ownership/attach proof failed; see " + str(OUT / "ownership-sanitizer.log"))
print("PASS Goose wake ownership and attach guards")

clock_host = OUT / "clock_host.c"
clock_host.write_text('#include <uv.h>\nvoid gandr_test_clock_pause(void) { uv_sleep(10); }\n')
clock_source = OUT / "clock_boundary.goose"
clock_source.write_text('''import std;
import streams from "''' + str(ROOT / "packages/runtime/streams") + '''";
import stream_native_wake from "''' + str(ROOT / "packages/runtime/streams/native_wake") + '''";
namespace wake = stream_native_wake;
extern fn gandr_stream_wake_attach_default() -> bool;
extern fn gandr_stream_wake_run_once();
extern fn gandr_stream_wake_close();
extern fn gandr_stream_wake_loop_close() -> bool;
extern fn gandr_test_clock_pause();
fn main() {
    assert(gandr_stream_wake_attach_default());
    var distant = streams::scope();
    let input = streams::source(distant);
    let delayed = streams::delay(distant, input, streams::LIMIT, 1);
    assert(streams::listen(distant, delayed)); assert(streams::send(distant, input, 1));
    var distant_wake = wake::Wake{};
    assert(!wake::attach(distant_wake, distant));
    wake::cancel(distant_wake); streams::dispose(distant);

    var near_limit = streams::scope();
    assert(streams::advance(near_limit, streams::LIMIT - 1));
    let near_input = streams::source(near_limit);
    let near_delayed = streams::delay(near_limit, near_input, 1, 1);
    assert(streams::listen(near_limit, near_delayed)); assert(streams::send(near_limit, near_input, 2));
    var near_wake = wake::Wake{}; assert(wake::attach(near_wake, near_limit));
    gandr_test_clock_pause(); gandr_stream_wake_run_once();
    assert(!wake::pump(near_wake, near_limit));
    assert(!near_limit.active && near_limit.error == streams::TIME);

    var large_clock = streams::scope();
    assert(streams::advance(large_clock, 1000000000000000));
    let large_input = streams::source(large_clock);
    let large_delayed = streams::delay(large_clock, large_input, 1, 1);
    assert(streams::listen(large_clock, large_delayed)); assert(streams::send(large_clock, large_input, 3));
    var large_wake = wake::Wake{}; assert(wake::attach(large_wake, large_clock));
    gandr_test_clock_pause(); gandr_stream_wake_run_once();
    assert(wake::pump(large_wake, large_clock));
    let event, ok = streams::take(large_clock); assert(ok && event.value.items[0] == 3);
    wake::cancel(large_wake); streams::dispose(large_clock);
    gandr_stream_wake_close(); assert(gandr_stream_wake_loop_close());
    print("PASS native clock boundaries reject overflow and preserve large virtual time");
}
''')
clock_source.with_suffix('.build').write_text(
    'c_sources = [' + json.dumps(str(ROOT / "tests/stream_native_wake_host.c")) + ', ' + json.dumps(str(clock_host)) + '];\n'
    'c_libs = ["uv", "pthread", "dl"];\n')
clock_binary = OUT / "clock-boundary-asan"
run([str(ROOT / "scripts/goose"), "build", "--debug", "--cc", str(wrapper), "-o", str(clock_binary), str(clock_source)])
clock_result = subprocess.run([str(clock_binary)], cwd=ROOT, env=san_env, text=True, capture_output=True)
(OUT / "clock-sanitizer.log").write_text(clock_result.stdout + clock_result.stderr)
assert clock_result.returncode == 0 and not clock_result.stderr and "PASS native clock boundaries" in clock_result.stdout, clock_result.stdout + clock_result.stderr

inputs = [ADAPTER, STRESS, ROOT / "tests/stream_native_wake.goose",
          ROOT / "tests/stream_native_wake_host.c", ROOT / "tests/stream_native_wake.build",
          ROOT / "packages/runtime/streams/native_wake/stream_native_wake.goose",
          ROOT / "packages/runtime/streams/native_wake/stream_native_wake.build",
          Path(__file__).resolve(), boundary_source, ownership_source, clock_source, clock_host]
(OUT / "inputs.json").write_text(json.dumps({
    "sanitizers": ["address", "undefined"],
    "fullSuiteRun": False,
    "checks": ["c-stress", "goose-overflow-wrapper", "generation-limit-boundary",
               "ownership-and-no-loop-attach", "clock-arithmetic-boundaries"],
    "sourcesSha256": {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest() for p in inputs},
    "native": result.stdout.strip(), "goose": goose_result.stdout.strip(),
    "generationBoundary": {"reproduced": boundary_result.returncode != 0,
                           "log": str((OUT / "generation-boundary.log").relative_to(ROOT))},
    "ownershipAndAttach": {"passed": True,
                           "log": str((OUT / "ownership-sanitizer.log").relative_to(ROOT))},
    "clockBoundaries": {"passed": True, "log": str((OUT / "clock-sanitizer.log").relative_to(ROOT))}
}, indent=2) + "\n")
print("PASS native wake stress ASan/UBSan and Goose interop")
