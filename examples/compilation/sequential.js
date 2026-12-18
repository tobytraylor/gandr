// A sequential JavaScript version: the second request starts after the first.
export async function loadPair(id, fetchNumber) {
  const first = await fetchNumber(id);
  const second = await fetchNumber(id + 1);
  return (first + second) * 2;
}
