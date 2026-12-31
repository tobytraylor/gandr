"""Focused native proof; matching browser assets use the separate pinned backend."""
from pathlib import Path
import ctypes,gzip,zlib,http.client,json,subprocess,socket,time,hashlib,shutil,os

ROOT=Path(__file__).resolve().parent
REPO=Path(os.environ.get('GANDR_REPO_ROOT', str(Path(__file__).resolve().parents[4]))).resolve()
BUILD=REPO/'build/ftlc/gandr'
OUT=BUILD/'proof-packaged'
PORT=json.loads((REPO/'config/ports.json').read_text())['tests']['site']
OUT.mkdir(exist_ok=True)
compiler=OUT/'gandr-native';shutil.copyfile(BUILD/'gandr-native',compiler);compiler.chmod(0o755)
source=OUT/'App.gsx';shutil.copyfile(ROOT/'fixtures-App.gsx',source)
assets=OUT/'assets';assets.mkdir(exist_ok=True)
env={'PATH':'/no-external-tools','HOME':str(OUT/'home'),'FTLC_GOOSE_TRACE':'1','FTLC_GANDR_CLIENT_OUT':str(assets)}
def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()
report={'checks':[],'nativeBuildEnvironment':env,'browserBackend':'separate pinned Goose-to-Wasm; no browser execution claim'}
def run(name,args,environment=env):
    p=subprocess.run([str(x) for x in args],cwd=OUT,env=environment,capture_output=True,text=True)
    (OUT/(name+'.stdout')).write_text(p.stdout);(OUT/(name+'.stderr')).write_text(p.stderr)
    if p.returncode:raise AssertionError(name+': '+p.stdout[-2000:]+p.stderr[-6000:])
    return p
run('native-build',[compiler,'build',source,'-o',OUT/'server'])
before=digest(OUT/'server')
bad=OUT/'Invalid.gsx';bad.write_text('fn App() {\n    signal count = 2;\n    signal doubled = count * 2;\n    return <button onClick={() => doubled = 9}>{doubled}</button>;\n}\n')
p=subprocess.run([str(compiler),'build',str(bad),'-o',str(OUT/'server')],cwd=OUT,env=env,capture_output=True,text=True)
(OUT/'rejection.stdout').write_text(p.stdout);(OUT/'rejection.stderr').write_text(p.stderr)
assert p.returncode!=0 and 'Invalid.gsx:4:' in p.stderr and ('read-only' in p.stderr or 'derived' in p.stderr),p.stderr
assert digest(OUT/'server')==before
assert not list(OUT.glob('*.candidate-*'))
report['checks'].append('GSX source diagnostic and prior native output preservation')
wasm=REPO/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
run('browser-assets',[wasm/'bin/goosew',assets/'client.goose','--stdlib',wasm/'stdlib-web','-O2','-o',assets/'app.wasm'],os.environ.copy())
shutil.copyfile(REPO/'packages/browser/solid-bridge.js',assets/'application-bridge.js');(assets/'vendor').mkdir(exist_ok=True)
for name in ['runtime.js','memory.js','float.js','math.js']:shutil.copyfile(REPO/'packages/browser/vendor'/name,assets/'vendor'/name)
probe=socket.socket();probe.bind(('127.0.0.1',PORT));probe.close()
log=(OUT/'server.log').open('w')
server=subprocess.Popen([str(OUT/'server'),str(PORT)],cwd=assets,env={'PATH':'/no-external-tools'},stdout=log,stderr=subprocess.STDOUT,start_new_session=True)
def request(path='/',encoding=None):
    conn=http.client.HTTPConnection('127.0.0.1',PORT,timeout=4)
    headers={} if encoding is None else {'Accept-Encoding':encoding+', identity;q=0'}
    conn.request('GET',path,headers=headers);response=conn.getresponse();body=response.read();h=dict(response.getheaders());conn.close()
    return response.status,{k.lower():v for k,v in h.items()},body
def brotli(data):
    lib=ctypes.CDLL('libbrotlidec.so.1');fn=lib.BrotliDecoderDecompress
    fn.argtypes=[ctypes.c_size_t,ctypes.c_void_p,ctypes.POINTER(ctypes.c_size_t),ctypes.c_void_p];fn.restype=ctypes.c_int
    output=ctypes.create_string_buffer(65536);size=ctypes.c_size_t(len(output));input=ctypes.create_string_buffer(data)
    assert fn(len(data),input,ctypes.byref(size),output)==1
    return output.raw[:size.value]
try:
    for _ in range(100):
        if server.poll() is not None:raise AssertionError('server exited: '+(OUT/'server.log').read_text())
        try:
            status,_,body=request('/health')
            if status==200 and body==b'ok':break
        except (OSError,http.client.HTTPException):time.sleep(.03)
    else:raise AssertionError('server readiness timeout')
    status,_,plain=request();assert status==200 and b'Gandr source-linked server' in plain and b'>4<' in plain
    (OUT/'response.html').write_bytes(plain);report['checks'].append('real native SSR and health')
    for encoding,decode in [('gzip',gzip.decompress),('br',brotli),('deflate',zlib.decompress)]:
        status,headers,body=request(encoding=encoding)
        assert status==200 and headers.get('content-encoding')==encoding,(status,headers)
        assert decode(body)==plain and int(headers['content-length'])==len(body)
        assert 'accept-encoding' in headers.get('vary','').lower()
        (OUT/(encoding+'.body')).write_bytes(body);report['checks'].append(encoding+' HTTP roundtrip')
    report.update({'status':'passed','port':PORT,'compilerBytes':compiler.stat().st_size,'compilerSha256':digest(compiler),'serverBytes':(OUT/'server').stat().st_size,'serverSha256':before,'resourceId':json.loads((BUILD/'resource-manifest.json').read_text())['id']})
    (OUT/'qualification.json').write_text(json.dumps(report,indent=2)+'\n')
    print('PASS packaged Gandr -> Goose -> C -> FTLC server, source rejection, SSR and gzip/br/deflate HTTP')
finally:
    if server.poll() is None:
        server.terminate()
        try:server.wait(timeout=5)
        except subprocess.TimeoutExpired:server.kill();server.wait(timeout=2)
    log.close()
