function greatestCommonDivisor(left, right) {
  return right === 0 ? left : greatestCommonDivisor(right, left % right);
}

/** Walk the full bank over time and keep at least three formats in each round. */
export function selectQuestionIds(ids, typesById, attempt) {
  const stride = [4, 5, 3, 7, 1].find((value) => greatestCommonDivisor(value, ids.length) === 1);
  const offset = (attempt * stride) % ids.length;
  const ordered = [...ids.slice(offset), ...ids.slice(0, offset)];
  const selected = new Set();
  const types = new Set();
  for (const id of ordered) {
    const type = typesById[id];
    if (typeof type !== 'string') return [];
    if (types.has(type)) continue;
    selected.add(id);
    types.add(type);
    if (types.size === 3) break;
  }
  if (types.size < 3) return [];
  selected.add(ordered.find((id) => !selected.has(id)));
  return ordered.filter((id) => selected.has(id));
}
