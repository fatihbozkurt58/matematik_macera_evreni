import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

export const expandedVersion = '2026.11.1';
export const legacyVersion = '2026.10.2';
export const lessons = JSON.parse(readFileSync(new URL('../curriculum/tymm-lessons.json', import.meta.url), 'utf8'));

const specialActivities = JSON.parse(readFileSync(new URL('../curriculum/tymm-activities.json', import.meta.url), 'utf8'));

const caseLines = readFileSync(new URL('../curriculum/tymm-cases.txt', import.meta.url), 'utf8')
  .split('\n').filter((line) => line && !line.startsWith('#'));
const cases = new Map();
for (const line of caseLines) {
  const [code, ...entries] = line.split('|');
  assert(!cases.has(`MAT.${code}`));
  assert.equal(entries.length, 2, code);
  cases.set(`MAT.${code}`, entries.map((entry) => {
    const [prompt, ...answers] = entry.split('~');
    assert(prompt && answers.every(Boolean) && new Set(answers).size === 3, code);
    return { prompt, answers };
  }));
}

const illustrations = {
  'MAT.1.1.2': [{ kind: 'groups', values: [5, 5] }],
  'MAT.1.1.3': [{ kind: 'flags', values: ['Mavi', 'Sarı', 'Yeşil'] }],
  'MAT.1.2.1': [{ kind: 'groups', values: [3, 4], faded: true }],
  'MAT.1.4.1': [{ kind: 'bars', labels: ['Elma', 'Armut'], values: [4, 2] }],
  'MAT.2.2.4': [{ kind: 'groups', values: [4, 4, 4] }],
  'MAT.2.4.1': [{ kind: 'bars', labels: ['Pazartesi', 'Salı'], values: [3, 5] }],
  'MAT.3.1.9': [{ kind: 'fraction', values: [4, 1] }, { kind: 'fraction', values: [2, 1] }],
  'MAT.3.1.10': [null, { kind: 'fraction', values: [5, 1] }],
  'MAT.3.4.1': [{ kind: 'bars', labels: ['1. gün', '2. gün', '3. gün', '4. gün'], values: [7, 10, 4, 9] }],
  'MAT.4.1.8': [{ kind: 'fractionCompare', values: [3, 6, 9] }, { kind: 'fractionCompare', values: [4, 5, 8] }],
  'MAT.4.1.11': [{ kind: 'fraction', values: [9, 2, 4] }, { kind: 'fraction', values: [10, 4, 3], faded: true }],
  'MAT.4.3.7': [{ kind: 'angle', values: [110] }, { kind: 'angle', values: [45] }],
  'MAT.4.4.2': [{ kind: 'bars', labels: ['1. fide', '2. fide', '3. fide'], values: [4, 6, 5] }],
  'MAT.5.1.3': [{ kind: 'fraction', values: [4, 3] }, { kind: 'fraction', values: [10, 4] }],
  'MAT.5.4.2': [{ kind: 'grid', values: [12, 7] }, { kind: 'grid', values: [9, 5] }],
  'MAT.5.4.4': [{ kind: 'grid', values: [8, 5] }],
  'MAT.5.5.1': [null, { kind: 'bars', labels: ['Bilim', 'Macera', 'Mizah'], values: [12, 7, 9] }],
  'MAT.5.6.2': [{ kind: 'groups', values: [6, 2], labels: ['Mavi', 'Yeşil'] }],
};
const rotate = (list, offset) => [...list.slice(offset), ...list.slice(0, offset)];
const optionsFor = (answers, seed) => rotate(answers, seed % answers.length)
  .map((text, index) => ({ id: `o${index + 1}`, text }));
const explanationFor = (answer) => `Doğru yanıt “${answer}”.`;

function individualQuestions(entry, diagram, seed) {
  const { prompt, answers } = entry;
  const options = optionsFor(answers, seed);
  const correct = options.find((option) => option.text === answers[0]);
  const integer = /^\d+$/.test(answers[0]);
  const direct = integer ? {
    type: 'numericInput', instruction: 'Sayıyı yaz.',
    payload: { min: 0, max: Math.max(...answers.map(Number).filter(Number.isFinite)), unit: null },
    answer: { value: Number(answers[0]), tolerance: 0 },
  } : {
    type: diagram ? 'visualChoice' : 'multipleChoice',
    instruction: diagram ? 'Görseli incele, cevabı seç.' : 'Bir cevap seç.',
    payload: { options }, answer: { optionId: correct.id },
  };
  const common = { prompt, explanation: explanationFor(answers[0]) };
  if (diagram) direct.payload.illustration = diagram;
  const proposed = answers[seed % 3];
  const alternate = seed % 4 === 0 && answers.every((value) => value.length <= 18) ? {
    ...common, type: 'hotspot', instruction: 'Cevap kartına dokun.',
    payload: { regions: options.map(({ id, text }) => ({ id, label: text })), ...(diagram && { illustration: diagram }) },
    answer: { regionIds: [correct.id] },
  } : {
    ...common, type: 'trueFalse',
    instruction: 'Kaşifin cevabı doğru mu?',
    payload: { statement: `Kaşif “${proposed}” cevabını verdi.`, ...(diagram && { illustration: diagram }) },
    answer: { value: proposed === answers[0] },
  };
  return [{ ...common, ...direct }, alternate];
}

function combinedQuestions(entries, seed) {
  const [first, second] = entries;
  const correct = entries.map((entry) => entry.answers[0]);
  const activeAnswers = [...new Set([...correct, ...entries.flatMap((entry) => entry.answers.slice(1))])];
  const options = optionsFor(activeAnswers, seed);
  const targets = entries.map(({ prompt }, index) => ({ id: `t${index + 1}`, text: prompt }));
  const explanation = `İlk kartın cevabı “${correct[0]}”, ikinci kartın cevabı “${correct[1]}”.`;
  const pair = seed % 2 === 0 ? {
    type: 'matching', instruction: 'Önce soru kartına, sonra cevabına dokun.',
    payload: { left: targets, right: options },
    answer: { pairs: targets.map(({ id }, index) => ({ leftId: id, rightId: options.find((option) => option.text === correct[index]).id })) },
  } : {
    type: 'dragDrop', instruction: 'Cevapları ilgili kutulara sürükle. Dokunarak da yerleştirebilirsin.',
    payload: {
      draggables: rotate(correct.map((text, index) => ({ id: `d${index + 1}`, text })), seed % 2),
      targets,
    },
    answer: { placements: targets.map(({ id }, index) => ({ itemId: `d${index + 1}`, targetId: id })) },
  };
  // An identical answer for two independent prompts would make a two-card drag ambiguous.
  if (pair.type === 'dragDrop' && correct[0] === correct[1]) return combinedQuestions(entries, seed + 1);
  const picks = entries.flatMap((entry, index) => [
    { text: `${index + 1}. kart: ${entry.answers[0]}`, correct: true },
    { text: `${index + 1}. kart: ${entry.answers[1]}`, correct: false },
  ]);
  const choices = optionsFor(picks.map(({ text }) => text), seed);
  return [
    { ...pair, prompt: 'İki soruyu doğru cevaplarla birleştir.', explanation },
    {
      type: 'multiSelect', prompt: `1. kart: ${first.prompt}\n\n2. kart: ${second.prompt}`,
      instruction: 'Her kartın doğru cevabını seç.',
      payload: { options: choices, minSelections: 2, maxSelections: 2 },
      answer: { optionIds: choices.filter(({ text }) => picks.find((pick) => pick.text === text).correct).map(({ id }) => id) },
      explanation,
    },
  ];
}

function specialQuestions(code) {
  const activity = specialActivities[code] ?? {};
  const rows = [];
  if (activity.order) {
    const [prompt, ...labels] = activity.order;
    const items = labels.map((text, index) => ({ id: `i${index + 1}`, text }));
    rows.push({
      type: 'ordering', prompt, instruction: 'Kartları sürükle veya okları kullan.',
      payload: { items: items.slice().reverse() },
      answer: { orderedItemIds: items.map(({ id }) => id) },
      explanation: labels.join(' → '),
    });
  }
  if (activity.blank) {
    const [prompt, template, ...accepted] = activity.blank;
    rows.push({
      type: 'fillBlank', prompt, instruction: 'Eksik kısmı yaz.',
      payload: { blankId: 'b1', template },
      answer: { acceptedValuesByBlank: { b1: accepted } },
      explanation: `Tamamlanmış ifade: ${template.replace('___', accepted[0])}`,
    });
  }
  return rows;
}

export function expandedQuestions() {
  const covered = new Set();
  const rows = lessons.flatMap((lesson) => {
    const [islandId] = lesson.id.split(/_l\d+$/);
    const grade = Number(islandId[1]);
    let order = 0;
    return lesson.outcomes.flatMap((code) => {
      assert(!covered.has(code), code);
      covered.add(code);
      const entries = cases.get(code);
      assert(entries, code);
      const seed = code.split('.').slice(1).map(Number).reduce((sum, value) => sum + value, 0);
      const variants = [
        ...entries.flatMap((entry, i) => individualQuestions(entry, illustrations[code]?.[i], seed + i)),
        ...combinedQuestions(entries, seed),
        ...specialQuestions(code),
      ];
      return variants.map((question) => {
        order++;
        return {
          id: `${lesson.id}_q${String(order).padStart(3, '0')}`,
          grade, islandId, levelId: lesson.id, order, academicYear: '2026-2027',
          curriculumVersion: 'TYMM-2024', officialThemeCode: code.split('.').slice(0, -1).join('.'),
          outcomeCode: code, focusId: `tymm_${code.slice(4).replaceAll('.', '_')}`,
          status: 'draft', contentVersion: expandedVersion, schemaVersion: 4,
          difficulty: question.type === 'matching' || question.type === 'dragDrop' ? 2 : 1,
          assetId: null, assetSpec: null, hint: 'Sorudaki bilgileri sırayla incele.',
          ...question,
        };
      });
    });
  });
  assert.equal(covered.size, cases.size);
  return rows;
}
