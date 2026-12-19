#!/usr/bin/env python3
"""A shared text/key control retains its live input request and one identity."""
from pathlib import Path
from html.parser import HTMLParser
import json
import subprocess

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/async-keyboard/combined';OUT.mkdir(parents=True,exist_ok=True)
subprocess.run([str(ROOT/'scripts/gsxc'),str(ROOT/'tests/fixtures/async-keyboard/Combined.gsx'),
 '--async-view','--functions',str(ROOT/'examples/async_keyboard/Functions.gsx'),
 '--support',str(ROOT/'examples/async_constants/capabilities.goose'),
 '--support-namespace','constant_model_support','--namespace','combined_keyboard','--out',str(OUT)],cwd=ROOT,check=True)
probe=OUT/'probe.goose';probe.write_text('''import std;
import os;
import combined_keyboard;
import combined_keyboard_owner;
import async_tasks from "'''+str(ROOT/'packages/runtime/tasks')+'''";
import async_tasks.async_values;
namespace o=combined_keyboard_owner;namespace q=async_tasks;namespace av=async_values;
fn gather(m:o::Owner&,work:q::Work[>..]&) {work.clear();loop {let w,ok=o::take_work(m);if !ok {break;}if w.kind==q::START {work.push(w);}}}
fn main() {
 var m=o::begin();var work:q::Work[>..]=[];gather(m,work);
 assert(work.len==1);assert(o::complete(m,work[0].ticket,200,"0"));o::published(m);
 var html:u8[>..]=[];combined_keyboard::html(html,m.published);let argv=args();assert(argv.len==2&&write_file(argv[1],html));
 assert(o::stage(m,0,"a",true)!=0);o::flush(m);gather(m,work);assert(work.len==1&&work[0].request.key==1);let pending=work[0].ticket;
 assert(o::stage(m,1,"Enter",true)!=0);o::flush(m);gather(m,work);assert(work.len==0);
 assert(o::complete(m,pending,200,"1"));assert(av::view(m.published.v0)=="a"&&av::view(m.published.v1)=="Enter"&&m.published.v2==1);
 print("PASS text and key handlers share the control without cancelling pending input work");o::dispose(m);
}
''')
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'probe'),str(probe)],cwd=ROOT,check=True)
result=subprocess.run([str(OUT/'probe'),str(OUT/'body.html')],cwd=ROOT,capture_output=True,text=True,check=True)
(OUT/'native-output.txt').write_text(result.stdout)
class Inputs(HTMLParser):
 def __init__(self):super().__init__();self.rows=[]
 def handle_starttag(self,tag,attrs):
  if tag=='input':self.rows.append(attrs)
parser=Inputs();parser.feed((OUT/'body.html').read_text());attrs,=parser.rows
names=[name for name,_ in attrs]
assert names.count('data-gs-component')==1 and names.count('data-gs-component-generation')==1,attrs
assert 'data-gs-input' in names and 'data-gs-keydown' in names
(OUT/'report.json').write_text(json.dumps({'passed':True,'checks':['one identity for combined input/key handlers','pending input request retained across a key event','matching text/key/async result publication'],'fullSuiteRun':False},indent=2)+'\n')
print('PASS combined async input/key control and retained pending request')
