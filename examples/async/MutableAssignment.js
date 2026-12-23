export async function app(id, fetchNumber) {
  let value = 0;
  value = await fetchNumber(id);
  const snapshot = value;
  let ready = false;
  ready = true;
  const next = await fetchNumber(id + 1);
  value = next;
  return ready ? snapshot + value : 0;
}

export async function loopReplace(id, fetchNumber) {
  let total = 0;
  for (let i = 0; i < 2; i++) {
    let current = 0;
    current = await fetchNumber(id + i + current);
    total = await fetchNumber(id + i + 10) + total;
  }
  return total;
}

export async function boolReplace(id, fetchNumber) {
  let ready = true;
  ready = (await fetchNumber(id)) !== 0;
  return ready ? 1 : 0;
}

export async function plusEquals(id, fetchNumber) {
  let total = 0;
  total += await fetchNumber(id);
  return total;
}
