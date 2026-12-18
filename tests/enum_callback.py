from pathlib import Path
import subprocess, tempfile
ROOT=Path(__file__).resolve().parents[1]
def rejects(source):
    with tempfile.TemporaryDirectory(dir=ROOT/'build') as d:
        p=Path(d)/'Input.gsx'; out=Path(d)/'out'; p.write_text(source)
        r=subprocess.run([str(ROOT/'scripts/gsxc'),str(p),'--namespace','enum_negative','--out',str(out)],cwd=ROOT,text=True,capture_output=True)
        assert r.returncode != 0 and 'callback signature does not match' in r.stdout+r.stderr, r.stdout+r.stderr
rejects('''import messages from "../../build/packages/i18n"; fn Picker<onLocale: fn(messages::Locale)>() { return <button onClick={() => onLocale(messages::Locale.es)}>Pick</button>; } fn App(){ signal locale=messages::Locale.en; fn setLocale(next: i64) { locale=messages::Locale.en; } return <Picker onLocale={setLocale}/>; }''')
print('PASS imported enum callback rejects a different enum/scalar handler type')
