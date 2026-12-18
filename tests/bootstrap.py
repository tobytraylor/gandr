#!/usr/bin/env python3
"""Exercise actual bootstrap processes with controlled builds and filesystem barriers."""
from pathlib import Path
import fcntl
import json
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
CHECKS = []


def check(name):
    CHECKS.append(name)
    print("PASS bootstrap:", name, flush=True)


def until(predicate, message, timeout=5):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if predicate():
            return
        time.sleep(.01)
    raise AssertionError(message)


STUB = r"""from pathlib import Path
import json,os,signal,subprocess,sys,time
output,source,counter,mode,entered,release,pids,label=sys.argv[1:]
with open(counter,'a') as stream:
    stream.write(str(os.getpid())+'\n')
if mode=='stubborn':
    signal.signal(signal.SIGTERM,signal.SIG_IGN)
    signal.signal(signal.SIGINT,signal.SIG_IGN)
    grandchild=subprocess.Popen([sys.executable,'-c',
        'import signal,time;signal.signal(signal.SIGTERM,signal.SIG_IGN);print("ready",flush=True);time.sleep(60)'],
        stdout=subprocess.PIPE,text=True)
    assert grandchild.stdout.readline().strip()=='ready'
    Path(pids).write_text(json.dumps([os.getpid(),grandchild.pid]))
if entered!='-':
    Path(entered).write_text('entered')
if release!='-':
    while not Path(release).exists(): time.sleep(.01)
if mode=='fail':sys.exit(7)
if mode=='missing':sys.exit(0)
if mode=='directory':
    Path(output).mkdir();sys.exit(0)
if mode=='link':
    Path(output).symlink_to(source);sys.exit(0)
if mode=='signal':
    os.kill(os.getpid(),signal.SIGTERM)
Path(output).write_text('' if mode=='empty' else '#!/bin/sh\n# '+Path(source).read_text()+' '+label+'\nexit 0\n')
os.chmod(output,0o600 if mode=='nonexec' else 0o700)
"""


class Fixture:
    def __init__(self, root):
        self.root = root
        self.helper = root / "compiler_bootstrap.py"
        shutil.copy2(ROOT / "scripts/compiler_bootstrap.py", self.helper)
        self.source = root / "source"
        self.source.write_text("one")
        self.tool = root / "tool"
        self.tool.write_text("tool-one")
        self.stub = root / "stub.py"
        self.stub.write_text(STUB)
        self.target = root / "compiler"
        self.meta = root / "compiler.bootstrap.json"
        self.counter = root / "counter"

    def command(self, mode="normal", entered=None, release=None, pids=None, label="one"):
        return [sys.executable, str(self.helper), "--output", str(self.target),
                "--input", str(self.source), "--tool", str(self.tool), "--tool", str(self.stub),
                "--", sys.executable, str(self.stub), "{output}", str(self.source), str(self.counter),
                mode, str(entered or "-"), str(release or "-"), str(pids or "-"), label]

    def run(self, **kwargs):
        result = subprocess.run(self.command(**kwargs), capture_output=True, text=True, timeout=8)
        return result

    def count(self):
        return len(self.counter.read_text().splitlines()) if self.counter.exists() else 0

    def saved(self):
        return (self.target.read_bytes(), self.meta.read_bytes(),
                self.target.stat().st_mtime_ns, self.meta.stat().st_mtime_ns)

    def clean(self):
        assert not list(self.root.glob(".compiler.bootstrap-*"))

    def success(self, **kwargs):
        result = self.run(**kwargs)
        assert result.returncode == 0, result.stderr
        assert json.loads(self.meta.read_text())["format"] == 3
        self.clean()


def lock_open(pid, lock):
    directory = Path(f"/proc/{pid}/fd")
    try:
        return any(path.resolve() == lock for path in directory.iterdir())
    except FileNotFoundError:
        return False


def running(pid):
    try:
        return Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[0] not in {"Z", "X"}
    except FileNotFoundError:
        return False


def main():
    with tempfile.TemporaryDirectory(prefix="gandr-bootstrap-") as name:
        root = Path(name) / "workspace with spaces"
        root.mkdir()
        fixture = Fixture(root)
        fixture.success()
        before = fixture.saved()
        count = fixture.count()
        fixture.success()
        assert fixture.saved() == before and fixture.count() == count
        check("warm reuse preserves executable, receipt and both timestamps")

        for label, mutation in [
            ("backdated source bytes", lambda: replace_backdated(fixture.source, "two")),
            ("tool bytes", lambda: fixture.tool.write_text("tool-two")),
            ("helper bytes", lambda: fixture.helper.write_text(fixture.helper.read_text()+"\n# changed helper\n")),
            ("executable tampering", lambda: fixture.target.write_text("tampered")),
        ]:
            count = fixture.count()
            mutation()
            fixture.success()
            assert fixture.count() == count + 1, label
            check(label + " force one rebuild")
        count = fixture.count()
        fixture.success(label="new-option")
        assert fixture.count() == count + 1
        check("changed command options invalidate the receipt")
        for corrupt in ("not json", "[]", '{"format":999}'):
            fixture.meta.write_text(corrupt)
            count = fixture.count()
            fixture.success()
            assert fixture.count() == count + 1
        check("invalid JSON, wrong shape and unsupported metadata versions rebuild safely")

        for mode, status in [("fail",7),("missing",1),("empty",1),("nonexec",1),
                             ("directory",1),("link",1),("signal",143)]:
            before = fixture.saved()
            result = fixture.run(mode=mode)
            assert result.returncode == status, (mode, result.returncode, result.stderr)
            assert fixture.saved() == before, mode
            fixture.clean()
        check("failed/missing/empty/nonexecutable/linked outputs and signaled builds preserve prior publication")

        entered, release = root/"entered", root/"release"
        before = fixture.saved()
        process = subprocess.Popen(fixture.command(entered=entered,release=release),
                                   stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
        try:
            until(entered.exists, "build did not reach its input barrier")
            fixture.source.write_text("changed during build")
            release.write_text("go")
            _, stderr = process.communicate(timeout=5)
            assert process.returncode == 1 and "inputs changed" in stderr
            assert fixture.saved() == before
            fixture.clean()
        finally:
            if process.poll() is None:process.kill();process.wait()
        check("an observed input edit during compilation rejects the new artifact and preserves the receipt")

        fixture.success()
        entered.unlink(); release.unlink()
        count = fixture.count()
        first = subprocess.Popen(fixture.command(entered=entered,release=release),
                                 stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
        second = None
        try:
            until(entered.exists, "first concurrent build did not enter")
            # Observe that the second real helper has opened the same lock,
            # while the first builder remains blocked on its release barrier.
            second = subprocess.Popen(fixture.command(entered=entered,release=release),
                                      stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
            until(lambda: lock_open(second.pid, root/"compiler.lock"), "second helper did not open the shared lock")
            assert second.poll() is None
            release.write_text("go")
            out1,err1 = first.communicate(timeout=5)
            out2,err2 = second.communicate(timeout=5)
            assert first.returncode == second.returncode == 0, (err1,err2)
            assert fixture.count() == count + 1
            fixture.clean()
        finally:
            for process in (first,second):
                if process is not None and process.poll() is None:process.kill();process.wait()
        check("two concurrent callers share exactly one build and the waiter rechecks the published receipt")

        for signum in (signal.SIGINT,signal.SIGTERM):
            fixture.success()
            entered.unlink(missing_ok=True); release.unlink(missing_ok=True)
            pids = root/"pids.json"; pids.unlink(missing_ok=True)
            before = fixture.saved()
            process = subprocess.Popen(fixture.command(mode="stubborn",entered=entered,release=release,pids=pids),
                                       stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
            try:
                until(pids.exists, "stubborn child did not start its grandchild")
                owned = json.loads(pids.read_text())
                process.send_signal(signum)
                _,err = process.communicate(timeout=5)
                assert process.returncode == 128 + signum, err
                until(lambda: all(not running(pid) for pid in owned), "owned compiler descendants survived cancellation")
                assert fixture.saved() == before
                fixture.clean()
            finally:
                if process.poll() is None:process.kill();process.wait()
            check(signal.Signals(signum).name + " kills stubborn owned descendants and cleans temporary files")

        fixture.success()
        before = fixture.saved();count=fixture.count()
        with (root/"compiler.lock").open("r+") as held:
            fcntl.flock(held,fcntl.LOCK_EX)
            waiter = subprocess.Popen(fixture.command(),stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
            until(lambda:lock_open(waiter.pid,root/"compiler.lock"),"waiter did not open lock")
            waiter.send_signal(signal.SIGTERM)
            _,err=waiter.communicate(timeout=5)
            assert waiter.returncode == 143,err
            assert fixture.saved()==before and fixture.count()==count
        fixture.success()
        check("canceling a lock waiter neither builds nor publishes and leaves the lock usable")

        for suffix in ("", ".bootstrap.json", ".lock"):
            candidate = root/("compiler"+suffix)
            saved = candidate.read_bytes()
            candidate.unlink();candidate.symlink_to(fixture.tool)
            try:
                assert fixture.run().returncode == 1
                assert fixture.tool.read_text()=="tool-two"
            finally:
                candidate.unlink();candidate.write_bytes(saved)
                if not suffix:candidate.chmod(0o700)
        alias=root/"alias";alias.symlink_to(root,target_is_directory=True)
        command=fixture.command();command[command.index("--output")+1]=str(alias/"other")
        assert subprocess.run(command,capture_output=True).returncode==1
        source_backup=fixture.source.read_text();fixture.source.unlink();fixture.source.symlink_to(fixture.tool)
        try:assert fixture.run().returncode==1
        finally:fixture.source.unlink();fixture.source.write_text(source_backup)
        check("output, metadata, lock, parent and input symlinks are rejected without changing their targets")

        wrapper_execution(root/"checkout")
        out=root/"real-counter"
        result=subprocess.run([str(ROOT/"scripts/gsxc"),str(ROOT/"examples/reactivity/Counter.gsx"),
                               "--out",str(out),"--namespace","bootstrap_counter"],
                              cwd=ROOT,capture_output=True,text=True,timeout=60)
        assert result.returncode==0,result.stderr
        assert all((out/name).is_file() for name in ("bootstrap_counter.goose","client.goose","manifest.json"))
        assert json.loads((out/"manifest.json").read_text())["fields"]
        check("the real Goose-written compiler lowers the canonical Counter through the updated wrapper")
        check("bootstrap, wrapper execution and actual output paths support spaces")

    (ROOT/"build/bootstrap-checks.json").write_text(json.dumps({"checks":CHECKS,"platform":"Linux/POSIX",
        "limitations":["Declared inputs, not a complete import graph; other bootstrap wrappers remain unchanged.",
                        "Executable and metadata are separate atomic publications; receipt failure after executable commit forces another build."]},indent=2)+"\n")
    print(f"{len(CHECKS)} bootstrap checks passed")


def replace_backdated(path,value):
    before=path.stat()
    assert len(path.read_bytes())==len(value.encode())
    path.write_text(value)
    os.utime(path,ns=(before.st_atime_ns,before.st_mtime_ns))


def wrapper_execution(root):
    (root/"scripts").mkdir(parents=True)
    for name in ("gsxc","compiler_bootstrap.py","goose"):
        shutil.copy2(ROOT/"scripts"/name,root/"scripts"/name)
    (root/"packages/compiler").mkdir(parents=True);(root/"packages/formatting").mkdir();(root/"packages/highlight").mkdir()
    (root/"packages/compiler/gsxc.goose").write_text("// controlled tool input\n")
    tool=root/".tools/goose-v2026.5-linux-x64";(tool/"stdlib").mkdir(parents=True)
    upstream=tool/"goose"
    upstream.write_text("""#!/usr/bin/env python3
from pathlib import Path
import os,sys,json
if sys.argv[1:2] == ['toolchain']:
 print(json.dumps({'cc':{'name':'gcc','style':'cc','path':'/bin/true'}}));raise SystemExit(0)
output=Path(sys.argv[sys.argv.index('-o')+1])
output.write_text('#!/usr/bin/env python3\\nfrom pathlib import Path\\nimport sys,time\\nPath(sys.argv[1]).write_text(\"running\")\\nwhile not Path(sys.argv[2]).exists():time.sleep(.01)\\n')
output.chmod(0o700)
""")
    upstream.chmod(0o700)
    entered,release=root/"running",root/"release"
    process=subprocess.Popen([str(root/"scripts/gsxc"),str(entered),str(release)],
                             stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
    try:
        until(entered.exists,"wrapper did not execute its compiled tool")
        with (root/"build/gsxc.lock").open("r+") as lock:
            fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
        release.write_text("go")
        _,err=process.communicate(timeout=5)
        assert process.returncode==0,err
    finally:
        if process.poll() is None:process.kill();process.wait()
    check("the actual wrapper releases the bootstrap lock before running its compiled tool")


if __name__=="__main__":
    main()
