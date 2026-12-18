import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { createRequire } from 'node:module';
import { readFileSync } from 'node:fs';

const project = 'matematik-evreni-dev';
if (process.argv[2] !== '--apply-dev') {
  console.log('Dry run. Use --apply-dev for a disposable live learning probe.');
  process.exit(0);
}
for (const key of ['FIREBASE_AUTH_EMULATOR_HOST', 'FIRESTORE_EMULATOR_HOST']) assert.equal(process.env[key], undefined);
const token = execFileSync('gcloud', ['auth', 'print-access-token', '--quiet'], { encoding: 'utf8' }).trim();
const require = createRequire(new URL('../functions/package.json', import.meta.url));
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
initializeApp({ projectId: project, credential: { getAccessToken: async () => ({ access_token: token, expires_in: 3500 }) } });
const auth = getAuth();
const config = JSON.parse(readFileSync(new URL('../android/app/src/dev/google-services.json', import.meta.url)));
const apiKey = config.client[0].api_key[0].current_key;
const appId = '1:1086662773964:android:429cd8d2400e93844fc669';
const version = '2026.11.1';
const dir = new URL(`../build/content/${version}/`, import.meta.url);
const manifest = JSON.parse(readFileSync(new URL('manifest.json', dir)));
const privateKeys = JSON.parse(readFileSync(new URL('private.json', dir)));
const answers = Object.fromEntries(privateKeys.map((key) => [key.questionId, key.answer]));
const questions = JSON.parse(readFileSync(new URL('public.json', dir)));
const types = Object.fromEntries(questions.map((question) => [question.id, question.type]));
const uid = `learning-probe-${randomUUID()}`;
const email = `${uid}@example.invalid`;
const password = `A1${randomBytes(20).toString('hex')}`;
const root = `https://firestore.googleapis.com/v1/projects/${project}/databases/(default)/documents`;
const adminHeaders = { Authorization: `Bearer ${token}`, 'x-goog-user-project': project, 'Content-Type': 'application/json' };
const sha = (value) => createHash('sha256').update(value).digest('hex');
const touched = [];
const actions = new Set();
let appCheckName;
let created = false;
async function jsonFetch(url, method, body, headers = adminHeaders) {
  const response = await fetch(url, { method, headers, body: body == null ? undefined : JSON.stringify(body) });
  if (!response.ok) throw new Error(`${method} ${url.split('?')[0]} HTTP ${response.status}: ${(await response.text()).slice(0, 250)}`);
  return response.json();
}
function envelope(payload) {
  const id = randomUUID();
  const requestId = id.slice(0,14)+'7'+id.slice(15);
  return { requestId, schemaVersion: 1, payload: { ...payload, expectedUid: uid } };
}
function answerFor(type, answer) {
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
    default: throw new Error(type);
  }
}
try {
  await auth.createUser({ uid, email, password, emailVerified: true });
  created = true;
  await jsonFetch(`${root}/users/${uid}`, 'PATCH', { fields: {
    nickname: { stringValue: 'SentetikOyun' }, grade: { integerValue: '1' },
    avatarId: { stringValue: 'explorer_basic' }, profileRevision: { integerValue: '1' },
    registrationStatus: { stringValue: 'active' }, consentComplianceState: { stringValue: 'verified' },
  } });
  touched.push(`users/${uid}`);
  const login = await jsonFetch(`https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${apiKey}`, 'POST',
    { email, password, returnSecureToken: true }, { 'Content-Type': 'application/json' });
  const debugToken = randomUUID();
  const registered = await jsonFetch(`https://firebaseappcheck.googleapis.com/v1/projects/1086662773964/apps/${appId}/debugTokens`, 'POST',
    { displayName: 'temporary-learning-probe', token: debugToken });
  appCheckName = registered.name;
  const checked = await jsonFetch(`https://firebaseappcheck.googleapis.com/v1/projects/1086662773964/apps/${appId}:exchangeDebugToken?key=${apiKey}`, 'POST',
    { debugToken }, { 'Content-Type': 'application/json' });
  const headers = { 'Content-Type': 'application/json', Authorization: `Bearer ${login.idToken}`, 'X-Firebase-AppCheck': checked.token };
  async function call(action, payload) {
    const body = envelope(payload);
    actions.add(action);
    touched.push(`requestLedger/${sha(`${uid}|${action}|${body.requestId}`)}`);
    const response = await jsonFetch(`https://europe-west1-${project}.cloudfunctions.net/${action}`, 'POST', { data: body }, headers);
    assert(response.result?.result, `${action}: missing result`);
    return response.result.result;
  }
  const firstLevel = manifest.levelOrderByGrade['1'][0];
  const initialOverview = await call('getLearningOverview', {});
  assert.equal(initialOverview.nextLevelId, firstLevel);
  assert.equal(initialOverview.completedLevels, 0);
  assert.equal(initialOverview.contentVersion, version);
  assert.deepEqual(initialOverview.levelTitles, Object.fromEntries(Object.entries(manifest.levelTitles)
    .filter(([id]) => id.startsWith('g1_'))));
  assert.equal(initialOverview.classPoints, 0);
  assert.equal(initialOverview.classRanking.rank, null);
  const started = await call('startSession', { levelId: firstLevel });
  assert.equal(started.questions.length, 4);
  assert(started.questions.every((question) => !('answer' in question)));
  touched.push(`users/${uid}/sessions/${started.sessionId}`, `users/${uid}/progress/main`, `users/${uid}/runtime/activeSession`);
  for (const question of started.questions) {
    const response = await call('submitAnswer', { sessionId: started.sessionId, questionId: question.id,
      answer: answerFor(types[question.id], answers[question.id]) });
    assert.equal(response.correct, true, question.id);
  }
  const complete = await call('completeSession', { sessionId: started.sessionId });
  assert.equal(complete.correctCount, 4);
  assert.equal(complete.stars, 3);
  assert.equal(complete.earnedXp, 18);
  const finalOverview = await call('getLearningOverview', {});
  assert.equal(finalOverview.bestStars[firstLevel], 3);
  assert.equal(finalOverview.completedLevels, 1);
  assert.equal(finalOverview.classPoints, 3);
  assert(finalOverview.classRanking.rank > 0);
  assert(finalOverview.classRanking.participants >= finalOverview.classRanking.rank);
  assert.equal(finalOverview.nextLevelId, manifest.levelOrderByGrade['1'][1]);
  assert.equal((await call('getActiveSession', {})).session, null);
  const replay = await call('startSession', { levelId: firstLevel });
  touched.push(`users/${uid}/sessions/${replay.sessionId}`);
  assert.notEqual(replay.sessionId, started.sessionId);
  assert.equal(replay.questions.length, 4);
  assert.deepEqual(replay.answered, []);
  assert.equal((await call('cancelSession', { sessionId: replay.sessionId })).cancelled, true);
  assert.equal((await call('getLearningOverview', {})).totalXp, 18);
  console.log('LIVE DEV PASS: published TYMM catalog, completion, class ranking, fresh replay, and preserved progress.');
} finally {
  for (const action of actions) touched.push(`accountRateLimits/${sha(`${uid}|${action}`)}`);
  for (const path of touched.reverse()) {
    const response = await fetch(`${root}/${path}`, { method: 'DELETE', headers: adminHeaders });
    assert(response.ok || response.status === 404, `Cleanup ${path}: HTTP ${response.status}`);
  }
  if (appCheckName) {
    const response = await fetch(`https://firebaseappcheck.googleapis.com/v1/${appCheckName}`, { method: 'DELETE', headers: adminHeaders });
    assert(response.ok || response.status === 404, 'App Check debug token cleanup failed');
  }
  if (created) await auth.deleteUser(uid);
  console.log('Temporary dev user, progress, session, ledgers and App Check token cleaned.');
}
