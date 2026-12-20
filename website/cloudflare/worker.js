import entries from '../../build/cloudflare/registry.js';
import { createWasmRouter } from '../../extensions/adapters/cloudflare/runtime.js';

const server = createWasmRouter(entries);
export default {
  async fetch(request) {
    const response = await server.fetch(request);
    const headers = new Headers(response.headers);
    headers.set('X-Gandr-Execution', 'server-wasm');
    return new Response(response.body, { status: response.status, headers });
  },
};
