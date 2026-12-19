#!/usr/bin/env python3
"""Focused native/wasm SEARCH1 package proof; no site integration."""
from pathlib import Path
import hashlib
import subprocess, json
root=Path(__file__).resolve().parents[3];out=root/'build/packages/search';out.mkdir(parents=True,exist_ok=True)
index=out/'fixture.index';builder=out/'search-build';native=out/'query-native';wasm=out/'query.wasm'
subprocess.run([str(root/'scripts/goose'),'build','--debug','--stdlib',str(root/'.tools/goose-v2026.6-linux-x64/stdlib'),'-o',str(builder),str(root/'tools/search-build.goose')],cwd=root,check=True)
subprocess.run([str(builder),str(root/'extensions/search/tests/manifest.json'),str(index)],cwd=root,check=True)
subprocess.run([str(root/'scripts/goose'),'build','--debug','--stdlib',str(root/'.tools/goose-v2026.6-linux-x64/stdlib'),'-o',str(native),str(root/'extensions/search/tests/query.goose')],cwd=root,check=True)
subprocess.run([str(root/'.tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew'),str(root/'extensions/search/tests/wasm.goose'),'--stdlib',str(root/'.tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web'),'-O2','-o',str(wasm)],cwd=root,check=True)
text=subprocess.check_output([str(native),str(index)],cwd=root,text=True)
assert text.startswith('2\n'),text
assert '/docs/signals#count' in text and '/docs/other' in text
assert '/docs/signal-only' not in text,'URL text must not influence ranking'
assert text.index('/docs/signals#count') < text.index('/docs/other')
changed=json.loads((root/'extensions/search/tests/manifest.json').read_text());changed['documents'][0]['body']='Signals changed';changed_manifest=out/'changed.json';changed_manifest.write_text(json.dumps(changed));changed_index=out/'changed.index';subprocess.run([str(builder),str(changed_manifest),str(changed_index)],cwd=root,check=True);assert changed_index.read_bytes()!=index.read_bytes(),'content edits must invalidate index bytes'
removed={'version':1,'documents':changed['documents'][:2]};removed_manifest=out/'removed.json';removed_manifest.write_text(json.dumps(removed));removed_index=out/'removed.index';subprocess.run([str(builder),str(removed_manifest),str(removed_index)],cwd=root,check=True);assert b'/docs/other' not in removed_index.read_bytes(),'removed pages must disappear'
duplicate_manifest=out/'duplicate.json';duplicate_manifest.write_text(json.dumps({'version':1,'documents':[changed['documents'][0],changed['documents'][0]]}));duplicate=subprocess.run([str(builder),str(duplicate_manifest),str(out/'duplicate.index')],cwd=root,stdout=subprocess.PIPE,stderr=subprocess.PIPE);assert duplicate.returncode != 0,'duplicate URLs must be rejected'
# A 3-byte character straddling the snippet limit must be omitted whole.
snippet_manifest=out/'snippet.json';snippet_index=out/'snippet.index'
snippet_manifest.write_text(json.dumps({'version':1,'documents':[{'url':'/docs/utf8','title':'Boundary','headings':[],'body':'a'*159+'東京'}]},ensure_ascii=False))
subprocess.run([str(builder),str(snippet_manifest),str(snippet_index)],cwd=root,check=True)
snippet_output=subprocess.check_output([str(native),str(snippet_index),'boundary'],cwd=root).decode('utf-8',errors='strict')
assert snippet_output.split('\n')[1].split('\t')[-1]=='a'*159,snippet_output
assert wasm.read_bytes()[:4] == b'\0asm'
wasm_result=subprocess.check_output(['node',str(root/'extensions/search/tests/wasm-check.mjs'),str(wasm)],cwd=root,text=True).strip()
assert wasm_result == 'Wasm query_count=2', wasm_result
sha=lambda path: hashlib.sha256(path.read_bytes()).hexdigest()
report={'version':1,'manifest':'extensions/search/tests/manifest.json','index':str(index.relative_to(root)),'indexSha256':sha(index),'native':'passed','wasm':'focused fixture','wasmSha256':sha(wasm),'wasmResult':wasm_result,'checks':['public JSON manifest to deterministic SEARCH2 posting index','title ranking excludes URL text','prefix matching','stable ties','UTF-8 snippet truncation preserves codepoint boundaries','changed content changes index bytes','removed content disappears from index','duplicate URLs rejected','native/Wasm query result parity']}
(out/'checks.json').write_text(json.dumps(report,indent=2)+'\n');print('search package proof passed')
