#!/usr/bin/env node
import { createHash } from 'node:crypto';
import { readFileSync, mkdirSync, writeFileSync, readdirSync } from 'node:fs';
import { resolve } from 'node:path';
import assert from 'node:assert/strict';
import { expandedQuestions, expandedVersion, legacyVersion, lessons } from './tymm_questions.mjs';

const root = resolve(import.meta.dirname, '..');
const version = process.argv.includes('--legacy') ? legacyVersion : expandedVersion;
const sourceVersion = '2026.10.1';
const source = readFileSync(resolve(root, 'MATEMATIK_MACERA_EVRENI_ANA_PROJE_DOKUMANI.md'), 'utf8');
const block = source.match(/## Ek A\.[\s\S]*?```jsonl\n([\s\S]*?)\n```/);
assert(block, 'Ek A bulunamadı');
const legacyRows = block[1].split('\n').filter(Boolean).map((line) => JSON.parse(line));
assert.equal(legacyRows.length, 500);
const rows = version === legacyVersion ? legacyRows : [...legacyRows, ...expandedQuestions()];
const out = resolve(root, 'build/content', version);
const assets = resolve(root, 'assets/questions', legacyVersion);
const files = readdirSync(assets).filter((name) => name.endsWith('.svg'));
assert.equal(files.length, 100, '100 görsel dosyası bekleniyor');
const sha = (bytes) => createHash('sha256').update(bytes).digest('hex');
const publicQuestions = [];
const privateKeys = [];
const assetManifest = [];
const levelOrderByGrade = Object.fromEntries([1, 2, 3, 4, 5].map((grade) => [String(grade), []]));
const questionIdsByLevel = {};
const seen = new Set();
for (const row of rows) {
  assert([sourceVersion, expandedVersion].includes(row.contentVersion));
  assert.equal(row.status, 'draft');
  assert(!seen.has(row.id), `Tekrarlanan soru ${row.id}`);
  seen.add(row.id);
  if (!levelOrderByGrade[String(row.grade)].includes(row.levelId)) {
    levelOrderByGrade[String(row.grade)].push(row.levelId);
  }
  (questionIdsByLevel[row.levelId] ??= []).push(row.id);
  const keyId = Buffer.from(`${version}|${row.id}`).toString('base64url');
  const { answer, explanation, hint, assetSpec, ...publicRow } = row;
  assert(answer && explanation && hint);
  publicRow.status = 'published';
  publicRow.contentVersion = version;
  if (row.assetId) {
    const filename = `${row.assetId}.svg`;
    assert(files.includes(filename), `Görsel eksik: ${filename}`);
    const bytes = readFileSync(resolve(assets, filename));
    assert(bytes.toString().includes('xmlns="http://www.w3.org/2000/svg"'));
    const path = `question-assets/${version}/${filename}`;
    publicRow.assetPath = path;
    publicRow.assetSha256 = sha(bytes);
    publicRow.assetAltText = assetSpec.altText;
    if (version !== legacyVersion) publicRow.assetBundlePath = `assets/questions/${legacyVersion}/${filename}`;
    assetManifest.push({ id: row.assetId, path, sha256: sha(bytes), bytes: bytes.length });
  }
  assert(!['answer', 'explanation', 'hint', 'assetSpec'].some((key) => key in publicRow));
  publicQuestions.push(publicRow);
  privateKeys.push({ id: keyId, questionId: row.id, answer, explanation, hint, contentVersion: version });
}
assert.equal(assetManifest.length, 100);
assert.equal(new Set(assetManifest.map((asset) => asset.path)).size, 100);
// Keep added lessons inside their island, before the next island starts.
for (const levels of Object.values(levelOrderByGrade)) {
  const islands = [...new Set(levels.map((id) => id.replace(/_l\d+$/, '')))];
  levels.sort((a, b) => {
    const island = (id) => id.replace(/_l\d+$/, '');
    return islands.indexOf(island(a)) - islands.indexOf(island(b)) ||
      Number(a.match(/_l(\d+)$/)[1]) - Number(b.match(/_l(\d+)$/)[1]);
  });
}
// Round-robin outcomes so a theme's first round is not dominated by one scenario.
for (const { id } of lessons) {
  if (!questionIdsByLevel[id]) continue;
  const outcomes = Map.groupBy(rows.filter((row) => row.levelId === id), (row) => row.outcomeCode);
  const grouped = [...outcomes.values()];
  const ordered = [];
  for (let index = 0; index < Math.max(...grouped.map((group) => group.length)); index++) {
    for (const group of grouped) if (group[index]) ordered.push(group[index].id);
  }
  questionIdsByLevel[id] = ordered;
}
const manifest = {
  contentVersion: version,
  questionCount: rows.length,
  assetCount: assetManifest.length,
  grades: [1, 2, 3, 4, 5],
  levelOrderByGrade,
  questionIdsByLevel,
  ...(version !== legacyVersion && {
    levelTitles: Object.fromEntries(lessons.map(({ id, title }) => [id, title])),
    outcomesByLevel: Object.fromEntries(lessons.map(({ id, outcomes }) => [id, outcomes])),
    questionTypes: Object.fromEntries(rows.map(({ id, type }) => [id, type])),
  }),
  generatedFrom: version === legacyVersion ? 'Ek A' : 'Ek A + TYMM curriculum cases',
  publicSha256: sha(JSON.stringify(publicQuestions)),
  privateSha256: sha(JSON.stringify(privateKeys)),
  assetsSha256: sha(JSON.stringify(assetManifest)),
};
mkdirSync(out, { recursive: true });
for (const [name, data] of Object.entries({ 'manifest.json': manifest, 'public.json': publicQuestions, 'private.json': privateKeys, 'assets.json': assetManifest })) {
  writeFileSync(resolve(out, name), JSON.stringify(data, null, 2) + '\n', { mode: name === 'private.json' ? 0o600 : 0o644 });
}
console.log(JSON.stringify({ contentVersion: version, questionCount: rows.length,
  assetCount: assetManifest.length, output: out }, null, 2));

if (version === expandedVersion && process.argv.includes('--offline')) {
  const keys = new Map(privateKeys.map((key) => [key.questionId, key]));
  mkdirSync(resolve(root, 'assets/learning'), { recursive: true });
  writeFileSync(resolve(root, 'assets/learning/bank.json'), JSON.stringify({
    levelOrderByGrade, questionIdsByLevel, levelTitles: manifest.levelTitles,
    questions: Object.fromEntries(publicQuestions.map((question) => {
      const { answer, explanation } = keys.get(question.id);
      const { id, type, prompt, instruction, payload, assetId, assetBundlePath, assetAltText } = question;
      return [id, { id, type, prompt, instruction, payload, assetId, assetBundlePath, assetAltText, answer, explanation }];
    })),
  }));
}
