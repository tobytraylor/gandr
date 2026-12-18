from pathlib import Path
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
def rejects(source, marker):
    with tempfile.TemporaryDirectory(dir=ROOT/'build') as d:
        p=Path(d)/'Input.gsx'; out=Path(d)/'out'; p.write_text(source)
        result=subprocess.run([str(ROOT/'scripts/gsxc'),str(p),'--namespace','negative_callback','--out',str(out)],cwd=ROOT,text=True,capture_output=True)
        assert result.returncode != 0 and marker in result.stdout+result.stderr, result.stdout+result.stderr
rejects('''struct Address { city: string } struct Profile { address: Address } fn Editor<save: fn(Profile)>(profile: Profile) { return <button onClick={() => save(profile)}>Save</button>; } fn App(){ return <Editor profile={Profile { address: Address { city: "x" } }} save={missing}/>; }''','unknown callback handler missing')
rejects('''struct Profile { name: string } fn Editor<save: fn(Profile)>() { return <button onClick={() => save(Profile { name: "x" })}>Save</button>; } fn App(){ signal chosen=Profile { name: "a" }; fn save(value: i64) { chosen = Profile { name: "b" }; } return <Editor save={save}/>; }''','callback signature does not match')
print('PASS record callbacks reject unknown handlers and mismatched signatures')
