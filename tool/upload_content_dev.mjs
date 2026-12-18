#!/usr/bin/env node
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

const projectId = 'matematik-evreni-dev';
const version = '2026.11.1';
const bundledAssetVersion = '2026.10.2';
if (process.argv[2] !== '--apply-dev' || process.argv.length !== 3) {
  console.log(`Dry run only. Explicit dev upload: node tool/upload_content_dev.mjs --apply-dev`);
  process.exit(0);
}
for (const key of ['FIREBASE_AUTH_EMULATOR_HOST', 'FIRESTORE_EMULATOR_HOST', 'FIREBASE_STORAGE_EMULATOR_HOST']) {
  assert.equal(process.env[key], undefined, `${key} must be unset`);
}
const root = resolve(import.meta.dirname, '..');
const folder = resolve(root, 'build/content', version);
const data = (name) => JSON.parse(readFileSync(resolve(folder, name), 'utf8'));
const manifest = data('manifest.json');
const questions = data('public.json');
const keys = data('private.json');
const assets = data('assets.json');
assert.equal(manifest.contentVersion, version);
assert.equal(questions.length, manifest.questionCount);
assert.equal(keys.length, manifest.questionCount);
assert.equal(assets.length, manifest.assetCount);
const token = execFileSync('gcloud', ['auth', 'print-access-token', '--quiet'], { encoding: 'utf8' }).trim();
assert(token, 'Google Cloud access token missing');
const firestoreBase = `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents`;
const headers = { Authorization: `Bearer ${token}`, 'x-goog-user-project': projectId };
async function checkedFetch(url, options = {}) {
  const response = await fetch(url, { ...options, headers: { ...headers, ...(options.headers ?? {}) } });
  if (!response.ok) throw new Error(`${options.method ?? 'GET'} ${url.split('?')[0]} HTTP ${response.status}: ${(await response.text()).slice(0, 400)}`);
  return response;
}
const manifestPath = `${firestoreBase}/contentVersions/${version}`;
const existingResponse = await fetch(manifestPath, { headers });
if (existingResponse.ok) {
  const existing = await existingResponse.json();
  assert.notEqual(existing.fields?.status?.stringValue, 'published', 'Version already published; immutable content cannot be overwritten');
} else assert.equal(existingResponse.status, 404);

for (let offset = 0; offset < assets.length; offset += 5) {
  await Promise.all(assets.slice(offset, offset + 5).map(async (asset) => {
    const bytes = readFileSync(resolve(root, 'assets/questions', bundledAssetVersion, `${asset.id}.svg`));
    const metadataUrl = `https://storage.googleapis.com/storage/v1/b/${projectId}.firebasestorage.app/o/${encodeURIComponent(asset.path)}`;
    const metadataResponse = await fetch(metadataUrl, { headers });
    if (metadataResponse.ok) {
      const metadata = await metadataResponse.json();
      assert.equal(metadata.size, String(bytes.length), `Storage boyutu uyuşmuyor: ${asset.path}`);
      assert.equal(metadata.md5Hash, createHash('md5').update(bytes).digest('base64'), `Storage özeti uyuşmuyor: ${asset.path}`);
      return;
    }
    assert.equal(metadataResponse.status, 404);
    const url = `https://storage.googleapis.com/upload/storage/v1/b/${projectId}.firebasestorage.app/o?uploadType=media&name=${encodeURIComponent(asset.path)}`;
    await checkedFetch(url, { method: 'POST', headers: { 'Content-Type': 'image/svg+xml' }, body: bytes });
  }));
  if ((offset + 5) % 25 === 0) console.log(`Storage ${Math.min(offset + 5, assets.length)}/${assets.length}`);
}

function fieldValue(value) {
  if (value === null) return { nullValue: null };
  if (typeof value === 'string') return { stringValue: value };
  if (typeof value === 'boolean') return { booleanValue: value };
  if (typeof value === 'number') return Number.isInteger(value)
    ? { integerValue: String(value) } : { doubleValue: value };
  if (Array.isArray(value)) return { arrayValue: { values: value.map(fieldValue) } };
  assert(value && typeof value === 'object');
  return { mapValue: { fields: Object.fromEntries(Object.entries(value).map(([key, item]) => [key, fieldValue(item)])) } };
}
const document = (path, value) => ({ name: `projects/${projectId}/databases/(default)/documents/${path}`,
  fields: Object.fromEntries(Object.entries(value).map(([key, item]) => [key, fieldValue(item)])) });
const writes = [
  ...keys.map((key) => ({ update: document(`privateQuestionKeys/${key.id}`, key) })),
  ...questions.map((question) => ({ update: document(`contentVersions/${version}/questions/${question.id}`, question) })),
];
for (let offset = 0; offset < writes.length; offset += 200) {
  await checkedFetch(`${firestoreBase}:commit`, { method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ writes: writes.slice(offset, offset + 200) }) });
  console.log(`Firestore ${Math.min(offset + 200, writes.length)}/${writes.length}`);
}
for (const [path, expected] of [
  [`privateQuestionKeys/${keys[0].id}`, keys[0].questionId],
  [`contentVersions/${version}/questions/${questions[0].id}`, questions[0].id],
  [`privateQuestionKeys/${keys.at(-1).id}`, keys.at(-1).questionId],
  [`contentVersions/${version}/questions/${questions.at(-1).id}`, questions.at(-1).id],
]) {
  const result = await (await checkedFetch(`${firestoreBase}/${path}`)).json();
  assert.equal(result.fields?.questionId?.stringValue ?? result.fields?.id?.stringValue, expected);
}
await checkedFetch(`${firestoreBase}:commit`, { method: 'POST', headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({ writes: [{ update: document(`contentVersions/${version}`, {
    ...manifest, status: 'published', publishedAt: new Date().toISOString(), publicationBasis: 'TYMM curriculum expansion',
  }) }] }) });
console.log(`Published ${version}: ${questions.length} public questions, ${keys.length} private keys, ${assets.length} Storage SVG assets in ${projectId}.`);
