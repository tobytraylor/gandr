// JavaScript comparison for VarInitializer.gsx.
export async function App(id, fetchNumber) {
  let value = await fetchNumber(id);
  const saved = value;
  const other = await fetchNumber(id + 1);
  value += other;
  return saved + value;
}
