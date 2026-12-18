// Development-only logical state transfer for the bounded B120 profile.
// This never copies a Wasm memory image. The caller creates and validates a
// fresh candidate root, then this helper transfers only compatible scalar
// source values before the candidate publishes its first coherent flush.
export async function replaceScalarRoot(current, previousDescriptor, descriptor, createCandidate) {
  if (![previousDescriptor, descriptor].every(value => value?.format === 1 && value.profile === 'dev-state-scalar-v1')) {
    throw new Error('Unsupported development state descriptor');
  }
  if (typeof previousDescriptor.root !== 'string' || previousDescriptor.root !== descriptor.root) throw new Error('Replacement root identity changed');
  if (!current?.accepted || typeof current.exports?.read !== 'function') {
    throw new Error('Current root is not a resumable Wasm root');
  }
  const candidate = await createCandidate();
  if (!candidate?.accepted || typeof candidate.exports?.dev_seed !== 'function') {
    candidate?.dispose?.();
    throw new Error('Replacement candidate does not support the scalar dev ABI');
  }
  try {
    // Compile/fetch/validate first. Only now snapshot the live root, so user
    // writes made while the candidate was loading are not lost.
    current.exports.flush?.();
    const oldSources = Array.isArray(previousDescriptor.sources) ? previousDescriptor.sources : [];
    const sources = Array.isArray(descriptor.sources) ? descriptor.sources : [];
    const values = sources.flatMap(source => {
      if (!Number.isInteger(source.id) || source.id < 0 || typeof source.name !== 'string' || !['i64', 'bool'].includes(source.type)) {
        throw new Error('Development replacement contains an unsupported source');
      }
      const old = oldSources.find(candidate => candidate.name === source.name && candidate.type === source.type);
      if (!old) return [];
      const value = current.exports.read(old.id);
      if (typeof value !== 'bigint') throw new Error('Development source is not an i64 value');
      return [{ id: source.id, value }];
    });
    for (const source of values) {
      if (!candidate.exports.dev_seed(source.id, source.value)) {
        throw new Error(`Replacement rejected source ${source.id}`);
      }
    }
    candidate.exports.flush?.();
    candidate.bind?.();
  } catch (error) {
    candidate.dispose?.();
    throw error;
  }
  return candidate;
}

// The native dev host serves a complete candidate document after an explicit
// rebuild/restart. Keep the current DOM until the candidate has resumed,
// accepted all compatible values, and flushed its derived state.
export async function replaceFromDocument(current, previousDescriptor, responseText, { fetcher = globalThis.fetch, dom = globalThis.document } = {}) {
  const parser = new (dom.defaultView?.DOMParser ?? globalThis.DOMParser)();
  const candidateDocument = parser.parseFromString(responseText, 'text/html');
  const stateScript = candidateDocument.getElementById('solid-state');
  if (!stateScript) throw new Error('Replacement document has no generated state');
  const encoded = atob(stateScript.textContent.trim());
  const image = Uint8Array.from(encoded, c => c.charCodeAt(0));
  const descriptorScript = candidateDocument.getElementById('solid-dev-state');
  if (!descriptorScript) throw new Error('Replacement document has no development descriptor');
  const descriptor = JSON.parse(descriptorScript.textContent);
  const { createSolid } = await import('./application-bridge.js');
  const newRoot = candidateDocument.querySelector('#solid-view');
  if (!newRoot) throw new Error('Replacement document has no generated root');
  const oldRoot = dom.querySelector('#solid-view');
  if (!oldRoot) throw new Error('Current document has no generated root');
  const uncachedFetch = (url, options) => fetcher(url, { ...options, cache: 'no-store' });
  const next = await replaceScalarRoot(current, previousDescriptor, descriptor,
    () => createSolid(stateScript.dataset.wasm || '/app.wasm', image, { document: dom, mountRoot: newRoot, fetch: uncachedFetch }));
  if (!oldRoot.isConnected) { next.dispose?.(); throw new Error('Current root changed while replacement was loading'); }
  oldRoot.replaceWith(newRoot);
  current.dispose?.();
  return { app: next, descriptor };
}

const script = globalThis.document?.querySelector('script[data-gandr-dev-revision]');
if (script) {
  let revision = script.dataset.gandrDevRevision;
  const poll = async () => {
    try {
      const response = await fetch('/__gandr_dev/app-revision', { cache: 'no-store' });
      if (!response.ok) throw new Error('Development revision unavailable');
      const nextRevision = (await response.text()).trim();
      if (nextRevision && nextRevision !== revision && globalThis.gooseSolid) {
        const oldDescriptor = JSON.parse(globalThis.document.getElementById('solid-dev-state')?.textContent || '{}');
        const candidateResponse = await fetch(`/?gandr-revision=${encodeURIComponent(nextRevision)}`, { cache: 'no-store' });
        if (!candidateResponse.ok) throw new Error('Development replacement unavailable');
        const html = await candidateResponse.text();
        const result = await replaceFromDocument(globalThis.gooseSolid, oldDescriptor, html);
        globalThis.gooseSolid = result.app; revision = nextRevision;
        globalThis.document.getElementById('solid-dev-state').textContent = JSON.stringify(result.descriptor);
        script.dataset.gandrDevRevision = revision;
        delete globalThis.gandrDevReloadError;
      }
    } catch (error) { globalThis.gandrDevReloadError = String(error); }
    globalThis.setTimeout(poll, 500);
  };
  globalThis.setTimeout(poll, 500);
}
