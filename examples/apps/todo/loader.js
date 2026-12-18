import { createCollection } from './collection-bridge.js';
import { createCollectionCapabilities } from './collection-capabilities.js';

const bytes = await fetch('./app.wasm').then(response => {
  if (!response.ok) throw new Error(`Unable to load Todo Wasm (${response.status})`);
  return response.arrayBuffer();
});
globalThis.gandrTodo = await createCollection(await WebAssembly.compile(bytes), document.getElementById('main'), {
  capabilities: createCollectionCapabilities,
});
addEventListener('pagehide', event => { if (!event.persisted) globalThis.gandrTodo.dispose(); });
