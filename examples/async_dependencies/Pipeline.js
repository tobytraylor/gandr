export async function App(id, fetchNumber) {
  const first = fetchNumber(id);
  const sibling = fetchNumber(id + 1);
  const next = first.then(value => fetchNumber(value));
  const [nextValue, siblingValue] = await Promise.all([next, sibling]);
  return nextValue + siblingValue;
}
