export async function App(id, fetchNumber) {
  const unused = fetchNumber(id);
  const used = fetchNumber(id + 1);
  const [, value] = await Promise.all([unused, used]);
  return value;
}
