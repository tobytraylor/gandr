function add(left, right) {
  return left + right;
}

export async function App(id, fetchNumber) {
  const left = fetchNumber(id);
  const right = fetchNumber(id + 1);
  const [a, b] = await Promise.all([left, right]);
  return add(a, b);
}
