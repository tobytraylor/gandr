// Thin LSP transport/client. All GSX analysis stays in the native compiler.
'use strict';
const {spawn}=require('node:child_process');
const fs=require('node:fs');
const path=require('node:path');
const PROFILE_FLAGS=new Set(['--async','--async-view','--actions','--stream-output','--native-host']);
const PROFILE_VALUE_FLAGS=new Set(['--functions','--support','--server-functions','--support-namespace','--async-timeout-ms','--root','--include','--diagnostics']);
function profileArguments(value=[]){
  if(value===undefined||value===null||value==='')return [];
  if(!Array.isArray(value)||value.length>32)throw Error('gsx.languageServer.arguments must be an array of at most 32 strings');
  const result=[];for(let i=0;i<value.length;i++){
    const item=value[i];if(typeof item!=='string'||item.length===0||item.length>2048)throw Error('gsx.languageServer.arguments contains an invalid value');
    if(PROFILE_FLAGS.has(item)){result.push(item);continue;}
    if(PROFILE_VALUE_FLAGS.has(item)){const next=value[++i];if(typeof next!=='string'||next.length===0||next.length>2048||next.startsWith('--'))throw Error(`${item} requires one value`);result.push(item,next);continue;}
    throw Error(`unsupported language-server profile argument: ${item}`);
  }return result;
}
function compilerCommand(folder,configured='',profile=[]){
  const profileArgs=profileArguments(profile).map(value=>value.replace(/\$\{workspaceFolder\}/g,folder));
  if(configured){const expanded=configured.replace(/\$\{workspaceFolder\}/g,folder);const command=path.isAbsolute(expanded)||!expanded.includes(path.sep)?expanded:path.resolve(folder,expanded);const base=path.basename(command).toLowerCase();return {command,args:(base==='gandr'||base==='gandr.exe'?['lsp']:['--lsp']).concat(profileArgs)};}
  const local=path.join(folder,'scripts','gsxc');
  return fs.existsSync(local)?{command:local,args:['--lsp'].concat(profileArgs)}:{command:'gandr',args:['lsp'].concat(profileArgs)};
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
  function cancelPending(){for(const id of [...pending.keys()]){notify('$/cancelRequest',{id});settle(id,undefined);}}
  function completeRequest(message){
    const entry=pending.get(message.id);if(!entry)return false;if(entry.token?.isCancellationRequested||entry.document.isClosed||entry.document.version!==entry.version){settle(message.id,undefined);return true;}if(message.error||message.result===null||message.result===undefined){settle(message.id,undefined);return true;}settle(message.id,message.result);return true;
  }
  function open(doc){if(!ready||!supported(doc)||opened.has(doc.uri.toString()))return;cancelPending();opened.add(doc.uri.toString());notify('textDocument/didOpen',{textDocument:{uri:doc.uri.toString(),languageId:'gsx',version:doc.version,text:doc.getText()}});}
  function start(){
    if(disposed||child||!vscode.workspace.isTrusted)return;
    const config=vscode.workspace.getConfiguration('gsx');if(!config.get('languageServer.enable',true))return;
    const folder=vscode.workspace.workspaceFolders?.[0]?.uri.fsPath;if(!folder)return;
    let selected;try{selected=compilerCommand(folder,config.get('languageServer.path',''),config.get('languageServer.arguments',[]));}catch(error){output.appendLine(String(error.message||error));return;}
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
    vscode.workspace.onDidChangeTextDocument(event=>{if(ready&&supported(event.document)&&opened.has(event.document.uri.toString())){cancelPending();notify('textDocument/didChange',{textDocument:{uri:event.document.uri.toString(),version:event.document.version},contentChanges:[{text:event.document.getText()}]});}}),
    vscode.workspace.onDidCloseTextDocument(doc=>{const uri=doc.uri.toString();diagnostics.delete(doc.uri);if(opened.delete(uri)){cancelPending();notify('textDocument/didClose',{textDocument:{uri}});}}),
    vscode.workspace.onDidGrantWorkspaceTrust(()=>start()),
    {dispose(){disposed=true;ready=false;for(const id of [...pending.keys()])settle(id,undefined);if(connection)connection.send({jsonrpc:'2.0',id:2,method:'shutdown'});const process=child;if(process){const timer=setTimeout(()=>process.kill(),500);timer.unref();}}}
  );
  const providerDocument=(document,position,token,method,convert)=>request(method,{textDocument:{uri:document.uri.toString()},...(position?{position:{line:position.line,character:position.character}}:{})},document,token).then(result=>convert(result)).catch(()=>undefined);
  context.subscriptions.push(
    vscode.languages.registerCompletionItemProvider('gsx',{provideCompletionItems(document,position,token){return providerDocument(document,position,token,'textDocument/completion',result=>{if(!result||!Array.isArray(result.items))return undefined;const items=result.items.filter(item=>item&&typeof item.label==='string').map(item=>{const kind=item.kind===20?vscode.CompletionItemKind.EnumMember:item.kind===22?vscode.CompletionItemKind.Struct:item.kind===5?vscode.CompletionItemKind.Field:item.kind===3?vscode.CompletionItemKind.Function:item.kind===7?vscode.CompletionItemKind.Class:item.kind===14?vscode.CompletionItemKind.Keyword:item.kind===10?vscode.CompletionItemKind.Property:undefined;const completion=new vscode.CompletionItem(item.label,item.kind===13?vscode.CompletionItemKind.Enum:kind);if(item.textEdit&&item.textEdit.range&&typeof item.textEdit.newText==='string'){const r=item.textEdit.range;completion.range=new vscode.Range(r.start.line,r.start.character,r.end.line,r.end.character);completion.insertText=item.insertTextFormat===2?new vscode.SnippetString(item.textEdit.newText):item.textEdit.newText;}else if(typeof item.insertText==='string')completion.insertText=item.insertTextFormat===2?new vscode.SnippetString(item.insertText):item.insertText;if(typeof item.detail==='string')completion.detail=item.detail;if(typeof item.documentation==='string')completion.documentation=item.documentation;return completion;});return new vscode.CompletionList(items,Boolean(result.isIncomplete));});}},'<','/',' ','.',':'),
    vscode.languages.registerOnTypeFormattingEditProvider('gsx',{provideOnTypeFormattingEdits(document,position,ch,options,token){return request('textDocument/onTypeFormatting',{textDocument:{uri:document.uri.toString()},position:{line:position.line,character:position.character},ch,options},document,token).then(result=>{if(!Array.isArray(result))return undefined;return result.filter(edit=>edit&&edit.range&&typeof edit.newText==='string').map(edit=>new vscode.TextEdit(new vscode.Range(edit.range.start.line,edit.range.start.character,edit.range.end.line,edit.range.end.character),edit.newText));}).catch(()=>undefined);}},'>'),
    vscode.languages.registerSignatureHelpProvider('gsx',{provideSignatureHelp(document,position,token){return providerDocument(document,position,token,'textDocument/signatureHelp',result=>{
      if(!result||!Array.isArray(result.signatures)||result.signatures.length===0)return undefined;
      const help=new vscode.SignatureHelp();
      help.signatures=result.signatures.filter(item=>item&&typeof item.label==='string').map(item=>{
        const signature=new vscode.SignatureInformation(item.label);
        signature.parameters=(Array.isArray(item.parameters)?item.parameters:[]).filter(parameter=>typeof parameter?.label==='string'||(Array.isArray(parameter?.label)&&parameter.label.length===2&&parameter.label.every(Number.isInteger)&&parameter.label[0]>=0&&parameter.label[1]>=parameter.label[0]&&parameter.label[1]<=item.label.length)).map(parameter=>new vscode.ParameterInformation(parameter.label));
        if(Number.isInteger(item.activeParameter)&&item.activeParameter>=0&&item.activeParameter<signature.parameters.length)signature.activeParameter=item.activeParameter;
        return signature;
      });
      if(help.signatures.length===0)return undefined;
      help.activeSignature=Number.isInteger(result.activeSignature)&&result.activeSignature>=0&&result.activeSignature<help.signatures.length?result.activeSignature:0;
      const active=help.signatures[help.activeSignature],parameter=active.activeParameter??result.activeParameter;
      help.activeParameter=Number.isInteger(parameter)&&parameter>=0&&parameter<active.parameters.length?parameter:0;
      return help;
    });}},'(',','),
    vscode.languages.registerHoverProvider('gsx',{provideHover(document,position,token){return providerDocument(document,position,token,'textDocument/hover',result=>{if(!result||!result.contents||result.contents.kind!=='markdown'||typeof result.contents.value!=='string')return undefined;const markdown=new vscode.MarkdownString(result.contents.value);markdown.isTrusted=false;return new vscode.Hover(markdown);});}}),
    vscode.languages.registerDefinitionProvider('gsx',{provideDefinition(document,position,token){return providerDocument(document,position,token,'textDocument/definition',result=>{if(!Array.isArray(result))return undefined;return result.filter(item=>item&&typeof item.uri==='string'&&item.range).map(item=>new vscode.Location(vscode.Uri.parse(item.uri),new vscode.Range(item.range.start.line,item.range.start.character,item.range.end.line,item.range.end.character)));});}}),
    vscode.languages.registerReferenceProvider('gsx',{provideReferences(document,position,referenceContext,token){
      const context={includeDeclaration:Boolean(referenceContext&&referenceContext.includeDeclaration)};
      return request('textDocument/references',{textDocument:{uri:document.uri.toString()},position:{line:position.line,character:position.character},context},document,token).then(result=>{
        if(!Array.isArray(result))return undefined;
        return result.filter(item=>item&&typeof item.uri==='string'&&item.range&&item.range.start&&item.range.end).map(item=>new vscode.Location(vscode.Uri.parse(item.uri),new vscode.Range(item.range.start.line,item.range.start.character,item.range.end.line,item.range.end.character)));
      }).catch(()=>undefined);
    }}),
    vscode.languages.registerDocumentSymbolProvider('gsx',{provideDocumentSymbols(document,token){return providerDocument(document,undefined,token,'textDocument/documentSymbol',result=>{
      if(!Array.isArray(result))return undefined;
      const kinds={10:vscode.SymbolKind.Enum,12:vscode.SymbolKind.Function,22:vscode.SymbolKind.EnumMember,23:vscode.SymbolKind.Struct,8:vscode.SymbolKind.Field,13:vscode.SymbolKind.Variable,14:vscode.SymbolKind.Constant};
      return result.filter(item=>item&&typeof item.name==='string'&&kinds[item.kind]!==undefined&&item.location?.uri===document.uri.toString()&&item.location.range).map(item=>{
        const p=item.location.range,location=new vscode.Location(vscode.Uri.parse(item.location.uri),new vscode.Range(p.start.line,p.start.character,p.end.line,p.end.character));
        return new vscode.SymbolInformation(item.name,kinds[item.kind],typeof item.containerName==='string'?item.containerName:'',location);
      });
    });}})
  );
  start();
}
module.exports={Connection,compilerCommand,activateLanguageServer};
