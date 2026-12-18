'use strict';
const path=require('node:path');
const {findFormatter,runFormatter}=require('./formatting.cjs');
function activate(context){
  const vscode=require('vscode');
  if(vscode.workspace.getConfiguration('gsx').get('languageServer.enable',true))require('./lsp.cjs').activateLanguageServer(vscode,context);
  context.subscriptions.push(vscode.languages.registerDocumentFormattingEditProvider('gsx',{
    async provideDocumentFormattingEdits(document,options,token){
      if(!vscode.workspace.isTrusted)return [];
      const configuration=vscode.workspace.getConfiguration('gsx',document.uri);
      if(!configuration.get('format.enable',true))return [];
      const input=document.getText(),version=document.version;
      try{
        const folders=(vscode.workspace.workspaceFolders||[]).map(folder=>folder.uri.fsPath);
        const filename=document.uri.scheme==='file'?document.uri.fsPath:path.join(folders[0]||process.cwd(),'untitled.gsx');
        const formatter=findFormatter(filename,folders,configuration.get('formatter.path',''));
        const result=await runFormatter(input,{...formatter,filename,tabSize:options.tabSize,printWidth:configuration.get('format.printWidth',80),insertSpaces:options.insertSpaces,token});
        if(result===null||result===input||token.isCancellationRequested||document.version!==version||document.getText()!==input)return [];
        return [vscode.TextEdit.replace(new vscode.Range(document.positionAt(0),document.positionAt(input.length)),result)];
      }catch(error){if(!token.isCancellationRequested)vscode.window.showErrorMessage(`GSX formatting failed: ${String(error.message).slice(0,2000)}`);return [];}
    },
  }));
}
module.exports={activate};
