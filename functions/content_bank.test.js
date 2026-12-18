import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { evaluateAnswer } from './answer_evaluator.js';
import { selectQuestionIds } from './question_selection.js';
import { expandedQuestions, lessons } from '../tool/tymm_questions.mjs';

const source = readFileSync(new URL('../MATEMATIK_MACERA_EVRENI_ANA_PROJE_DOKUMANI.md', import.meta.url), 'utf8');
const block = source.match(/## Ek A\.[\s\S]*?```jsonl\n([\s\S]*?)\n```/);
assert(block);
const questions = block[1].split('\n').filter(Boolean).map((line) => JSON.parse(line));

function canonical(type, answer) {
  switch (type) {
    case 'multipleChoice': case 'visualChoice': return { optionId: answer.optionId };
    case 'trueFalse': return { value: answer.value };
    case 'ordering': return { orderedItemIds: answer.orderedItemIds };
    case 'matching': return { pairs: answer.pairs };
    case 'numericInput': return { value: answer.value };
    case 'fillBlank': return { valuesByBlank: Object.fromEntries(Object.entries(answer.acceptedValuesByBlank).map(([id, values]) => [id, values[0]])) };
    case 'dragDrop': return { placements: answer.placements };
    case 'multiSelect': return { optionIds: answer.optionIds };
    case 'hotspot': return { regionIds: answer.regionIds };
    default: throw new Error(`Unsupported type: ${type}`);
  }
}

test('All legacy and TYMM answers are accepted by the real server evaluator', () => {
  assert.equal(questions.length, 500);
  for (const question of [...questions, ...expandedQuestions()]) {
    assert.equal(evaluateAnswer(question.type, canonical(question.type, question.answer), question.answer, question.payload),
      true, question.id);
  }
});


test('TYMM expansion covers all documented outputs and all ten formats', () => {
  const expanded = expandedQuestions();
  const outcomes = new Set(lessons.flatMap((lesson) => lesson.outcomes));
  assert.equal(lessons.length, 34);
  assert.equal(outcomes.size, 134);
  assert.equal(expanded.length, 819);
  assert.equal(new Set([...questions, ...expanded].map((question) => question.id)).size, 1319);
  assert.deepEqual(new Set(expanded.map((question) => question.outcomeCode)), outcomes);
  assert.equal(new Set(expanded.map((question) => question.type)).size, 10);
  assert.equal(new Set(lessons.map((lesson) => `${lesson.id.slice(0, 2)}:${lesson.source}`)).size, 33);
});

test('Mixed rounds reach every question in both legacy and expanded lessons', () => {
  const bank = [...questions, ...expandedQuestions()];
  const types = Object.fromEntries(bank.map(({ id, type }) => [id, type]));
  for (const level of Map.groupBy(bank, (question) => question.levelId).values()) {
    const ids = level.map(({ id }) => id);
    const available = new Set();
    for (let attempt = 0; attempt < ids.length; attempt++) {
      const round = selectQuestionIds(ids, types, attempt);
      assert.equal(new Set(round).size, 4);
      assert(new Set(round.map((id) => types[id])).size >= 3);
      round.forEach((id) => available.add(id));
    }
    assert.deepEqual(available, new Set(ids));
  }
});
