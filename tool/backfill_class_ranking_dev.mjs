import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { classPointsForGrade } from '../functions/class_ranking.js';

if (process.argv.length !== 3 || process.argv[2] !== '--apply-dev') {
  console.log('Dry run. Pass --apply-dev to backfill class points in matematik-evreni-dev.');
  process.exit(0);
}
assert.equal(process.env.FIRESTORE_EMULATOR_HOST, undefined);
const projectId = 'matematik-evreni-dev';
const token = execFileSync('gcloud', ['auth', 'print-access-token', '--quiet'], { encoding: 'utf8' }).trim();
const resource = `projects/${projectId}/databases/(default)/documents`;
const api = 'https://firestore.googleapis.com/v1/';
const headers = { Authorization: `Bearer ${token}`, 'x-goog-user-project': projectId, 'Content-Type': 'application/json' };
const request = (name, body) => fetch(api + name, {
  headers, method: body ? 'POST' : 'GET', body: body ? JSON.stringify(body) : undefined,
});
const candidates = await request(`${resource}:runQuery`, {
  structuredQuery: { select: { fields: [{ fieldPath: '__name__' }] }, from: [{ collectionId: 'progress', allDescendants: true }] },
});
assert(candidates.ok, `Progress scan HTTP ${candidates.status}`);

let updated = 0;
for (const { document } of await candidates.json()) {
  const progressPath = document?.name;
  if (!progressPath || !/^users\/[^/]+\/progress\/main$/.test(progressPath.slice(resource.length + 1))) continue;
  const profilePath = progressPath.slice(0, -'/progress/main'.length);
  for (let attempt = 0; attempt < 3; attempt++) {
    const [profileResponse, progressResponse] = await Promise.all([
      request(`${profilePath}?mask.fieldPaths=grade&mask.fieldPaths=classRankingPoints`),
      request(`${progressPath}?mask.fieldPaths=bestStars`),
    ]);
    if (profileResponse.status === 404 || progressResponse.status === 404) break;
    assert(profileResponse.ok && progressResponse.ok, 'Score read failed');
    const [profile, progress] = await Promise.all([profileResponse.json(), progressResponse.json()]);
    const grade = Number(profile.fields?.grade?.integerValue);
    if (!Number.isInteger(grade) || grade < 1 || grade > 5) break;
    const stars = Object.fromEntries(Object.entries(progress.fields?.bestStars?.mapValue?.fields ?? {})
      .map(([id, field]) => [id, Number(field.integerValue)]));
    const points = classPointsForGrade(stars, grade);
    if (Number(profile.fields?.classRankingPoints?.integerValue ?? 0) === points) break;
    const commit = await request(`${resource}:commit`, { writes: [
      { verify: progressPath, currentDocument: { updateTime: progress.updateTime } },
      {
        update: { name: profilePath, fields: { classRankingPoints: { integerValue: String(points) } } },
        updateMask: { fieldPaths: ['classRankingPoints'] },
        currentDocument: { updateTime: profile.updateTime },
      },
    ] });
    if (commit.ok) {
      updated++;
      break;
    }
    const status = (await commit.json()).error?.status;
    assert(attempt < 2 && ['FAILED_PRECONDITION', 'ABORTED', 'NOT_FOUND'].includes(status),
      `Score update failed: ${status ?? commit.status}`);
  }
}
console.log(`Backfilled ${updated} class scores in ${projectId}.`);
