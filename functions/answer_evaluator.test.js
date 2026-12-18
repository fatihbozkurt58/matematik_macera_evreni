import test from 'node:test';
import assert from 'node:assert/strict';
import { evaluateAnswer } from './answer_evaluator.js';

const cases = [
  ['multipleChoice', { optionId: 'a' }, { optionId: 'a' }, { options: [{ id: 'a' }, { id: 'b' }] }],
  ['visualChoice', { optionId: 'a' }, { optionId: 'a' }, { options: [{ id: 'a' }, { id: 'b' }] }],
  ['trueFalse', { value: false }, { value: false }, {}],
  ['ordering', { orderedItemIds: ['b', 'a'] }, { orderedItemIds: ['b', 'a'] }, {}],
  ['matching', { pairs: [{ leftId: 'l2', rightId: 'r2' }, { leftId: 'l1', rightId: 'r1' }] }, { pairs: [{ leftId: 'l1', rightId: 'r1' }, { leftId: 'l2', rightId: 'r2' }] }, {}],
  ['numericInput', { value: 4 }, { value: 4, tolerance: 0 }, { min: 0, max: 10 }],
  ['fillBlank', { valuesByBlank: { b1: ' Dört ' } }, { acceptedValuesByBlank: { b1: ['dört'] } }, {}],
  ['dragDrop', { placements: [{ itemId: 'i2', targetId: 't2' }, { itemId: 'i1', targetId: 't1' }] }, { placements: [{ itemId: 'i1', targetId: 't1' }, { itemId: 'i2', targetId: 't2' }] }, {}],
  ['multiSelect', { optionIds: ['b', 'a'] }, { optionIds: ['a', 'b'] }, {}],
  ['hotspot', { regionIds: ['r2', 'r1'] }, { regionIds: ['r1', 'r2'] }, {}],
];
for (const [type, submitted, answer, payload] of cases) {
  test(`${type} accepts correct and rejects malformed response`, () => {
    assert.equal(evaluateAnswer(type, submitted, answer, payload), true);
    assert.equal(evaluateAnswer(type, {}, answer, payload), false);
  });
}
test('Duplicate selection cannot satisfy a set answer', () => {
  assert.equal(evaluateAnswer('multiSelect', { optionIds: ['a', 'a'] }, { optionIds: ['a', 'b'] }, {}), false);
});
