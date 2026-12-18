// Process adapter only; all GSX parsing/layout lives in the Goose formatter.
'use strict';
const {spawn}=require('node:child_process');
const fs=require('node:fs');
const path=require('node:path');
const {TextDecoder}=require('node:util');
function contains(folder,file){const rel=path.relative(folder,file);return rel===''||(!rel.startsWith('..'+path.sep)&&rel!=='..'&&!path.isAbsolute(rel));}
function findFormatter(filename,folders,configured=''){
  const owner=folders.filter(folder=>contains(folder,filename)).sort((a,b)=>b.length-a.length)[0]||folders[0];
  if(configured){return {command:path.isAbsolute(configured)||!configured.includes(path.sep)?configured:path.resolve(owner||path.dirname(filename),configured),cwd:owner||path.dirname(filename)};}
  if(owner){
    let current=contains(owner,filename)?path.dirname(filename):owner;
    while(contains(owner,current)){
      const command=path.join(current,'scripts','gsxfmt');
      if(fs.existsSync(command)&&fs.statSync(command).isFile())return {command,cwd:current};
      if(current===owner)break;current=path.dirname(current);
    }
  }
  throw Error('No GSX formatter found. Set gsx.formatter.path or open the Gandr repository workspace.');
}
function runFormatter(input,{command,cwd,filename='<editor>',tabSize=4,printWidth=80,insertSpaces=true,token,timeoutMs=15000,maxBytes=32*1024*1024}={}){
  return new Promise((resolve,reject)=>{
    if(Buffer.from(input,'utf8').toString('utf8')!==input){reject(Error('Source contains an unpaired UTF-16 surrogate.'));return;}
    if(Buffer.byteLength(input)>8*1024*1024){reject(Error('GSX formatting input exceeds 8 MiB.'));return;}
    if(token?.isCancellationRequested){resolve(null);return;}
    const width=Number.isInteger(tabSize)&&tabSize>=1&&tabSize<=8?tabSize:4;
    if(!Number.isInteger(printWidth)||printWidth<40||printWidth>240){reject(Error('GSX print width must be an integer between 40 and 240.'));return;}
    const args=['--stdin-filepath',filename,'--indent-width',String(width),'--print-width',String(printWidth)];if(!insertSpaces)args.push('--tabs');
    let child;try{child=spawn(command,args,{cwd,shell:false,stdio:['pipe','pipe','pipe'],windowsHide:true,detached:process.platform!=='win32'});}catch(error){reject(error);return;}
    const chunks=[],errors=[];let size=0,errorSize=0,finished=false,cancelSubscription,timer,killTimer;
    const finish=(error,value)=>{if(finished)return;finished=true;clearTimeout(timer);cancelSubscription?.dispose();if(error)reject(error);else resolve(value);};
    const kill=signal=>{try{if(process.platform!=='win32'&&child.pid)process.kill(-child.pid,signal);else child.kill(signal);}catch(error){if(error.code!=='ESRCH')child.kill(signal);}};
    const stop=(error,value)=>{if(finished)return;kill('SIGTERM');killTimer=setTimeout(()=>kill('SIGKILL'),500);killTimer.unref();finish(error,value);};
    child.on('error',error=>finish(error));
    child.stdout.on('data',bytes=>{if(finished)return;size+=bytes.length;if(size>maxBytes){stop(Error('GSX formatter output exceeds the limit.'));return;}chunks.push(bytes);});
    child.stderr.on('data',bytes=>{if(finished)return;if(errorSize<65536){const part=bytes.subarray(0,65536-errorSize);errors.push(part);errorSize+=part.length;}});
    child.stdin.on('error',error=>{if(error.code!=='EPIPE')stop(error);});
    child.on('close',(code,signal)=>{
      clearTimeout(killTimer);
      if(finished)return;
      if(code!==0){finish(Error(Buffer.concat(errors).toString('utf8').trim()||`GSX formatter exited ${code??signal}.`));return;}
      try{finish(null,new TextDecoder('utf-8',{fatal:true}).decode(Buffer.concat(chunks)));}catch(error){finish(Error('GSX formatter returned invalid UTF-8.'));}
    });
    timer=setTimeout(()=>stop(Error('GSX formatter timed out.')),timeoutMs);
    cancelSubscription=token?.onCancellationRequested(()=>stop(null,null));
    if(token?.isCancellationRequested){stop(null,null);return;}
    child.stdin.end(input,'utf8');
  });
}
module.exports={findFormatter,runFormatter};
