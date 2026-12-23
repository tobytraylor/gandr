// JavaScript comparison for SavedLoop.gsx. The deferred fetch makes each
// suspension visible; the Goose frame keeps the same loop index across it.
export async function loopBody(id, fetchNumber) {
  for (let i = 0; i < id; i += 1) {
    if (i === 0) continue;
    if (i === 20) break;
    await fetchNumber(id + i);
  }
  return id;
}

export async function rangeBody(id, fetchNumber) {
  for (let i = -2; i < 3; i += 1) {
    await fetchNumber(id + i);
  }
  return id;
}

export async function nestedBody(id, fetchNumber) {
  for (let i = 0; i < 2; i += 1) {
    for (let j = 0; j < 3; j += 1) {
      if (j === 0) continue;
      if (j === 2) break;
      await fetchNumber(id + i * 10 + j);
    }
  }
  return id;
}

export async function plainCount(id, fetchNumber) {
  for (let i = 0; i < id; i += 1) await fetchNumber(id + i);
  return id;
}

export async function accumulate(id, fetchNumber) {
  let total = 0;
  for (let i = 0; i < id; i += 1) {
    const value = await fetchNumber(id + i);
    total += value;
  }
  return total;
}

export async function accumulatorSnapshot(id, fetchNumber) {
  let total = 0;
  const saved = total;
  let other = 1;
  const value = await fetchNumber(id);
  total += value;
  other += value;
  return saved + total + other;
}

export async function returnFromLoop(id, fetchNumber) {
  for (let i = 0; i < 3; i++) {
    const value = await fetchNumber(id + i);
    if (i === 1) return value;
  }
  return id;
}

export async function returnFromEmptyLoop(id, fetchNumber) {
  for (let i = 0; i < 0; i++) if (i === 0) return i;
  return id;
}

export async function returnWithUnusedWork(id, fetchNumber) {
  const owned = [];
  try {
    for (let i = 0; i < 3; i++) {
      const pending = fetchNumber(id + i);
      owned.push(pending);
      if (i === 1) return id;
      await pending;
    }
    return id;
  } finally {
    // JavaScript needs this explicit join to model Gandr's owned-work rule.
    await Promise.all(owned);
  }
}

export async function unconditionalLoopReturn(id) {
  for (let i = 0; i < 2; i++) return id;
  return -1;
}

export async function nestedLoopReturn(id, fetchNumber) {
  for (let i = 0; i < 2; i++) {
    for (let j = 0; j < 2; j++) {
      const value = await fetchNumber(id + i * 10 + j);
      if (j === 1) return value;
    }
  }
  return -1;
}
