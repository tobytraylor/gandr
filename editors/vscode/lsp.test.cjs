'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs');const path=require('node:path');
const {EventEmitter}=require('node:events');
const {activateLanguageServer,compilerCommand}=require('./lsp.cjs');
const root=path.resolve(__dirname,'../..');
require('node:child_process').execFileSync(path.join(root,'scripts/gsxc'),['--help'],{stdio:'ignore'});
const out=path.join(root,'build/ssg-lsp/editor');fs.mkdirSync(out,{recursive:true});
const wait=async check=>{const end=Date.now()+10000;while(!check()){assert(Date.now()<end,'editor LSP timeout');await new Promise(resolve=>setTimeout(resolve,15));}};
(async()=>{
 const events=new EventEmitter(),seen=new Map(),logs=[],providers={},checks=[];let text='fn App() { return <Missing />; }';const file=path.join(out,'App.gsx');
 const uri={scheme:'file',fsPath:file,toString:()=>new URL('file://'+file).toString()};
 const doc={uri,languageId:'gsx',version:1,isClosed:false,getText:()=>text};
 const subscribe=name=>callback=>{events.on(name,callback);return{dispose:()=>events.off(name,callback)};};
 const disposable=()=>({dispose(){}});const vscode={workspace:{isTrusted:true,workspaceFolders:[{uri:{fsPath:root,toString:()=>new URL('file://'+root).toString()}}],textDocuments:[doc],getConfiguration:()=>({get:(name,fallback)=>name==='languageServer.path'?path.join(root,'build/gsxc'):fallback}),onDidOpenTextDocument:subscribe('open'),onDidChangeTextDocument:subscribe('change'),onDidCloseTextDocument:subscribe('close'),onDidGrantWorkspaceTrust:subscribe('trust')},window:{createOutputChannel:()=>({append:x=>logs.push(x),appendLine:x=>logs.push(x),dispose(){}})},languages:{createDiagnosticCollection:()=>({set:(uri,value)=>seen.set(uri.toString(),value),delete:uri=>seen.delete(uri.toString()),clear:()=>seen.clear(),dispose(){}}),registerCompletionItemProvider:(selector,provider,trigger)=>{providers.completion=provider;assert.equal(trigger,'<');return disposable();},registerHoverProvider:(selector,provider)=>{providers.hover=provider;return disposable();},registerDefinitionProvider:(selector,provider)=>{providers.definition=provider;return disposable();},registerDocumentSymbolProvider:(selector,provider)=>{providers.symbols=provider;return disposable();}},Uri:{parse(value){return{toString:()=>value,fsPath:new URL(value).pathname};}},SymbolKind:{Function:11},SymbolInformation:class{constructor(name,kind,containerName,location){Object.assign(this,{name,kind,containerName,location});}},CompletionItemKind:{Class:6},CompletionItem:class{constructor(label,kind){this.label=label;this.kind=kind;}},CompletionList:class{constructor(items,isIncomplete){this.items=items;this.isIncomplete=isIncomplete;}},MarkdownString:class{constructor(value){this.value=value;this.isTrusted=true;}},Hover:class{constructor(contents){this.contents=contents;}},Location:class{constructor(uri,range){this.uri=uri;this.range=range;}},DiagnosticSeverity:{Error:0},Range:class{constructor(...args){this.args=args;}},Diagnostic:class{constructor(range,message,severity){Object.assign(this,{range,message,severity});}}};
 const context={subscriptions:[]};activateLanguageServer(vscode,context);
 try{
  await wait(()=>seen.get(uri.toString())?.length===1);assert.equal(seen.get(uri.toString())[0].code,'GSX001');
  const token=()=>{let listener;return{isCancellationRequested:false,onCancellationRequested(callback){listener=callback;return disposable();},cancel(){this.isCancellationRequested=true;listener?.();}};};
  text='fn App() { return <p>Fixed</p>; }';doc.version=2;events.emit('change',{document:doc});await wait(()=>seen.get(uri.toString())?.length===0);
  const completion=await providers.completion.provideCompletionItems(doc,{line:0,character:0},token());assert(completion.items.some(item=>item.label==='App')&&!completion.isIncomplete);assert.equal(completion.items.find(item=>item.label==='App').kind,6);
  const hover=await providers.hover.provideHover(doc,{line:0,character:4},token());assert(hover instanceof vscode.Hover);assert.equal(hover.contents.value,'**App**');assert.equal(hover.contents.isTrusted,false);
  const definition=await providers.definition.provideDefinition(doc,{line:0,character:4},token());assert(definition[0] instanceof vscode.Location);assert.equal(definition[0].uri.toString(),uri.toString());assert.deepEqual(definition[0].range.args,[0,3,0,6]);
  const symbols=await providers.symbols.provideDocumentSymbols(doc,token());assert.equal(symbols.length,1);assert(symbols[0] instanceof vscode.SymbolInformation);assert.equal(symbols[0].name,'App');assert.equal(symbols[0].kind,vscode.SymbolKind.Function);assert.deepEqual(symbols[0].location.range.args,[0,3,0,6]);
  checks.push('native-backed component document symbols map to standard VS Code outline items');
  const cancelled=token();const cancelledRequest=providers.hover.provideHover(doc,{line:0,character:4},cancelled);cancelled.cancel();assert.equal(await cancelledRequest,undefined);
  checks.push('native-backed completion, hover and definition providers map exact results with cancellation');
  text='fn App() { return <Missing />; }';doc.version=3;events.emit('change',{document:doc});text='fn App() { return <p>Newer</p>; }';doc.version=4;events.emit('change',{document:doc});
  await new Promise(resolve=>setTimeout(resolve,200));assert.equal(seen.get(uri.toString()).length,0);
  doc.isClosed=true;events.emit('close',doc);assert(!seen.has(uri.toString()));
 }finally{context.subscriptions.forEach(item=>item.dispose());}
 const marker=path.join(out,'untrusted-started');fs.rmSync(marker,{force:true});const bad=path.join(out,'should-not-start');fs.writeFileSync(bad,'#!/bin/sh\ntouch "'+marker+'"\n',{mode:0o755});
 vscode.workspace.isTrusted=false;vscode.workspace.getConfiguration=()=>({get:(name,fallback)=>name==='languageServer.path'?bad:fallback});const untrusted={subscriptions:[]};activateLanguageServer(vscode,untrusted);await new Promise(resolve=>setTimeout(resolve,100));assert(!fs.existsSync(marker));untrusted.subscriptions.forEach(item=>item.dispose());
 assert.deepEqual(compilerCommand(root,''),{command:path.join(root,'scripts/gsxc'),args:['--lsp']});
 console.log('7 thin editor LSP checks passed: diagnostics, provider mapping, cancellation, repair, stale response, close and workspace trust');
})().catch(error=>{console.error(error);process.exitCode=1;});
