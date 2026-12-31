'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs');const path=require('node:path');
const {EventEmitter}=require('node:events');
const {Connection,activateLanguageServer,compilerCommand}=require('./lsp.cjs');
const root=path.resolve(__dirname,'../..');
require('node:child_process').execFileSync(path.join(root,'scripts/gsxc'),['--help'],{stdio:'ignore'});
const out=path.join(root,'build/ssg-lsp/editor');fs.mkdirSync(out,{recursive:true});
const wait=async check=>{const end=Date.now()+10000;while(!check()){assert(Date.now()<end,'editor LSP timeout');await new Promise(resolve=>setTimeout(resolve,15));}};
(async()=>{
 const events=new EventEmitter(),seen=new Map(),logs=[],providers={},checks=[];fs.mkdirSync(path.join(out,'helpers'),{recursive:true});fs.copyFileSync(path.join(root,'examples/tooling/lsp/helpers/helpers.goose'),path.join(out,'helpers','helpers.goose'));let text='fn App() { return <Missing />; }';const file=path.join(out,'App.gsx');
 const uri={scheme:'file',fsPath:file,toString:()=>new URL('file://'+file).toString()};
 const doc={uri,languageId:'gsx',version:1,isClosed:false,getText:()=>text};
 const subscribe=name=>callback=>{events.on(name,callback);return{dispose:()=>events.off(name,callback)};};
 const disposable=()=>({dispose(){}});const vscode={workspace:{isTrusted:true,workspaceFolders:[{uri:{fsPath:root,toString:()=>new URL('file://'+root).toString()}}],textDocuments:[doc],getConfiguration:()=>({get:(name,fallback)=>name==='languageServer.path'?path.join(root,'build/gsxc'):fallback}),onDidOpenTextDocument:subscribe('open'),onDidChangeTextDocument:subscribe('change'),onDidCloseTextDocument:subscribe('close'),onDidGrantWorkspaceTrust:subscribe('trust')},window:{createOutputChannel:()=>({append:x=>logs.push(x),appendLine:x=>logs.push(x),dispose(){}})},languages:{createDiagnosticCollection:()=>({set:(uri,value)=>seen.set(uri.toString(),value),delete:uri=>seen.delete(uri.toString()),clear:()=>seen.clear(),dispose(){}}),registerCompletionItemProvider:(selector,provider,...triggers)=>{providers.completion=provider;assert.deepEqual(triggers,['<','/',' ','.',':']);return disposable();},registerSignatureHelpProvider:(selector,provider,...triggers)=>{providers.signature=provider;assert.deepEqual(triggers,['(', ',']);return disposable();},registerOnTypeFormattingEditProvider:(selector,provider,trigger)=>{providers.onType=provider;assert.equal(trigger,'>');return disposable();},registerHoverProvider:(selector,provider)=>{providers.hover=provider;return disposable();},registerDefinitionProvider:(selector,provider)=>{providers.definition=provider;return disposable();},registerReferenceProvider:(selector,provider)=>{providers.references=provider;return disposable();},registerDocumentSymbolProvider:(selector,provider)=>{providers.symbols=provider;return disposable();}},Uri:{parse(value){return{toString:()=>value,fsPath:new URL(value).pathname};}},SymbolKind:{Function:11,Struct:22,Field:7,Variable:12,Constant:13},SymbolInformation:class{constructor(name,kind,containerName,location){Object.assign(this,{name,kind,containerName,location});}},CompletionItemKind:{Enum:12,EnumMember:19,Class:6,Field:5,Function:3,Keyword:14,Property:10,Struct:22},SignatureHelp:class{constructor(){this.signatures=[];this.activeSignature=0;this.activeParameter=0;}},SignatureInformation:class{constructor(label){this.label=label;this.parameters=[];}},ParameterInformation:class{constructor(label){this.label=label;}},InsertTextFormat:{Snippet:2},CompletionItem:class{constructor(label,kind){this.label=label;this.kind=kind;}},CompletionList:class{constructor(items,isIncomplete){this.items=items;this.isIncomplete=isIncomplete;}},MarkdownString:class{constructor(value){this.value=value;this.isTrusted=true;}},Hover:class{constructor(contents){this.contents=contents;}},Location:class{constructor(uri,range){this.uri=uri;this.range=range;}},TextEdit:class{constructor(range,newText){this.range=range;this.newText=newText;}},DiagnosticSeverity:{Error:0},Range:class{constructor(...args){this.args=args;}},Diagnostic:class{constructor(range,message,severity){Object.assign(this,{range,message,severity});}}};
 vscode.SymbolKind.Enum=9;vscode.SymbolKind.EnumMember=21;
 const context={subscriptions:[]};activateLanguageServer(vscode,context);
 try{
  await wait(()=>seen.get(uri.toString())?.length===1);assert.equal(seen.get(uri.toString())[0].code,'GSX001');
  const token=()=>{let listener;return{isCancellationRequested:false,onCancellationRequested(callback){listener=callback;return disposable();},cancel(){this.isCancellationRequested=true;listener?.();}};};
  text='fn App() { return <p>Fixed</p>; }';doc.version=2;events.emit('change',{document:doc});await wait(()=>seen.get(uri.toString())?.length===0);
  const completion=await providers.completion.provideCompletionItems(doc,{line:0,character:text.indexOf('<p')+2},token());assert(completion.items.some(item=>item.label==='p')&&!completion.isIncomplete);const tagCompletion=completion.items.find(item=>item.label==='p');assert.equal(tagCompletion.kind,14);assert(tagCompletion.range instanceof vscode.Range);assert.deepEqual(tagCompletion.range.args,[0,19,0,20]);assert.equal(tagCompletion.insertText,'p');
  const hover=await providers.hover.provideHover(doc,{line:0,character:4},token());assert(hover instanceof vscode.Hover);assert.equal(hover.contents.value,'**App**');assert.equal(hover.contents.isTrusted,false);
  const definition=await providers.definition.provideDefinition(doc,{line:0,character:4},token());assert(definition[0] instanceof vscode.Location);assert.equal(definition[0].uri.toString(),uri.toString());assert.deepEqual(definition[0].range.args,[0,3,0,6]);
  assert.equal(typeof providers.references.provideReferences,'function');
  const symbols=await providers.symbols.provideDocumentSymbols(doc,token());assert.equal(symbols.length,1);assert(symbols[0] instanceof vscode.SymbolInformation);assert.equal(symbols[0].name,'App');assert.equal(symbols[0].kind,vscode.SymbolKind.Function);assert.deepEqual(symbols[0].location.range.args,[0,3,0,6]);
  const close=await providers.onType.provideOnTypeFormattingEdits(doc,{line:0,character:24},'>',{},token());assert(Array.isArray(close));
  checks.push('native-backed component document symbols map to standard VS Code outline items');
  const cancelled=token();const cancelledRequest=providers.hover.provideHover(doc,{line:0,character:4},cancelled);cancelled.cancel();assert.equal(await cancelledRequest,undefined);
  checks.push('native-backed completion, hover and definition providers map exact results with cancellation');
  text='fn Card() { return <p>Card</p>; }\nfn App() { return <Card />; }';doc.version=5;events.emit('change',{document:doc});await wait(()=>seen.get(uri.toString())?.length===0);
  const cardOffset=text.split('\n')[1].indexOf('Card');
  const references=await providers.references.provideReferences(doc,{line:1,character:cardOffset},{includeDeclaration:true},token());
  assert(Array.isArray(references)&&references.length===2);assert(references.every(item=>item instanceof vscode.Location));
  assert.deepEqual(references.map(item=>item.range.args),[[0,3,0,7],[1,cardOffset,1,cardOffset+4]]);
  const referencesWithoutDeclaration=await providers.references.provideReferences(doc,{line:1,character:cardOffset},{includeDeclaration:false},token());
  assert.deepEqual(referencesWithoutDeclaration.map(item=>item.range.args),[[1,cardOffset,1,cardOffset+4]]);
  const canceledReferences=token();const canceledReferenceRequest=providers.references.provideReferences(doc,{line:1,character:cardOffset},{includeDeclaration:true},canceledReferences);canceledReferences.cancel();assert.equal(await canceledReferenceRequest,undefined);
  checks.push('native-backed references provider maps declaration and opening-tag locations');
  const protocol=[];const send=Connection.prototype.send;Connection.prototype.send=function(message){protocol.push(message);return send.call(this,message);};
  try{
    const staleReferenceRequest=providers.references.provideReferences(doc,{line:1,character:cardOffset},{includeDeclaration:true},token());
    const requested=protocol.find(message=>message.method==='textDocument/references');assert(requested);
    text='fn App() { return <Missing />; }';doc.version=6;events.emit('change',{document:doc});assert.equal(await staleReferenceRequest,undefined);
    const canceled=protocol.find(message=>message.method==='$/cancelRequest'&&message.params.id===requested.id);
    const changed=protocol.find(message=>message.method==='textDocument/didChange'&&message.params.textDocument.version===6);
    assert(canceled&&changed,'an edit must cancel the pending request before didChange');assert(protocol.indexOf(canceled)<protocol.indexOf(changed));
  }finally{Connection.prototype.send=send;}
  text='fn App() { return <p>Newer</p>; }';doc.version=7;events.emit('change',{document:doc});
  text='import helpers from "./helpers";\nfn App() { let profile = helpers::Profile { count: 1, label: "π" }; return <p>{profile.count}</p>; }';doc.version=8;events.emit('change',{document:doc});await wait(()=>seen.get(uri.toString())?.length===0);const profileLine=text.split('\n')[1];const profileStart=profileLine.indexOf('helpers::')+'helpers::'.length;const profileCompletion=await providers.completion.provideCompletionItems(doc,{line:1,character:profileStart+'Pro'.length},token());const profileItem=profileCompletion.items.find(item=>item.label==='Profile');assert(profileItem);assert.equal(profileItem.kind,vscode.CompletionItemKind.Struct);assert.equal(profileItem.detail,'struct helpers::Profile { count: i64, label: string }');assert(profileItem.range instanceof vscode.Range);assert.deepEqual(profileItem.range.args,[1,profileStart,1,profileStart+'Profile'.length]);assert.equal(profileItem.insertText,'Profile');const fieldCursor=profileLine.indexOf('label')+2;const fieldCompletion=await providers.completion.provideCompletionItems(doc,{line:1,character:fieldCursor},token());const fieldItem=fieldCompletion.items.find(item=>item.label==='label');assert(fieldItem);assert.equal(fieldItem.kind,vscode.CompletionItemKind.Field);assert.equal(fieldItem.detail,'helpers::Profile.label: string');assert.equal(fieldItem.insertText,'label');
  text='import helpers from "./helpers";\nstruct Local { count:i64 }\nfn App() { signal count=1; let label="ready"; let choice=helpers::Mode.cold; let profile=Local { count:helpers::adjust(2,) }; return <p>{count}{label}{profile.count}</p>; }';doc.version=9;events.emit('change',{document:doc});
  const typedLine=text.split('\n')[2],typedSymbols=await providers.symbols.provideDocumentSymbols(doc,token());
  assert.deepEqual(typedSymbols.map(item=>[item.name,item.kind,item.containerName]),[['App',11,''],['count',12,'App'],['label',13,'App'],['choice',13,'App'],['profile',13,'App'],['Local',22,''],['count',7,'Local']]);
  const hints=await providers.signature.provideSignatureHelp(doc,{line:2,character:typedLine.indexOf('adjust(2')+'adjust(2'.length},token());
  assert(hints instanceof vscode.SignatureHelp);assert.equal(hints.signatures[0].label,'helpers::adjust(i64) -> i64');assert.equal(hints.activeSignature,0);assert.equal(hints.activeParameter,0);assert.equal(hints.signatures[0].activeParameter,0);
  const span=hints.signatures[0].parameters[0].label;assert.equal(hints.signatures[0].label.slice(...span),'i64');
  const variants=await providers.completion.provideCompletionItems(doc,{line:2,character:typedLine.indexOf('Mode.co')+'Mode.co'.length},token());assert.equal(variants.items.find(item=>item.label==='cold').kind,vscode.CompletionItemKind.EnumMember);
  const enumStart=typedLine.indexOf('helpers::Mode')+'helpers::'.length;const enumCompletion=await providers.completion.provideCompletionItems(doc,{line:2,character:enumStart+2},token());const enumItem=enumCompletion.items.find(item=>item.label==='Mode');assert(enumItem);assert.equal(enumItem.kind,vscode.CompletionItemKind.Enum);assert.equal(enumItem.detail,'enum helpers::Mode');assert.deepEqual(enumItem.range.args,[2,enumStart,2,enumStart+'Mode'.length]);
  checks.push('native signature hints, enum kinds and scoped signal/let/record outlines map through the thin adapter');
  await new Promise(resolve=>setTimeout(resolve,200));assert.equal(seen.get(uri.toString()).length,0);
  const closeProtocol=[];const closeSend=Connection.prototype.send;Connection.prototype.send=function(message){closeProtocol.push(message);return closeSend.call(this,message);};
  try{
    const closeLine=text.split('\n').findIndex(line=>line.startsWith('fn App'));
    const pendingClose=providers.hover.provideHover(doc,{line:closeLine,character:4},token());
    const requested=closeProtocol.find(message=>message.method==='textDocument/hover');assert(requested);
    doc.isClosed=true;events.emit('close',doc);assert.equal(await pendingClose,undefined);
    const closeCancel=closeProtocol.find(message=>message.method==='$/cancelRequest'&&message.params.id===requested.id);
    const didClose=closeProtocol.find(message=>message.method==='textDocument/didClose');
    assert(closeCancel&&didClose,'closing an opened GSX document cancels pending work before didClose');assert(closeProtocol.indexOf(closeCancel)<closeProtocol.indexOf(didClose));
  }finally{Connection.prototype.send=closeSend;}
  assert(!seen.has(uri.toString()));
 }finally{context.subscriptions.forEach(item=>item.dispose());}
 text='enum Mode { cold, warm }\nasync fn App(id:i64) -> i64 { let mode=Mode.cold; return id; }';doc.version=10;doc.isClosed=false;
 vscode.workspace.getConfiguration=()=>({get:(name,fallback)=>name==='languageServer.path'?path.join(root,'build/gsxc'):name==='languageServer.arguments'?['--async','--support',path.join(root,'examples/async/capabilities.goose')]:fallback});
 const enumToken=()=>({isCancellationRequested:false,onCancellationRequested(){return disposable();}});
 const enumContext={subscriptions:[]};seen.delete(uri.toString());activateLanguageServer(vscode,enumContext);
 try{
  await wait(()=>seen.get(uri.toString())?.length===0);
  const enumSymbols=await providers.symbols.provideDocumentSymbols(doc,enumToken());
  assert.deepEqual(enumSymbols.map(item=>[item.name,item.kind,item.containerName]),[['App',vscode.SymbolKind.Function,''],['id',vscode.SymbolKind.Variable,'App'],['mode',vscode.SymbolKind.Constant,'App'],['Mode',vscode.SymbolKind.Enum,''],['cold',vscode.SymbolKind.EnumMember,'Mode'],['warm',vscode.SymbolKind.EnumMember,'Mode']]);
  checks.push('native async enum/member outlines map to standard VS Code kinds and containers');
 }finally{enumContext.subscriptions.forEach(item=>item.dispose());}
 const marker=path.join(out,'untrusted-started');fs.rmSync(marker,{force:true});const bad=path.join(out,'should-not-start');fs.writeFileSync(bad,'#!/bin/sh\ntouch "'+marker+'"\n',{mode:0o755});
 vscode.workspace.isTrusted=false;vscode.workspace.getConfiguration=()=>({get:(name,fallback)=>name==='languageServer.path'?bad:fallback});const untrusted={subscriptions:[]};activateLanguageServer(vscode,untrusted);await new Promise(resolve=>setTimeout(resolve,100));assert(!fs.existsSync(marker));untrusted.subscriptions.forEach(item=>item.dispose());
 assert.deepEqual(compilerCommand(root,''),{command:path.join(root,'scripts/gsxc'),args:['--lsp']});
 assert.deepEqual(compilerCommand(root,'${workspaceFolder}/.pixi/gandr/bin/gandr'),{command:path.join(root,'.pixi/gandr/bin/gandr'),args:['lsp']});
 assert.deepEqual(compilerCommand(root,'',["--async-view","--functions","${workspaceFolder}/Functions.gsx","--support","${workspaceFolder}/capabilities.goose"]),{command:path.join(root,'scripts/gsxc'),args:['--lsp','--async-view','--functions',path.join(root,'Functions.gsx'),'--support',path.join(root,'capabilities.goose')]});
 assert.throws(()=>compilerCommand(root,'',['--unknown']),/unsupported language-server profile argument/);
 assert.throws(()=>compilerCommand(root,'',['--functions']),/requires one value/);
 console.log('PASS thin editor LSP: diagnostics, providers, enum outlines, cancellation, repair, stale response, close and workspace trust');
})().catch(error=>{console.error(error);process.exitCode=1;});
