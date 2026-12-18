#!/usr/bin/env node
import { readFileSync, existsSync } from 'node:fs';
import { resolve } from 'node:path';
import assert from 'node:assert/strict';

const document = readFileSync(
  resolve(import.meta.dirname, '../MATEMATIK_MACERA_EVRENI_ANA_PROJE_DOKUMANI.md'),
  'utf8',
);
const section = document.match(/## Ek A\.[\s\S]*?```jsonl\n([\s\S]*?)\n```/);
assert(section, 'Ek A JSONL bankası bulunamadı');

const rows = section[1].split('\n').filter(Boolean).map((line, index) => {
  try {
    return JSON.parse(line);
  } catch (error) {
    throw new Error(`Ek A satır ${index + 1}: ${error.message}`);
  }
});
const types = new Set([
  'multipleChoice', 'visualChoice', 'trueFalse', 'ordering', 'matching',
  'numericInput', 'fillBlank', 'dragDrop', 'multiSelect', 'hotspot',
]);
const ids = new Set();
const grades = new Map();
const islands = new Map();
const levels = new Map();
const typeCounts = new Map();
let pendingAssets = 0;
let generatedAssets = 0;

for (const [index, row] of rows.entries()) {
  const at = `Ek A satır ${index + 1} (${row.id ?? '?'})`;
  assert.match(row.id, /^g[1-5]_[a-z0-9_]+_l0[1-3]_q\d{3}$/, at);
  assert(!ids.has(row.id), `${at}: yinelenen ID`);
  ids.add(row.id);
  assert(Number.isInteger(row.grade) && row.grade >= 1 && row.grade <= 5, at);
  assert(row.id.startsWith(`${row.islandId}_`), at);
  assert(row.id.startsWith(`${row.levelId}_`), at);
  assert(row.islandId.startsWith(`g${row.grade}_`), at);
  assert(Number.isInteger(row.order) && row.order >= 1, at);
  assert(types.has(row.type), `${at}: bilinmeyen soru türü`);
  assert.equal(row.status, 'draft', `${at}: insan onayı olmadan yayın durumu`);
  for (const key of ['academicYear', 'curriculumVersion', 'officialThemeCode', 'outcomeCode', 'focusId', 'prompt', 'instruction', 'contentVersion']) {
    assert(typeof row[key] === 'string' && row[key].trim(), `${at}: ${key} boş`);
  }
  assert(row.payload && typeof row.payload === 'object', `${at}: payload yok`);
  assert(row.answer && typeof row.answer === 'object', `${at}: cevap yok`);
  assert(typeof row.explanation === 'string' && row.explanation.trim(), `${at}: açıklama yok`);
  assert(typeof row.hint === 'string' && row.hint.trim(), `${at}: ipucu yok`);
  const publicQuestion = { ...row };
  delete publicQuestion.answer;
  delete publicQuestion.explanation;
  delete publicQuestion.hint;
  assert(!['answer', 'explanation', 'hint'].some((key) => key in publicQuestion), at);
  if (row.assetId !== null) {
    assert(typeof row.assetId === 'string' && row.assetSpec, `${at}: asset tanımı eksik`);
    pendingAssets++;
    if (existsSync(resolve(import.meta.dirname, `../assets/questions/2026.10.2/${row.assetId}.svg`))) generatedAssets++;
  }
  const idsIn = (items) => new Set(items.map((item) => item.id));
  const unique = (items) => new Set(items).size === items.length;
  switch (row.type) {
    case 'multipleChoice':
    case 'visualChoice':
      assert(row.payload.options.length >= 2 && idsIn(row.payload.options).has(row.answer.optionId), `${at}: seçenek anahtarı geçersiz`);
      break;
    case 'trueFalse':
      assert(typeof row.answer.value === 'boolean', `${at}: doğru/yanlış anahtarı geçersiz`);
      break;
    case 'ordering': {
      const itemIds = idsIn(row.payload.items);
      assert(unique(row.answer.orderedItemIds) && row.answer.orderedItemIds.length === itemIds.size
        && row.answer.orderedItemIds.every((id) => itemIds.has(id)), `${at}: sıralama anahtarı geçersiz`);
      break;
    }
    case 'matching': {
      const left = idsIn(row.payload.left);
      const right = idsIn(row.payload.right);
      assert(row.answer.pairs.length === left.size && unique(row.answer.pairs.map((pair) => pair.leftId))
        && row.answer.pairs.every((pair) => left.has(pair.leftId) && right.has(pair.rightId)), `${at}: eşleme anahtarı geçersiz`);
      break;
    }
    case 'numericInput':
      assert(typeof row.answer.value === 'number' && row.answer.value >= row.payload.min
        && row.answer.value <= row.payload.max && row.answer.tolerance >= 0, `${at}: sayı anahtarı geçersiz`);
      break;
    case 'fillBlank':
      assert(Array.isArray(row.answer.acceptedValuesByBlank[row.payload.blankId])
        && row.answer.acceptedValuesByBlank[row.payload.blankId].length > 0, `${at}: boşluk anahtarı geçersiz`);
      break;
    case 'dragDrop': {
      const items = idsIn(row.payload.draggables);
      const targets = idsIn(row.payload.targets);
      assert(row.answer.placements.length === items.size && unique(row.answer.placements.map((item) => item.itemId))
        && row.answer.placements.every((item) => items.has(item.itemId) && targets.has(item.targetId)), `${at}: sürükleme anahtarı geçersiz`);
      break;
    }
    case 'multiSelect': {
      const options = idsIn(row.payload.options);
      assert(unique(row.answer.optionIds) && row.answer.optionIds.every((id) => options.has(id))
        && row.answer.optionIds.length >= row.payload.minSelections
        && row.answer.optionIds.length <= row.payload.maxSelections, `${at}: çoklu seçim anahtarı geçersiz`);
      break;
    }
    case 'hotspot': {
      const regions = idsIn(row.payload.regions);
      assert(unique(row.answer.regionIds) && row.answer.regionIds.length > 0
        && row.answer.regionIds.every((id) => regions.has(id)), `${at}: bölge anahtarı geçersiz`);
      break;
    }
  }
  grades.set(row.grade, (grades.get(row.grade) ?? 0) + 1);
  islands.set(row.islandId, (islands.get(row.islandId) ?? 0) + 1);
  levels.set(row.levelId, (levels.get(row.levelId) ?? 0) + 1);
  typeCounts.set(row.type, (typeCounts.get(row.type) ?? 0) + 1);
}

assert.equal(rows.length, 500, 'Toplam 500 soru bekleniyor');
assert.equal(grades.size, 5);
assert([...grades.values()].every((count) => count === 100), 'Her sınıfta 100 soru bekleniyor');
assert.equal(islands.size, 25);
assert([...islands.values()].every((count) => count === 20), 'Her adada 20 soru bekleniyor');
assert.equal(levels.size, 75);
assert([...levels.values()].every((count) => count === 6 || count === 7), 'Her bölümde 6 veya 7 soru bekleniyor');
for (const type of types) assert.equal(typeCounts.get(type), 50, `${type}: 50 soru bekleniyor`);

process.stdout.write(JSON.stringify({
  sourceStatus: 'draft; dev publication is tracked by the separate manifest',
  questions: rows.length,
  grades: grades.size,
  islands: islands.size,
  levels: levels.size,
  types: typeCounts.size,
  assetSpecs: pendingAssets,
  generatedSvgFiles: generatedAssets,
}, null, 2) + '\n');
