export async function App(id, fetchNumber) {
  const condition = await fetchNumber(id);
  if (condition > 0) return await fetchNumber(id + 1);
  return await fetchNumber(id + 2);
}
