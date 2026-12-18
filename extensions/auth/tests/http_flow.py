#!/usr/bin/env python3
"""Focused local auth HTTP flow. No benchmark or external identity provider."""
from pathlib import Path
import http.client,json,secrets,os,time,socket,hashlib
ROOT=Path(__file__).resolve().parents[3]
PORT=int(os.environ.get('GANDR_AUTH_PORT',json.loads((ROOT/'config/ports.json').read_text())['development']['reactor']))
assert 5575 <= PORT <= 5599
ORIGIN=f'http://127.0.0.1:{PORT}'
checks=[]
def request(method,path,body=b'',cookie=None,extra=None):
 headers={'Origin':ORIGIN,'Sec-Fetch-Site':'same-origin','Content-Type':'application/octet-stream','X-Gandr-Auth':'1'}
 if cookie is not None:headers['Cookie']=cookie
 if extra:headers.update(extra)
 conn=http.client.HTTPConnection('127.0.0.1',PORT,timeout=8)
 conn.request(method,path,body=body,headers=headers)
 r=conn.getresponse(); data=r.read();result=(r.status,dict(r.getheaders()),data);conn.close();return result

def wire(*args):
 return b'GSXA1\n'+b''.join(str(len(a.encode())).encode()+b':'+a.encode()+b'\n' for a in args)

def raw_signup(email,password):
    body=wire(email,password)
    sock=socket.create_connection(('127.0.0.1',PORT),timeout=3)
    head=(f'POST /_gandr/auth/signup HTTP/1.1\r\nHost: 127.0.0.1:{PORT}\r\n'
          f'Origin: {ORIGIN}\r\nSec-Fetch-Site: same-origin\r\n'
          f'Content-Type: application/octet-stream\r\nX-Gandr-Auth: 1\r\n'
          f'Content-Length: {len(body)}\r\nConnection: close\r\n\r\n').encode()
    sock.sendall(head+body)
    return sock

def run():
 email='http-'+secrets.token_hex(5)+'@example.test';password='HTTP proof password & = % 🪿'
 base='/_gandr/auth/'
 status,headers,body=request('GET',base+'protected');assert status==401,(status,body)
 assert headers.get('Cache-Control')=='no-store'
 checks.append('anonymous protected read denied with no-store')
 status,_,body=request('POST',base+'signup',wire(email,password));assert status==201,(status,body)
 checks.append('actual HTTP signup accepts byte-counted UTF-8 and punctuation')
 status,_,body=request('POST',base+'signin',wire(email,'a wrong demonstration password'));assert status==401,(status,body)
 status,_,body=request('POST',base+'signin',wire('unknown-'+email,password));assert status==401,(status,body)
 checks.append('wrong and unknown credentials rejected without authentication')
 status,headers,body=request('POST',base+'signin',wire(email,password));assert status==200,(status,body)
 cookie=headers['Set-Cookie'].split(';',1)[0]
 assert len(cookie.split('=',1)[1])==64
 assert all(x in headers['Set-Cookie'] for x in ['HttpOnly','SameSite=Strict','Path=/'])
 assert headers.get('Cache-Control')=='no-store'
 assert cookie.encode() not in body and password.encode() not in body
 checks.append('successful verification sets private scoped development cookie, not response-body ticket')
 status,_,body=request('GET',base+'protected',cookie='unrelated=ok; '+cookie);assert status==200,(status,body)
 checks.append('server session authorizes protected read among other cookies')
 registry=json.loads((ROOT/'build/auth-app/generated/server-functions.json').read_text())
 protected=next(item for item in registry['functions'] if item['name']=='loadProtected')
 assert protected['arguments']==[]
 status,_,result=request('POST',protected['url'],wire(),cookie=cookie,extra={'X-GSX-RPC':'1'})
 assert status==200 and int(result)>0,(status,result)
 status,_,result=request('POST',protected['url'],wire(),extra={'X-GSX-RPC':'1'})
 assert status==200 and result==b'0',(status,result)
 checks.append('generated request context derives identity from the server session, not a public argument')
 status,_,result=request('POST',protected['url'],wire('777'),cookie=cookie,extra={'X-GSX-RPC':'1'})
 assert status==400,(status,result)
 conn=http.client.HTTPConnection('127.0.0.1',PORT,timeout=8)
 conn.request('POST',protected['url'],body=wire(),headers={'Cookie':cookie,'X-GSX-RPC':'1','Content-Type':'application/octet-stream','Sec-Fetch-Site':'same-origin'})
 missing=conn.getresponse();assert missing.status==403;missing.read();conn.close()
 checks.append('protected generated dispatch rejects forged identity arguments and missing Origin')

 status,_,body=request('GET',base+'protected',cookie=cookie+'; '+cookie);assert status in [400,401,403],(status,body)
 checks.append('duplicate session cookies cannot authorize')
 status,_,body=request('POST',base+'signout',cookie=cookie,extra={'Origin':'http://untrusted.invalid'});assert status==403,(status,body)
 status,_,body=request('GET',base+'protected',cookie=cookie);assert status==200,(status,body)
 checks.append('cross-origin logout rejected without revoking current session')
 conn=http.client.HTTPConnection('127.0.0.1',PORT,timeout=8)
 conn.request('POST',base+'signout',body=b'',headers={'Cookie':cookie,'X-Gandr-Auth':'1','Content-Type':'application/octet-stream','Sec-Fetch-Site':'same-origin'})
 missing=conn.getresponse();assert missing.status==403;missing.read();conn.close()
 checks.append('missing Origin cannot bypass mutation policy with fetch metadata alone')
 status,headers,body=request('POST',base+'signout',cookie=cookie);assert status==200,(status,body)
 assert 'Max-Age=0' in headers['Set-Cookie'] and 'Path=/' in headers['Set-Cookie']
 status,_,body=request('GET',base+'protected',cookie=cookie);assert status==401,(status,body)
 checks.append('logout clears matching cookie and revokes the saved server ticket')
 status,_,result=request('POST',protected['url'],wire(),cookie=cookie,extra={'X-GSX-RPC':'1'})
 assert status==200 and result==b'0',(status,result)
 checks.append('generated context does not authorize a revoked session ticket')


 # Keep one expensive signup in flight. A second admission is rejected while
 # the independent reactor remains responsive. Disconnecting the first
 # request must cancel publication, allowing the same address to retry.
 pending_email='disconnect-'+secrets.token_hex(5)+'@example.test'
 pending_password='a pending password that is long enough'
 primary=raw_signup(pending_email,pending_password)
 time.sleep(0.02)
 status,_,_=request('POST',base+'signup',wire('busy-'+pending_email,pending_password))
 assert status==503,status
 health_status,_,health_body=request('GET','/health')
 assert health_status==200 and health_body==b'ok',(health_status,health_body)
 checks.append('worker admission rejects a concurrent signup while health remains responsive')
 primary.close()
 retry_status=0
 for _ in range(30):
  time.sleep(0.05)
  retry_status,_,_=request('POST',base+'signup',wire(pending_email,pending_password))
  if retry_status in (201,409): break
 assert retry_status==201,retry_status
 checks.append('disconnect cancels the pending request and permits a same-address retry')
 (ROOT/'build/auth-http-review/http-checks.json').write_text(json.dumps({'checks':checks,'port':PORT,'sourceSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),'fullSuiteRun':False,'benchmarksRun':False},indent=2)+'\n')
 print(len(checks),'focused local auth HTTP checks passed')
if __name__=='__main__':run()
