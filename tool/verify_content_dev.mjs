#!/usr/bin/env node
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { isDeepStrictEqual } from 'node:util';
import { selectQuestionIds } from '../functions/question_selection.js';

const project = 'matematik-evreni-dev';
const version = '2026.11.1';
const bundledAssetVersion = '2026.10.2';
const folder = resolve(import.meta.dirname, `../build/content/${version}`);
const expectedManifest = JSON.parse(readFileSync(resolve(folder, 'manifest.json')));
const expectedPublic = JSON.parse(readFileSync(resolve(folder, 'public.json')));
const expectedPrivate = JSON.parse(readFileSync(resolve(folder, 'private.json')));
const expectedAssets = JSON.parse(readFileSync(resolve(folder, 'assets.json')));
const token = execFileSync('gcloud', ['auth', 'print-access-token', '--quiet'], { encoding: 'utf8' }).trim();
const headers = { Authorization: `Bearer ${token}`, 'x-goog-user-project': project };
const root = `https://firestore.googleapis.com/v1/projects/${project}/databases/(default)/documents`;
async function list(path) {
  const documents = [];
  let pageToken;
  do {
    const url = new URL(`${root}/${path}`);
    url.searchParams.set('pageSize', '500');
    if (pageToken) url.searchParams.set('pageToken', pageToken);
    const response = await fetch(url, { headers });
    assert(response.ok, `${path} HTTP ${response.status}`);
    const page = await response.json();
    documents.push(...(page.documents ?? []));
    pageToken = page.nextPageToken;
  } while (pageToken);
  return documents;
}
const manifestResponse = await fetch(`${root}/contentVersions/${version}`, { headers });
assert.equal(manifestResponse.status, 200);
const manifest = await manifestResponse.json();
assert.equal(manifest.fields.status.stringValue, 'published');
assert.equal(Number(manifest.fields.questionCount.integerValue), expectedPublic.length);
assert.equal(Number(manifest.fields.assetCount.integerValue), expectedAssets.length);
const publicDocs = await list(`contentVersions/${version}/questions`);
const privateDocs = (await list('privateQuestionKeys')).filter((doc) => doc.fields.contentVersion?.stringValue === version);
assert.equal(publicDocs.length, expectedPublic.length);
assert.equal(privateDocs.length, expectedPrivate.length);
assert.deepEqual(new Set(publicDocs.map((doc) => doc.name.split('/').at(-1))), new Set(expectedPublic.map((row) => row.id)));
assert.deepEqual(new Set(privateDocs.map((doc) => doc.name.split('/').at(-1))), new Set(expectedPrivate.map((row) => row.id)));
for (const doc of publicDocs) {
  assert(!['answer', 'explanation', 'hint', 'assetSpec'].some((key) => key in doc.fields), `${doc.name} leaks a private field`);
}
function decode(value) {
  if ('integerValue' in value) return Number(value.integerValue);
  if ('arrayValue' in value) return (value.arrayValue.values ?? []).map(decode);
  if ('mapValue' in value) return fields(value.mapValue.fields ?? {});
  if ('nullValue' in value) return null;
  return Object.values(value)[0];
}
function fields(doc) {
  return Object.fromEntries(Object.entries(doc).map(([key, value]) => [key, decode(value)]));
}
for (const [documents, expected] of [[publicDocs, expectedPublic], [privateDocs, expectedPrivate]]) {
  const rows = new Map(expected.map((row) => [row.id, row]));
  for (const doc of documents) {
    const id = doc.name.split('/').at(-1);
    assert(isDeepStrictEqual(fields(doc.fields), rows.get(id)), `Firebase record differs: ${id}`);
  }
}
const catalog = fields(manifest.fields);
for (const key of Object.keys(expectedManifest)) {
  assert(isDeepStrictEqual(catalog[key], expectedManifest[key]), `Firebase manifest differs: ${key}`);
}
const questionsById = new Map(publicDocs.map((doc) => [doc.fields.id.stringValue, fields(doc.fields)]));
let levelsChecked = 0;
for (const [grade, levels] of Object.entries(catalog.levelOrderByGrade)) {
  for (const level of levels) {
    const ids = catalog.questionIdsByLevel[level];
    assert(ids.length >= 6, level);
    assert(ids.every((id) => {
      const question = questionsById.get(id);
      return question?.levelId === level && question.grade === Number(grade) &&
        question.status === 'published' && question.type === catalog.questionTypes[id];
    }), level);
    const seen = new Set();
    for (let attempt = 0; attempt < ids.length; attempt++) {
      const round = selectQuestionIds(ids, catalog.questionTypes, attempt);
      assert.equal(new Set(round).size, 4, level);
      assert(new Set(round.map((id) => catalog.questionTypes[id])).size >= 3, level);
      round.forEach((id) => seen.add(id));
    }
    assert.equal(seen.size, ids.length, level);
    levelsChecked++;
  }
}
let verifiedAssets = 0;
for (const asset of expectedAssets) {
  const localBytes = readFileSync(resolve(import.meta.dirname, `../assets/questions/${bundledAssetVersion}/${asset.id}.svg`));
  assert.equal(createHash('sha256').update(localBytes).digest('hex'), asset.sha256, asset.path);
  const url = `https://storage.googleapis.com/storage/v1/b/${project}.firebasestorage.app/o/${encodeURIComponent(asset.path)}`;
  const response = await fetch(url, { headers });
  assert.equal(response.status, 200, asset.path);
  const metadata = await response.json();
  assert.equal(metadata.size, String(asset.bytes), asset.path);
  assert.equal(metadata.md5Hash, createHash('md5').update(localBytes).digest('base64'), asset.path);
  assert.equal(metadata.contentType, 'image/svg+xml', asset.path);
  verifiedAssets++;
}
console.log(`DEV VERIFIED: ${publicDocs.length} public questions, ${privateDocs.length} private answers, ${verifiedAssets} Storage assets; ${levelsChecked} levels and all question rotations verified.`);
