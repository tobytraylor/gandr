// Thin LSP transport/client. All GSX analysis stays in the native compiler.
'use strict';
const {spawn}=require('node:child_process');
const fs=require('node:fs');
const path=require('node:path');
function compilerCommand(folder,configured=''){
  if(configured)return {command:path.isAbsolute(configured)||!configured.includes(path.sep)?configured:path.resolve(folder,configured),args:['--lsp']};
  const local=path.join(folder,'scripts','gsxc');
  return fs.existsSync(local)?{command:local,args:['--lsp']}:{command:'gandr',args:['lsp']};
}
class Connection{
  constructor(child,onMessage,onError){
    this.child=child;this.buffer=Buffer.alloc(0);this.onMessage=onMessage;this.onError=onError;
    child.stdout.on('data',chunk=>{try{this.accept(chunk);}catch(error){onError(error);child.kill();}});
    child.on('error',onError);child.stdin.on('error',error=>{if(error.code!=='EPIPE')onError(error);});
  }
  accept(chunk){
    this.buffer=Buffer.concat([this.buffer,chunk]);
    while(this.buffer.length){
      const end=this.buffer.indexOf('\r\n\r\n');if(end<0){if(this.buffer.length>8192)throw Error('Invalid LSP header');return;}
      const match=/^Content-Length:\s*(\d+)\r?$/im.exec(this.buffer.subarray(0,end).toString('ascii'));
      if(!match)throw Error('Missing LSP Content-Length');const size=Number(match[1]);
      if(size>1048576)throw Error('LSP response exceeds 1 MiB');if(this.buffer.length<end+4+size)return;
      const body=this.buffer.subarray(end+4,end+4+size);this.buffer=this.buffer.subarray(end+4+size);this.onMessage(JSON.parse(body.toString('utf8')));
    }
  }
  send(message){const body=Buffer.from(JSON.stringify(message));this.child.stdin.write(Buffer.concat([Buffer.from(`Content-Length: ${body.length}\r\n\r\n`),body]));}
}
function activateLanguageServer(vscode,context){
  const output=vscode.window.createOutputChannel('Gandr language server');
  const diagnostics=vscode.languages.createDiagnosticCollection('gandr');
  context.subscriptions.push(output,diagnostics);
  let connection,child,ready=false,disposed=false;const opened=new Set();const pending=new Map();let nextRequest=10;
  const supported=doc=>doc.languageId==='gsx'&&doc.uri.scheme==='file'&&!doc.isClosed;
  function notify(method,params){connection?.send({jsonrpc:'2.0',method,params});}
  function request(method,params,document,token){
    if(!ready||!connection||pending.size>=8||!supported(document)||token?.isCancellationRequested)return Promise.resolve(undefined);
    const id=nextRequest++;const version=document.version;
    return new Promise(resolve=>{
      const entry={resolve,document,version,token,subscription:undefined};pending.set(id,entry);
      if(token?.onCancellationRequested)entry.subscription=token.onCancellationRequested(()=>{if(!pending.has(id))return;notify('$/cancelRequest',{id});settle(id,undefined);});
      connection.send({jsonrpc:'2.0',id,method,params});
    });
  }
  function settle(id,value){const entry=pending.get(id);if(!entry)return false;pending.delete(id);entry.subscription?.dispose?.();entry.resolve(value);return true;}
  function completeRequest(message){
    const entry=pending.get(message.id);if(!entry)return false;if(entry.token?.isCancellationRequested||entry.document.isClosed||entry.document.version!==entry.version){settle(message.id,undefined);return true;}if(message.error||message.result===null||message.result===undefined){settle(message.id,undefined);return true;}settle(message.id,message.result);return true;
  }
  function open(doc){if(!ready||!supported(doc)||opened.has(doc.uri.toString()))return;opened.add(doc.uri.toString());notify('textDocument/didOpen',{textDocument:{uri:doc.uri.toString(),languageId:'gsx',version:doc.version,text:doc.getText()}});}
  function start(){
    if(disposed||child||!vscode.workspace.isTrusted)return;
    const config=vscode.workspace.getConfiguration('gsx');if(!config.get('languageServer.enable',true))return;
    const folder=vscode.workspace.workspaceFolders?.[0]?.uri.fsPath;if(!folder)return;
    const selected=compilerCommand(folder,config.get('languageServer.path',''));
    child=spawn(selected.command,selected.args,{cwd:folder,shell:false,stdio:['pipe','pipe','pipe'],windowsHide:true});
    const report=error=>output.appendLine(String(error.message||error));
    child.stderr.on('data',bytes=>output.append(bytes.subarray(0,8192).toString('utf8')));
    child.on('close',()=>{ready=false;child=undefined;connection=undefined;opened.clear();diagnostics.clear();for(const id of [...pending.keys()])settle(id,undefined);});
    connection=new Connection(child,message=>{
      if(message.id!==undefined&&message.id!==1&&message.id!==2&&completeRequest(message))return;
      if(message.id===1&&message.result){ready=true;notify('initialized',{});for(const doc of vscode.workspace.textDocuments)open(doc);return;}
      if(message.id===2){notify('exit',{});return;}
      if(message.method==='window/logMessage'){output.appendLine(message.params.message);return;}
      if(message.method!=='textDocument/publishDiagnostics')return;
      const params=message.params;const doc=vscode.workspace.textDocuments.find(doc=>doc.uri.toString()===params.uri&&!doc.isClosed);
      if(!doc)return;if(params.version!==undefined&&params.version!==doc.version)return;
      const values=params.diagnostics.map(item=>{const p=item.range;const d=new vscode.Diagnostic(new vscode.Range(p.start.line,p.start.character,p.end.line,p.end.character),item.message,vscode.DiagnosticSeverity.Error);d.source='gandr';d.code=item.code;return d;});
      diagnostics.set(doc.uri,values);
    },report);
    connection.send({jsonrpc:'2.0',id:1,method:'initialize',params:{processId:process.pid,rootUri:vscode.workspace.workspaceFolders[0].uri.toString(),capabilities:{general:{positionEncodings:['utf-16']}}}});
  }
  context.subscriptions.push(
    vscode.workspace.onDidOpenTextDocument(doc=>{start();open(doc);}),
    vscode.workspace.onDidChangeTextDocument(event=>{if(ready&&supported(event.document)&&opened.has(event.document.uri.toString()))notify('textDocument/didChange',{textDocument:{uri:event.document.uri.toString(),version:event.document.version},contentChanges:[{text:event.document.getText()}]});}),
    vscode.workspace.onDidCloseTextDocument(doc=>{const uri=doc.uri.toString();diagnostics.delete(doc.uri);if(opened.delete(uri))notify('textDocument/didClose',{textDocument:{uri}});}),
    vscode.workspace.onDidGrantWorkspaceTrust(()=>start()),
    {dispose(){disposed=true;ready=false;for(const id of [...pending.keys()])settle(id,undefined);if(connection)connection.send({jsonrpc:'2.0',id:2,method:'shutdown'});const process=child;if(process){const timer=setTimeout(()=>process.kill(),500);timer.unref();}}}
  );
  const providerDocument=(document,position,token,method,convert)=>request(method,{textDocument:{uri:document.uri.toString()},...(position?{position:{line:position.line,character:position.character}}:{})},document,token).then(result=>convert(result)).catch(()=>undefined);
  context.subscriptions.push(
    vscode.languages.registerCompletionItemProvider('gsx',{provideCompletionItems(document,position,token){return providerDocument(document,position,token,'textDocument/completion',result=>{if(!result||!Array.isArray(result.items))return undefined;const items=result.items.filter(item=>item&&typeof item.label==='string').map(item=>{const kind=item.kind===7?vscode.CompletionItemKind.Class:undefined;return new vscode.CompletionItem(item.label,kind);});return new vscode.CompletionList(items,Boolean(result.isIncomplete));});}},'<'),
    vscode.languages.registerHoverProvider('gsx',{provideHover(document,position,token){return providerDocument(document,position,token,'textDocument/hover',result=>{if(!result||!result.contents||result.contents.kind!=='markdown'||typeof result.contents.value!=='string')return undefined;const markdown=new vscode.MarkdownString(result.contents.value);markdown.isTrusted=false;return new vscode.Hover(markdown);});}}),
    vscode.languages.registerDefinitionProvider('gsx',{provideDefinition(document,position,token){return providerDocument(document,position,token,'textDocument/definition',result=>{if(!Array.isArray(result))return undefined;return result.filter(item=>item&&typeof item.uri==='string'&&item.range).map(item=>new vscode.Location(vscode.Uri.parse(item.uri),new vscode.Range(item.range.start.line,item.range.start.character,item.range.end.line,item.range.end.character)));});}}),
    vscode.languages.registerDocumentSymbolProvider('gsx',{provideDocumentSymbols(document,token){return providerDocument(document,undefined,token,'textDocument/documentSymbol',result=>{
      if(!Array.isArray(result))return undefined;
      return result.filter(item=>item&&typeof item.name==='string'&&item.kind===12&&item.location?.uri===document.uri.toString()&&item.location.range).map(item=>{
        const p=item.location.range,location=new vscode.Location(vscode.Uri.parse(item.location.uri),new vscode.Range(p.start.line,p.start.character,p.end.line,p.end.character));
        return new vscode.SymbolInformation(item.name,vscode.SymbolKind.Function,'',location);
      });
    });}})
  );
  start();
}
module.exports={Connection,compilerCommand,activateLanguageServer};
