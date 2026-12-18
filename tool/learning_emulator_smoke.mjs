import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { readFileSync } from 'node:fs';
import { randomUUID } from 'node:crypto';

const projectId = process.env.GCLOUD_PROJECT || process.env.FIREBASE_CONFIG_PROJECT_ID;
assert.equal(projectId, 'demo-matematik-evreni');
assert(process.env.FIREBASE_AUTH_EMULATOR_HOST && process.env.FIRESTORE_EMULATOR_HOST);
const require = createRequire(new URL('../functions/package.json', import.meta.url));
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
initializeApp({ projectId });
const db = getFirestore();
const version = '2026.10.2';
const dir = new URL(`../build/content/${version}/`, import.meta.url);
const file = (name) => JSON.parse(readFileSync(new URL(name, dir)));
const manifest = file('manifest.json');
const questions = file('public.json');
const keys = file('private.json');
const byId = Object.fromEntries(questions.map((question) => [question.id, question]));
const keyByQuestion = Object.fromEntries(keys.map((key) => [key.questionId, key]));
const firstLevel = manifest.levelOrderByGrade['1'][0];
const firstIds = manifest.questionIdsByLevel[firstLevel];
const expandedVersion = '2026.11.1';
const expandedDir = new URL(`../build/content/${expandedVersion}/`, import.meta.url);
const expandedManifest = JSON.parse(readFileSync(new URL('manifest.json', expandedDir)));
const firstExpandedLevel = Object.keys(expandedManifest.levelTitles).find((id) => id.startsWith('g1_'));
const expandedIds = new Set(expandedManifest.questionIdsByLevel[firstExpandedLevel]);
const expandedQuestions = JSON.parse(readFileSync(new URL('public.json', expandedDir))).filter((question) => expandedIds.has(question.id));
const expandedKeys = JSON.parse(readFileSync(new URL('private.json', expandedDir))).filter((key) => expandedIds.has(key.questionId));
await db.collection('contentVersions').doc(version).set({ ...manifest, status: 'published' });
for (const id of firstIds) {
  await db.collection('contentVersions').doc(version).collection('questions').doc(id).set(byId[id]);
  await db.collection('privateQuestionKeys').doc(keyByQuestion[id].id).set(keyByQuestion[id]);
}
const uid = `learning-${randomUUID()}`;
const email = `${uid}@example.invalid`;
const password = 'TestOnly12345';
await getAuth().createUser({ uid, email, password, emailVerified: true });
await db.collection('users').doc(uid).set({ nickname: 'OyunTesti', grade: 1, avatarId: 'explorer_basic',
  profileRevision: 1, registrationStatus: 'pendingCompliance', consentComplianceState: 'unverified' });
const login = await fetch(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=fake`, {
  method: 'POST', headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({ email, password, returnSecureToken: true }),
});
assert.equal(login.status, 200);
const token = (await login.json()).idToken;
const makeEnvelope = (payload) => {
  const id = randomUUID();
  return { requestId: id.slice(0,14)+'7'+id.slice(15), schemaVersion: 1, payload };
};
async function call(action, payload, providedEnvelope) {
  const response = await fetch(`http://127.0.0.1:5001/${projectId}/europe-west1/${action}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
    body: JSON.stringify({ data: providedEnvelope ?? makeEnvelope(payload) }),
  });
  return response.json();
}
for (const [grade, classRankingPoints, registrationStatus] of [
  [1, 5, 'active'], [1, 3, 'pendingCompliance'], [1, 1, 'active'],
  [2, 90, 'active'], [1, 80, 'suspended'], [1, 0, 'active'],
]) {
  await db.collection('users').doc(randomUUID()).set({
    grade, classRankingPoints, registrationStatus, consentComplianceState: 'unverified',
  });
}
assert.equal((await call('startSession', { levelId: manifest.levelOrderByGrade['1'][1] })).error?.status, 'PERMISSION_DENIED');
const initialOverview = (await call('getLearningOverview', {})).result?.result;
assert.equal(initialOverview.nextLevelId, firstLevel);
assert.equal(initialOverview.completedLevels, 0);
assert.deepEqual(initialOverview.availableLevelIds, [firstLevel]);
assert.equal(initialOverview.classPoints, 0);
assert.deepEqual(initialOverview.classRanking, { rank: null, participants: 3 });
const started = (await call('startSession', { levelId: firstLevel })).result?.result;
assert.equal(started?.questions.length, 4);
assert.equal(new Set(started.questions.map((question) => question.type)).size >= 3, true);
assert(started.questions.every((question) => !('answer' in question) && !('explanation' in question)));
const sessionId = started.sessionId;
assert.equal((await call('getLearningOverview', {})).result?.result?.activeSessionLevelId, firstLevel);
const resumed = (await call('getActiveSession', {})).result?.result?.session;
assert.equal(resumed.sessionId, sessionId);
for (const question of started.questions) {
  const key = keyByQuestion[question.id];
  const correct = switchAnswer(question.type, key.answer);
  const response = (await call('submitAnswer', { sessionId, questionId: question.id, answer: correct })).result?.result;
  assert.equal(response?.correct, true, question.id);
}
const finished = (await call('completeSession', { sessionId })).result?.result;
assert.equal(finished.correctCount, 4);
assert.equal(finished.stars, 3);
assert.equal(finished.earnedXp, 18);
assert.equal(finished.totalXp, 18);
const finalOverview = (await call('getLearningOverview', {})).result?.result;
assert.equal(finalOverview.bestStars[firstLevel], 3);
assert.equal(finalOverview.classPoints, 3);
assert.deepEqual(finalOverview.classRanking, { rank: 2, participants: 4 });
assert.equal(finalOverview.completedLevels, 1);
assert.equal(finalOverview.nextLevelId, manifest.levelOrderByGrade['1'][1]);
assert.equal(finalOverview.totalXp, 18);
assert.equal((await call('completeSession', { sessionId })).result?.result?.stars, 3);
assert.equal((await db.collection('users').doc(uid).collection('progress').doc('main').get()).data().bestStars[firstLevel], 3);
assert.equal((await call('getActiveSession', {})).result?.result?.session, null);
const restarted = (await call('startSession', { levelId: firstLevel })).result?.result;
assert.equal(restarted.questions.length, 4);
assert.equal((await call('cancelSession', { sessionId: restarted.sessionId })).result?.result?.cancelled, true);
assert.equal((await call('getActiveSession', {})).result?.result?.session, null);
assert.equal((await db.collection('users').doc(uid).collection('progress').doc('main').get()).data().totalXp, 18);
const nextLevel = manifest.levelOrderByGrade['1'][1];
// The second level is not seeded here, so the unlock guard passes and content guard rejects.
assert.equal((await call('startSession', { levelId: nextLevel })).error?.status, 'FAILED_PRECONDITION');
// An active legacy run can still resume after the new manifest is published.
const legacyRun = (await call('startSession', { levelId: firstLevel })).result.result;
const nextRef = db.collection('contentVersions').doc(expandedVersion);
const expandedBatch = db.batch();
expandedBatch.set(nextRef, { ...expandedManifest, status: 'published' });
for (const question of expandedQuestions) expandedBatch.set(nextRef.collection('questions').doc(question.id), question);
for (const key of expandedKeys) expandedBatch.set(db.collection('privateQuestionKeys').doc(key.id), key);
await expandedBatch.commit();
await db.collection('contentVersions').doc(version).update({ status: 'retired' });
const upgraded = (await call('getLearningOverview', {})).result.result;
assert.equal(upgraded.contentVersion, expandedVersion);
assert.equal(upgraded.totalLevels, expandedManifest.levelOrderByGrade['1'].length);
assert.equal(upgraded.levelTitles[firstExpandedLevel], expandedManifest.levelTitles[firstExpandedLevel]);
assert.equal(upgraded.bestStars[firstLevel], 3);
assert.equal(upgraded.activeSessionLevelId, firstLevel);
const legacyResumed = (await call('getActiveSession', {})).result.result.session;
assert.equal(legacyResumed.sessionId, legacyRun.sessionId);
assert.equal(legacyResumed.contentVersion, version);
assert.equal((await call('cancelSession', { sessionId: legacyRun.sessionId })).result.result.cancelled, true);
assert.equal((await call('startSession', { levelId: firstExpandedLevel })).error?.status, 'PERMISSION_DENIED');
await db.collection('users').doc(uid).collection('progress').doc('main').set({
  bestStars: Object.fromEntries(manifest.levelOrderByGrade['1'].map((id) => [id, 3])),
}, { merge: true });
assert.equal((await call('getLearningOverview', {})).result.result.nextLevelId, firstExpandedLevel);
const newSession = (await call('startSession', { levelId: firstExpandedLevel })).result.result;
assert.equal(newSession.questions.length, 4);
assert.equal(newSession.contentVersion, expandedVersion);
for (const question of newSession.questions) {
  const key = expandedKeys.find((entry) => entry.questionId === question.id);
  const answer = switchAnswer(question.type, key.answer);
  assert.equal((await call('submitAnswer', { sessionId: newSession.sessionId, questionId: question.id, answer })).result.result.correct, true);
}
assert.equal((await call('completeSession', { sessionId: newSession.sessionId })).result.result.stars, 3);
const newReplay = (await call('startSession', { levelId: firstExpandedLevel })).result.result;
assert.notDeepEqual(newReplay.questionIds, newSession.questionIds);
assert.equal((await call('cancelSession', { sessionId: newReplay.sessionId })).result.result.cancelled, true);
const ranked = (await call('getLearningOverview', {})).result.result;
assert.equal(ranked.classPoints, 48);
assert.deepEqual(ranked.classRanking, { rank: 1, participants: 4 });
const lastLegacy = manifest.levelOrderByGrade['1'].at(-1);
await db.collection('users').doc(uid).collection('progress').doc('main')
  .update({ [`bestStars.${lastLegacy}`]: 1 });
const replayOverview = (await call('getLearningOverview', {})).result.result;
assert(replayOverview.availableLevelIds.includes(firstExpandedLevel));
const legacyProgressReplay = (await call('startSession', { levelId: firstExpandedLevel })).result.result;
assert.equal(legacyProgressReplay.questions.length, 4);
await call('cancelSession', { sessionId: legacyProgressReplay.sessionId });
const changed = (await call('changeGrade', { grade: 2, expectedProfileRevision: 1 })).result.result;
assert.equal(changed.grade, 2);
const moved = (await call('getLearningOverview', {})).result.result;
assert.equal(moved.classPoints, 0);
assert.deepEqual(moved.classRanking, { rank: null, participants: 1 });
assert.equal((await db.collection('users').doc(uid).get()).data().classRankingPoints, 0);
const privateRead = await fetch(`http://${process.env.FIRESTORE_EMULATOR_HOST}/v1/projects/${projectId}/databases/(default)/documents/privateQuestionKeys/${keyByQuestion[firstIds[0]].id}`, {
  headers: { Authorization: `Bearer ${token}` },
});
assert.equal(privateRead.status, 403);
const retiredUrl = `http://${process.env.FIRESTORE_EMULATOR_HOST}/v1/projects/${projectId}/databases/(default)/documents/contentVersions/${version}/questions/${firstIds[0]}`;
assert.equal((await fetch(retiredUrl, { headers: { Authorization: `Bearer ${token}` } })).status, 403);
const publicUrl = `http://${process.env.FIRESTORE_EMULATOR_HOST}/v1/projects/${projectId}/databases/(default)/documents/contentVersions/${expandedVersion}/questions/${expandedQuestions[0].id}`;
const publicRead = await fetch(publicUrl, { headers: { Authorization: `Bearer ${token}` } });
assert.equal(publicRead.status, 200);
const publicBody = await publicRead.text();
assert(!publicBody.includes('answer') && !publicBody.includes('explanation'));
const publicWrite = await fetch(publicUrl, { method: 'PATCH', headers: {
  Authorization: `Bearer ${token}`, 'Content-Type': 'application/json',
}, body: JSON.stringify({ fields: { prompt: { stringValue: 'tampered' } } }) });
assert.equal(publicWrite.status, 403);
console.log('LEARNING EMULATOR PASS: locked level, 4 questions, private key isolation, ordered answers, legacy migration, mixed TYMM rounds, progress unlock and class ranking.');

function switchAnswer(type, answer) {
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
