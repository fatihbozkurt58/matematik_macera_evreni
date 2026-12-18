const sameSet = (actual, expected) => Array.isArray(actual) && actual.length === expected.length
  && new Set(actual).size === actual.length && actual.every((item) => expected.includes(item));
const samePairs = (actual, expected, leftKey, rightKey) => Array.isArray(actual)
  && actual.length === expected.length
  && actual.every((pair) => pair && typeof pair === 'object' && !Array.isArray(pair))
  && new Set(actual.map((pair) => pair[leftKey])).size === actual.length
  && actual.every((pair) => expected.some((wanted) => wanted[leftKey] === pair[leftKey] && wanted[rightKey] === pair[rightKey]));

export function evaluateAnswer(type, submitted, answer, payload) {
  if (!submitted || typeof submitted !== 'object' || Array.isArray(submitted)) return false;
  switch (type) {
    case 'multipleChoice':
    case 'visualChoice':
      return typeof submitted.optionId === 'string' && submitted.optionId === answer.optionId
        && payload.options.some((option) => option.id === submitted.optionId);
    case 'trueFalse':
      return typeof submitted.value === 'boolean' && submitted.value === answer.value;
    case 'ordering':
      return Array.isArray(submitted.orderedItemIds)
        && submitted.orderedItemIds.length === answer.orderedItemIds.length
        && submitted.orderedItemIds.every((id, index) => id === answer.orderedItemIds[index]);
    case 'matching':
      return samePairs(submitted.pairs, answer.pairs, 'leftId', 'rightId');
    case 'numericInput':
      return typeof submitted.value === 'number' && Number.isFinite(submitted.value)
        && submitted.value >= payload.min && submitted.value <= payload.max
        && Math.abs(submitted.value - answer.value) <= answer.tolerance;
    case 'fillBlank': {
      const values = submitted.valuesByBlank;
      if (!values || typeof values !== 'object' || Array.isArray(values)) return false;
      const ids = Object.keys(answer.acceptedValuesByBlank);
      return Object.keys(values).length === ids.length && ids.every((id) =>
        typeof values[id] === 'string' && answer.acceptedValuesByBlank[id]
          .some((expected) => values[id].trim().toLocaleLowerCase('tr') === expected.trim().toLocaleLowerCase('tr')));
    }
    case 'dragDrop':
      return samePairs(submitted.placements, answer.placements, 'itemId', 'targetId');
    case 'multiSelect':
      return sameSet(submitted.optionIds, answer.optionIds);
    case 'hotspot':
      return sameSet(submitted.regionIds, answer.regionIds);
    default:
      return false;
  }
}
