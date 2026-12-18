export async function App(id, fetchNumber) {
  const first = await fetchNumber(id);
  const second = fetchNumber(id + 1);
  return first + await second;
}
