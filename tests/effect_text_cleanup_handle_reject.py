#!/usr/bin/env python3
"""String cleanup handles fail during GSX compilation, before Goose output."""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(dir=ROOT / "build") as tmp:
    out = Path(tmp)
    source = out / "StringHandle.gsx"
    source.write_text('''fn App() {
    signal label = "one";
    effect(label) {
        value =>
        let subscription: string = subscribeLabel(value);
        cleanup(subscription) { handle =>
            unsubscribeLabel(handle, value);
        }
    }
    return (<main><p>{label}</p></main>);
}
''')
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--support", str(ROOT / "examples/reactivity/effect-text-support.goose"), "--support-namespace", "text_effect_support", "--namespace", "text_handle_reject", "--out", str(out / "generated")], cwd=ROOT, text=True, capture_output=True)
    message = result.stdout + result.stderr
    assert result.returncode != 0, message
    assert "effect cleanup handles support only i64 or bool" in message, message
    assert not (out / "generated" / "client.goose").exists(), "rejection must precede generated Goose output"
print("B008 string cleanup handle rejects before generated output")
