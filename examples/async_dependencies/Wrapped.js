function twice(value) {
  return value * 2;
}

export async function App(id, fetchNumber) {
  const a = fetchNumber(id).then(twice);
  const b = fetchNumber(id + 1);
  const [aValue, bValue] = await Promise.all([a, b]);
  return aValue + bValue;
}
