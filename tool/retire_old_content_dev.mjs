import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';

if (process.argv[2] !== '--apply-dev') {
  console.log('Dry run. Use --apply-dev to retire dev content version 2026.10.2 after verifying 2026.11.1.');
  process.exit(0);
}
const project = 'matematik-evreni-dev';
const base = `https://firestore.googleapis.com/v1/projects/${project}/databases/(default)/documents/contentVersions`;
const token = execFileSync('gcloud', ['auth', 'print-access-token', '--quiet'], { encoding: 'utf8' }).trim();
const headers = { Authorization: `Bearer ${token}`, 'x-goog-user-project': project };
const newer = await fetch(`${base}/2026.11.1`, { headers });
assert.equal(newer.status, 200);
const latest = (await newer.json()).fields;
assert.equal(latest.status.stringValue, 'published');
assert.equal(Number(latest.questionCount.integerValue), 1319);
const older = await fetch(`${base}/2026.10.2`, { headers });
assert.equal(older.status, 200);
const previous = await older.json();
if (previous.fields.status.stringValue === 'retired') {
  console.log('Dev content version 2026.10.2 is already retired.');
  process.exit(0);
}
assert.equal(previous.fields.status.stringValue, 'published');
const query = new URLSearchParams({
  'updateMask.fieldPaths': 'status',
  'currentDocument.updateTime': previous.updateTime,
});
const response = await fetch(`${base}/2026.10.2?${query}`, {
  method: 'PATCH', headers: { ...headers, 'Content-Type': 'application/json' },
  body: JSON.stringify({ fields: { status: { stringValue: 'retired' } } }),
});
assert.equal(response.status, 200, await response.clone().text());
assert.equal((await response.json()).fields.status.stringValue, 'retired');
console.log('Dev content version 2026.10.2 retired; 2026.11.1 remains published.');
