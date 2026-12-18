// The concurrent JavaScript version: both independent requests start together.
export async function loadPair(id, fetchNumber) {
  const [first, second] = await Promise.all([
    fetchNumber(id),
    fetchNumber(id + 1),
  ]);
  return (first + second) * 2;
}
