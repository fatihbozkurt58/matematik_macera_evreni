import { createHash, randomInt, randomUUID } from 'node:crypto';
import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, FieldValue, Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall, onRequest } from 'firebase-functions/v2/https';
import { onDocumentCreated } from 'firebase-functions/v2/firestore';
import { evaluateAnswer } from './answer_evaluator.js';
import { selectQuestionIds } from './question_selection.js';
import { classPointsForGrade } from './class_ranking.js';

initializeApp();
const nicknamePattern = /^[a-zA-ZÇĞİÖŞÜçğıöşü][a-zA-ZÇĞİÖŞÜçğıöşü0-9_]{2,19}$/u;
const requestIdPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const options = {
  region: 'europe-west1',
  enforceAppCheck: process.env.FUNCTIONS_EMULATOR !== 'true',
  maxInstances: 2,
};
const digest = (value) => createHash('sha256').update(value).digest('hex');
function stableJson(value) {
  if (Array.isArray(value)) return `[${value.map(stableJson).join(',')}]`;
  if (value !== null && typeof value === 'object') {
    return `{${Object.keys(value).sort().map((key) => `${JSON.stringify(key)}:${stableJson(value[key])}`).join(',')}}`;
  }
  return JSON.stringify(value);
}
function fail(code, messageKey, retryable = false) {
  throw new HttpsError(code, messageKey, { code, messageKey, retryable });
}
function exactKeys(value, keys) {
  return value !== null && typeof value === 'object' && !Array.isArray(value)
    && Object.keys(value).length === keys.length
    && keys.every((key) => Object.hasOwn(value, key));
}

// All writes, the response ledger, and the per-UID rate window commit together.
function accountCommand(action, validate, apply, { recentLogin = false, allowDeleting = false } = {}) {
  return onCall(options, async (request) => {
    if (!request.auth) fail('unauthenticated', 'AUTH_REQUIRED');
    const account = await getAuth().getUser(request.auth.uid).catch(() => {
      fail('unauthenticated', 'SESSION_INVALID');
    });
    if (account.disabled) fail('permission-denied', 'ACCOUNT_DISABLED');
    if (!account.emailVerified) fail('failed-precondition', 'EMAIL_NOT_VERIFIED');
    if (Number(request.auth.token.iat) * 1000 < Date.parse(account.tokensValidAfterTime)) fail('unauthenticated', 'SESSION_INVALID');
    const authTime = Number(request.auth.token.auth_time) * 1000;
    if (recentLogin && (!Number.isFinite(authTime) || Date.now() - authTime > 300000 || authTime > Date.now() + 60000)) {
      fail('failed-precondition', 'RECENT_LOGIN_REQUIRED');
    }
    const envelope = request.data;
    if (!exactKeys(envelope, ['requestId', 'schemaVersion', 'payload'])
        || envelope.schemaVersion !== 1 || !requestIdPattern.test(envelope.requestId)
        || Buffer.byteLength(JSON.stringify(envelope)) > 4096) {
      fail('invalid-argument', 'INVALID_REQUEST');
    }
    if (!envelope.payload || typeof envelope.payload !== 'object' || Array.isArray(envelope.payload)) fail('invalid-argument', 'INVALID_REQUEST');
    const payload = {...envelope.payload};
    const expectedUid = payload.expectedUid;
    delete payload.expectedUid;
    if (expectedUid !== undefined && expectedUid !== account.uid) fail('permission-denied', 'ACCOUNT_CHANGED');
    validate(payload);
    const db = getFirestore();
    const uid = account.uid;
    const userRef = db.collection('users').doc(uid);
    const ledgerRef = db.collection('requestLedger').doc(digest(`${uid}|${action}|${envelope.requestId}`));
    const rateRef = db.collection('accountRateLimits').doc(digest(`${uid}|${action}`));
    const payloadHash = digest(stableJson(envelope.payload));
    const now = Date.now();
    return db.runTransaction(async (tx) => {
      const [ledger, rate, user] = await tx.getAll(ledgerRef, rateRef, userRef);
      if (user.exists && ['suspended', 'disabled', ...(allowDeleting ? [] : ['deleting']), 'deleted'].includes(user.data().registrationStatus)) {
        fail('permission-denied', 'ACCOUNT_BLOCKED');
      }
      if (ledger.exists && ledger.data().expiresAt.toMillis() > now) {
        if (ledger.data().payloadHash !== payloadHash) fail('failed-precondition', 'REQUEST_ID_REUSED');
        return ledger.data().response;
      }
      const window = rate.exists && rate.data().windowStart > now - 60000
        ? rate.data() : { windowStart: now, count: 0 };
      if (window.count >= 20) fail('resource-exhausted', 'RATE_LIMITED', true);
      const result = await apply({ tx, user, userRef, account, payload });
      const response = { requestId: envelope.requestId, serverTime: new Date(now).toISOString(), result };
      tx.set(rateRef, { uid, action, windowStart: window.windowStart, count: window.count + 1, expiresAt: Timestamp.fromMillis(now + 86400000) });
      tx.set(ledgerRef, { uid, action, payloadHash, response, expiresAt: Timestamp.fromMillis(now + 48 * 3600000) });
      return response;
    });
  });
}

export const completeRegistration = accountCommand('completeRegistration', (payload) => {
  if (!exactKeys(payload, ['nickname', 'grade', 'avatarId'])
      || typeof payload.nickname !== 'string' || !nicknamePattern.test(payload.nickname)
      || !Number.isInteger(payload.grade) || payload.grade < 1 || payload.grade > 5
      || payload.avatarId !== 'explorer_basic') fail('invalid-argument', 'INVALID_PROFILE');
}, ({ tx, user, userRef, account, payload }) => {
  if (user.exists) {
    const current = user.data();
    if (current.nickname !== payload.nickname || current.grade !== payload.grade || current.avatarId !== payload.avatarId) {
      fail('already-exists', 'PROFILE_ALREADY_EXISTS');
    }
    return { uid: account.uid, registrationStatus: current.registrationStatus, profileRevision: current.profileRevision };
  }
  tx.create(userRef, {
    ...payload,
    schemaVersion: 1,
    authProviders: account.providerData.map((provider) => provider.providerId).sort(),
    profileRevision: 1,
    registrationStatus: 'active',
    consentComplianceState: 'unverified',
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  });
  return { uid: account.uid, registrationStatus: 'active', profileRevision: 1 };
});

export const syncAuthProviders = accountCommand('syncAuthProviders', (payload) => {
  if (!exactKeys(payload, [])) fail('invalid-argument', 'INVALID_REQUEST');
}, ({ tx, user, userRef, account }) => {
  if (!user.exists) fail('failed-precondition', 'PROFILE_REQUIRED');
  const authProviders = account.providerData.map((provider) => provider.providerId).sort();
  tx.update(userRef, { authProviders, updatedAt: FieldValue.serverTimestamp() });
  return { uid: account.uid, authProviders };
});

function requireProfile(user) {
  if (!user.exists) fail('failed-precondition', 'PROFILE_REQUIRED');
  return user.data();
}
function requireRevision(payload) {
  if (!Number.isSafeInteger(payload.expectedProfileRevision) || payload.expectedProfileRevision < 1) fail('invalid-argument', 'INVALID_REVISION');
}
export const updateProfile = accountCommand('updateProfile', (payload) => {
  if (!exactKeys(payload, ['nickname', 'avatarId', 'expectedProfileRevision'])
      || typeof payload.nickname !== 'string' || !nicknamePattern.test(payload.nickname)
      || payload.avatarId !== 'explorer_basic') fail('invalid-argument', 'INVALID_PROFILE');
  requireRevision(payload);
}, ({ tx, user, userRef, account, payload }) => {
  const current = requireProfile(user);
  if (current.profileRevision !== payload.expectedProfileRevision) fail('aborted', 'PROFILE_REVISION_CHANGED', true);
  const profileRevision = current.profileRevision + 1;
  tx.update(userRef, {nickname: payload.nickname, avatarId: payload.avatarId, profileRevision, updatedAt: FieldValue.serverTimestamp()});
  return {uid: account.uid, nickname: payload.nickname, avatarId: payload.avatarId, profileRevision};
});

export const changeGrade = accountCommand('changeGrade', (payload) => {
  if (!exactKeys(payload, ['grade', 'expectedProfileRevision']) || !Number.isInteger(payload.grade) || payload.grade < 1 || payload.grade > 5) fail('invalid-argument', 'INVALID_GRADE');
  requireRevision(payload);
}, async ({ tx, user, userRef, account, payload }) => {
  const current = requireProfile(user);
  if (current.profileRevision !== payload.expectedProfileRevision) fail('aborted', 'PROFILE_REVISION_CHANGED', true);
  const [active, progress] = await Promise.all([
    tx.get(userRef.collection('runtime').doc('activeSession')),
    tx.get(userRef.collection('progress').doc('main')),
  ]);
  if (active.exists && active.data().sessionId) fail('failed-precondition', 'SESSION_ACTIVE');
  const profileRevision = current.profileRevision + 1;
  tx.update(userRef, {
    grade: payload.grade, profileRevision,
    classRankingPoints: classPointsForGrade(progress.data()?.bestStars, payload.grade),
    updatedAt: FieldValue.serverTimestamp(),
  });
  return {uid: account.uid, grade: payload.grade, profileRevision};
}, {recentLogin: true});

export const requestDeletion = accountCommand('requestDeletion', (payload) => {
  if (!exactKeys(payload, ['confirmation']) || payload.confirmation !== 'DELETE_MY_ACCOUNT') fail('invalid-argument', 'DELETION_CONFIRMATION_REQUIRED');
}, ({ tx, user, userRef, account }) => {
  if (!user.exists || user.data().registrationStatus !== 'deleting') {
    tx.set(userRef, {registrationStatus:'deleting', updatedAt:FieldValue.serverTimestamp()}, {merge:true});
    tx.create(getFirestore().collection('deletionRequests').doc(account.uid), {state:'pending',requestedAt:FieldValue.serverTimestamp()});
  }
  return {uid: account.uid, accepted: true};
}, {recentLogin: true, allowDeleting: true});

export const deleteAccountData = onDocumentCreated({document:'deletionRequests/{uid}',region:'europe-west1',retry:true,maxInstances:2}, async (event) => {
  const uid = event.params.uid;
  const db = getFirestore();
  const job = db.collection('deletionRequests').doc(uid);
  try {
    await getAuth().revokeRefreshTokens(uid).catch(error => {if(error.code !== 'auth/user-not-found') throw error;});
    await getAuth().deleteUser(uid).catch(error => {if(error.code !== 'auth/user-not-found') throw error;});
    await db.recursiveDelete(db.collection('users').doc(uid));
    for(const collection of ['requestLedger', 'accountRateLimits']) {
      const documents = await db.collection(collection).where('uid','==',uid).get();
      const writer = db.bulkWriter();
      for(const document of documents.docs) writer.delete(document.ref);
      await writer.close();
    }
    await db.collection('deletionTombstones').doc(digest(uid)).set({completedAt:FieldValue.serverTimestamp(),schemaVersion:1});
    await job.delete();
  } catch (_) {
    await job.set({state:'retrying',lastAttemptAt:FieldValue.serverTimestamp()},{merge:true});
    throw new Error('ACCOUNT_DELETION_RETRY');
  }
});

const latestContentVersion = '2026.11.1';
const legacyContentVersion = '2026.10.2';

async function publishedManifest(tx) {
  const versions = getFirestore().collection('contentVersions');
  const latest = await tx.get(versions.doc(latestContentVersion));
  if (latest.exists && latest.data().status === 'published') return latest;
  const legacy = await tx.get(versions.doc(legacyContentVersion));
  if (!legacy.exists || legacy.data().status !== 'published') fail('failed-precondition', 'CONTENT_NOT_READY');
  return legacy;
}
// Existing profiles created before self-service access can play without a migration.
const gameRegistrationStates = ['active', 'pendingCompliance'];
const gameComplianceStates = ['verified', 'unverified'];
const gameReady = (profile) => gameRegistrationStates.includes(profile.registrationStatus)
  && gameComplianceStates.includes(profile.consentComplianceState);
function requireGameProfile(user) {
  const profile = requireProfile(user);
  if (!gameReady(profile)) fail('failed-precondition', 'GAME_ACCESS_NOT_READY');
  return profile;
}
function publicSession(session) {
  return {
    sessionId: session.sessionId,
    levelId: session.levelId,
    contentVersion: session.contentVersion,
    questionIds: session.questionIds,
    answered: Object.keys(session.answers ?? {}),
    status: session.status,
    expiresAtMs: session.expiresAtMs,
  };
}

export const startSession = accountCommand('startSession', (payload) => {
  if (!exactKeys(payload, ['levelId']) || typeof payload.levelId !== 'string'
      || !/^g[1-5]_[a-z0-9_]+_l[0-9]{2}$/.test(payload.levelId)) {
    fail('invalid-argument', 'INVALID_LEVEL');
  }
}, async ({ tx, user, userRef, account, payload }) => {
  const profile = requireGameProfile(user);
  const runtimeRef = userRef.collection('runtime').doc('activeSession');
  const progressRef = userRef.collection('progress').doc('main');
  const [manifestDoc, runtimeDoc, progressDoc] = await Promise.all([
    publishedManifest(tx), tx.get(runtimeRef), tx.get(progressRef),
  ]);
  const manifest = manifestDoc.data();
  const gradeLevels = manifest.levelOrderByGrade[String(profile.grade)] ?? [];
  const levelIndex = gradeLevels.indexOf(payload.levelId);
  if (levelIndex < 0) fail('invalid-argument', 'INVALID_LEVEL');
  let expiredOldRef;
  if (runtimeDoc.exists && runtimeDoc.data().sessionId) {
    const oldRef = userRef.collection('sessions').doc(runtimeDoc.data().sessionId);
    const old = await tx.get(oldRef);
    if (old.exists && old.data().status === 'inProgress' && old.data().expiresAtMs > Date.now()) {
      fail('failed-precondition', 'SESSION_ACTIVE');
    }
    if (old.exists && old.data().status === 'inProgress') expiredOldRef = oldRef;
  }
  const progress = progressDoc.exists ? progressDoc.data() : {};
  if (levelIndex > 0 && (progress.bestStars?.[payload.levelId] ?? 0) < 2
      && (progress.bestStars?.[gradeLevels[levelIndex - 1]] ?? 0) < 2) {
    fail('permission-denied', 'LEVEL_LOCKED');
  }
  const ids = manifest.questionIdsByLevel[payload.levelId];
  if (!Array.isArray(ids) || ids.length < 6) fail('failed-precondition', 'CONTENT_NOT_READY');
  const attempt = progress.attempts?.[payload.levelId] ?? 0;
  const offset = attempt % 2 === 0 ? 0 : 2;
  const questionIds = manifest.questionTypes
    ? selectQuestionIds(ids, manifest.questionTypes, attempt)
    : ids.slice(offset, offset + 4);
  if (questionIds.length !== 4) fail('failed-precondition', 'CONTENT_NOT_READY');
  const questionRefs = questionIds.map((id) => manifestDoc.ref.collection('questions').doc(id));
  const questionDocs = await tx.getAll(...questionRefs);
  if (questionDocs.some((doc) => !doc.exists || doc.data().status !== 'published')) fail('failed-precondition', 'CONTENT_NOT_READY');
  if (new Set(questionDocs.map((doc) => doc.data().type)).size < 3) fail('failed-precondition', 'CONTENT_NOT_READY');
  if (expiredOldRef) tx.update(expiredOldRef, { status: 'expired' });
  const sessionId = randomUUID();
  const session = { sessionId, uid: account.uid, grade: profile.grade, levelId: payload.levelId,
    contentVersion: manifestDoc.id, questionIds, answers: {}, status: 'inProgress',
    expiresAtMs: Date.now() + 7 * 86400000, createdAt: FieldValue.serverTimestamp() };
  tx.create(userRef.collection('sessions').doc(sessionId), session);
  tx.set(runtimeRef, { sessionId, updatedAt: FieldValue.serverTimestamp() });
  tx.set(progressRef, { attempts: { ...(progress.attempts ?? {}), [payload.levelId]: attempt + 1 },
    updatedAt: FieldValue.serverTimestamp() }, { merge: true });
  return { ...publicSession(session), questions: questionDocs.map((doc) => doc.data()) };
});

export const getActiveSession = accountCommand('getActiveSession', (payload) => {
  if (!exactKeys(payload, [])) fail('invalid-argument', 'INVALID_REQUEST');
}, async ({ tx, user, userRef }) => {
  requireGameProfile(user);
  const runtime = await tx.get(userRef.collection('runtime').doc('activeSession'));
  if (!runtime.exists || !runtime.data().sessionId) return { session: null };
  const sessionDoc = await tx.get(userRef.collection('sessions').doc(runtime.data().sessionId));
  if (!sessionDoc.exists || sessionDoc.data().status !== 'inProgress') return { session: null };
  const session = sessionDoc.data();
  if (session.expiresAtMs <= Date.now()) {
    tx.update(sessionDoc.ref, { status: 'expired' });
    tx.delete(userRef.collection('runtime').doc('activeSession'));
    return { session: null };
  }
  const refs = session.questionIds.map((id) => getFirestore().collection('contentVersions').doc(session.contentVersion).collection('questions').doc(id));
  const questions = await tx.getAll(...refs);
  if (questions.some((doc) => !doc.exists)) fail('failed-precondition', 'CONTENT_NOT_READY');
  return { session: { ...publicSession(session), questions: questions.map((doc) => doc.data()) } };
});

async function getClassPosition(tx, userRef, profile, points) {
  const classmates = userRef.parent
    .where('grade', '==', profile.grade)
    .where('registrationStatus', 'in', gameRegistrationStates)
    .where('consentComplianceState', 'in', gameComplianceStates);
  const [ranked, ahead] = await Promise.all([
    tx.get(classmates.where('classRankingPoints', '>', 0).count()),
    points === 0 ? null : tx.get(classmates.where('classRankingPoints', '>', points).count()),
  ]);
  const previousPoints = profile.classRankingPoints ?? 0;
  // Profiles with older progress get their score on the first overview.
  if (previousPoints !== points) tx.update(userRef, { classRankingPoints: points });
  const participants = ranked.data().count - Number(previousPoints > 0) + Number(points > 0);
  const rank = ahead ? ahead.data().count - Number(previousPoints > points) + 1 : null;
  return { rank, participants };
}

export const getLearningOverview = accountCommand('getLearningOverview', (payload) => {
  if (!exactKeys(payload, [])) fail('invalid-argument', 'INVALID_REQUEST');
}, async ({ tx, user, userRef }) => {
  const profile = requireGameProfile(user);
  const progressRef = userRef.collection('progress').doc('main');
  const runtimeRef = userRef.collection('runtime').doc('activeSession');
  const [manifestDoc, progressDoc, runtimeDoc] = await Promise.all([
    publishedManifest(tx), tx.get(progressRef), tx.get(runtimeRef),
  ]);
  const levelOrder = manifestDoc.data().levelOrderByGrade[String(profile.grade)] ?? [];
  if (levelOrder.length === 0) fail('failed-precondition', 'CONTENT_NOT_READY');
  const progress = progressDoc.exists ? progressDoc.data() : {};
  const bestStars = Object.fromEntries(levelOrder.map((id) => [id, progress.bestStars?.[id] ?? 0]));
  const completedLevels = levelOrder.filter((id) => bestStars[id] >= 2).length;
  let activeSessionLevelId = null;
  if (runtimeDoc.exists && runtimeDoc.data().sessionId) {
    const activeDoc = await tx.get(userRef.collection('sessions').doc(runtimeDoc.data().sessionId));
    if (activeDoc.exists && activeDoc.data().status === 'inProgress'
        && activeDoc.data().expiresAtMs > Date.now()
        && levelOrder.includes(activeDoc.data().levelId)) {
      activeSessionLevelId = activeDoc.data().levelId;
    }
  }
  const totalXp = progress.totalXp ?? 0;
  const classPoints = classPointsForGrade(progress.bestStars, profile.grade);
  const classRanking = await getClassPosition(tx, userRef, profile, classPoints);
  return {
    contentVersion: manifestDoc.id,
    levelTitles: Object.fromEntries(levelOrder.filter((id) => manifestDoc.data().levelTitles?.[id])
      .map((id) => [id, manifestDoc.data().levelTitles[id]])),
    bestStars,
    availableLevelIds: levelOrder.filter((id, index) => id === activeSessionLevelId
      || bestStars[id] >= 2 || index === 0 || bestStars[levelOrder[index - 1]] >= 2),
    completedLevels,
    totalLevels: levelOrder.length,
    totalXp,
    classPoints,
    classRanking,
    explorerLevel: Math.floor(Math.sqrt(totalXp / 100)) + 1,
    activeSessionLevelId,
    nextLevelId: levelOrder.find((id) => bestStars[id] < 2) ?? null,
  };
});

export const submitAnswer = accountCommand('submitAnswer', (payload) => {
  if (!exactKeys(payload, ['sessionId', 'questionId', 'answer'])
      || typeof payload.sessionId !== 'string' || typeof payload.questionId !== 'string'
      || !payload.answer || typeof payload.answer !== 'object' || Array.isArray(payload.answer)) {
    fail('invalid-argument', 'INVALID_ANSWER');
  }
}, async ({ tx, user, userRef, payload }) => {
  requireGameProfile(user);
  const sessionRef = userRef.collection('sessions').doc(payload.sessionId);
  const runtimeRef = userRef.collection('runtime').doc('activeSession');
  const [sessionDoc, runtime] = await Promise.all([tx.get(sessionRef), tx.get(runtimeRef)]);
  if (!sessionDoc.exists || sessionDoc.data().status !== 'inProgress'
      || !runtime.exists || runtime.data().sessionId !== payload.sessionId) fail('failed-precondition', 'SESSION_NOT_ACTIVE');
  const session = sessionDoc.data();
  if (session.expiresAtMs <= Date.now()) fail('failed-precondition', 'SESSION_EXPIRED');
  if (!session.questionIds.includes(payload.questionId)) fail('invalid-argument', 'QUESTION_NOT_IN_SESSION');
  const prior = session.answers?.[payload.questionId];
  if (prior) return { questionId: payload.questionId, correct: prior.correct, alreadySubmitted: true };
  const index = session.questionIds.indexOf(payload.questionId);
  if (index > 0 && !session.answers?.[session.questionIds[index - 1]]) fail('failed-precondition', 'QUESTION_OUT_OF_ORDER');
  const contentRef = getFirestore().collection('contentVersions').doc(session.contentVersion).collection('questions').doc(payload.questionId);
  const keyId = Buffer.from(`${session.contentVersion}|${payload.questionId}`).toString('base64url');
  const [questionDoc, keyDoc] = await Promise.all([tx.get(contentRef), tx.get(getFirestore().collection('privateQuestionKeys').doc(keyId))]);
  if (!questionDoc.exists || !keyDoc.exists) fail('failed-precondition', 'CONTENT_NOT_READY');
  const question = questionDoc.data();
  const correct = evaluateAnswer(question.type, payload.answer, keyDoc.data().answer, question.payload);
  tx.update(sessionRef, { [`answers.${payload.questionId}`]: { correct, submittedAt: FieldValue.serverTimestamp() } });
  return { questionId: payload.questionId, correct, explanation: keyDoc.data().explanation, alreadySubmitted: false };
});

export const completeSession = accountCommand('completeSession', (payload) => {
  if (!exactKeys(payload, ['sessionId']) || typeof payload.sessionId !== 'string') fail('invalid-argument', 'INVALID_SESSION');
}, async ({ tx, user, userRef, payload }) => {
  const profile = requireGameProfile(user);
  const sessionRef = userRef.collection('sessions').doc(payload.sessionId);
  const progressRef = userRef.collection('progress').doc('main');
  const runtimeRef = userRef.collection('runtime').doc('activeSession');
  const [sessionDoc, progressDoc, runtime] = await Promise.all([tx.get(sessionRef), tx.get(progressRef), tx.get(runtimeRef)]);
  if (!sessionDoc.exists) fail('failed-precondition', 'SESSION_NOT_FOUND');
  const session = sessionDoc.data();
  if (session.status === 'completed') return session.result;
  if (session.expiresAtMs <= Date.now()) fail('failed-precondition', 'SESSION_EXPIRED');
  if (session.status !== 'inProgress' || !runtime.exists || runtime.data().sessionId !== payload.sessionId) fail('failed-precondition', 'SESSION_NOT_ACTIVE');
  if (session.questionIds.some((id) => !session.answers?.[id])) fail('failed-precondition', 'SESSION_INCOMPLETE');
  const questionRefs = session.questionIds.map((id) => getFirestore().collection('contentVersions').doc(session.contentVersion).collection('questions').doc(id));
  const questionDocs = await tx.getAll(...questionRefs);
  if (questionDocs.some((doc) => !doc.exists)) fail('failed-precondition', 'CONTENT_NOT_READY');
  const correctCount = session.questionIds.filter((id) => session.answers[id].correct).length;
  const stars = correctCount < 2 ? 0 : correctCount - 1;
  const progress = progressDoc.exists ? progressDoc.data() : {};
  const bestStars = { ...(progress.bestStars ?? {}) };
  bestStars[session.levelId] = Math.max(bestStars[session.levelId] ?? 0, stars);
  const focusEvidence = { ...(progress.focusEvidence ?? {}) };
  for (const questionDoc of questionDocs) {
    const question = questionDoc.data();
    const key = `${session.grade}|${question.outcomeCode}|${question.focusId}`;
    const prior = focusEvidence[key] ?? { seen: {}, status: 'notStarted' };
    const seen = { ...prior.seen };
    if (!Object.hasOwn(seen, question.id)) seen[question.id] = session.answers[question.id].correct;
    const sessionCorrect = questionDocs.filter((doc) => doc.data().focusId === question.focusId
      && session.answers[doc.id].correct).length;
    focusEvidence[key] = { seen, status: sessionCorrect >= 2 || prior.status === 'practicing' ? 'practicing' : 'introduced' };
  }
  const day = new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/Istanbul', year: 'numeric', month: '2-digit', day: '2-digit' }).format(new Date());
  const xpToday = progress.xpDay === day ? (progress.xpToday ?? 0) : 0;
  const levelCompletionsToday = progress.completionDay === day ? (progress.levelCompletionsToday ?? {}) : {};
  const earnedXp = (levelCompletionsToday[session.levelId] ?? 0) < 2
    ? Math.max(0, Math.min(120 - xpToday, 10 + 2 * correctCount)) : 0;
  const totalXp = (progress.totalXp ?? 0) + earnedXp;
  levelCompletionsToday[session.levelId] = (levelCompletionsToday[session.levelId] ?? 0) + 1;
  const result = { sessionId: payload.sessionId, levelId: session.levelId, correctCount, stars,
    bestStars: bestStars[session.levelId], earnedXp, totalXp,
    explorerLevel: Math.floor(Math.sqrt(totalXp / 100)) + 1 };
  tx.update(sessionRef, { status: 'completed', result, completedAt: FieldValue.serverTimestamp() });
  tx.set(progressRef, { bestStars, focusEvidence, xpDay: day, xpToday: xpToday + earnedXp,
    completionDay: day, levelCompletionsToday, totalXp,
    updatedAt: FieldValue.serverTimestamp() }, { merge: true });
  const points = classPointsForGrade(bestStars, profile.grade);
  if (profile.classRankingPoints !== points) tx.update(userRef, { classRankingPoints: points });
  tx.delete(runtimeRef);
  return result;
});

export const cancelSession = accountCommand('cancelSession', (payload) => {
  if (!exactKeys(payload, ['sessionId']) || typeof payload.sessionId !== 'string') fail('invalid-argument', 'INVALID_SESSION');
}, async ({ tx, user, userRef, payload }) => {
  requireGameProfile(user);
  const sessionRef = userRef.collection('sessions').doc(payload.sessionId);
  const runtimeRef = userRef.collection('runtime').doc('activeSession');
  const [sessionDoc, runtime] = await Promise.all([tx.get(sessionRef), tx.get(runtimeRef)]);
  if (!sessionDoc.exists) fail('failed-precondition', 'SESSION_NOT_FOUND');
  if (sessionDoc.data().status === 'cancelled') return { sessionId: payload.sessionId, cancelled: true };
  if (sessionDoc.data().status !== 'inProgress' || !runtime.exists || runtime.data().sessionId !== payload.sessionId) {
    fail('failed-precondition', 'SESSION_NOT_ACTIVE');
  }
  tx.update(sessionRef, { status: 'cancelled', cancelledAt: FieldValue.serverTimestamp() });
  tx.delete(runtimeRef);
  return { sessionId: payload.sessionId, cancelled: true };
});

// The child client uses a random bearer secret, separate from Firebase Auth.
export const studentRanking = onRequest({ region: 'europe-west1', maxInstances: 2 }, async (req, res) => {
  res.set('Cache-Control', 'no-store');
  const token = req.get('X-Student-Token')?.match(/^[0-9a-f]{64}$/)?.[0];
  if (req.method !== 'POST' || !token || !req.is('application/json') || req.rawBody.length > 12000) {
    return res.status(400).json({ error: 'INVALID_REQUEST' });
  }
  const tokenHash = digest(token);
  const pilot = Date.now() < Number(process.env.STUDENT_RANKING_PILOT_UNTIL_MS)
    && process.env.STUDENT_RANKING_PILOT_HASHES?.split(',').includes(tokenHash);
  if (process.env.FUNCTIONS_EMULATOR !== 'true' && process.env.STUDENT_RANKING_ENABLED !== 'true' && !pilot) {
    return res.status(503).json({ error: 'RANKING_DISABLED' });
  }
  const { action, grade, levelId, roundId, answers } = req.body ?? {};
  const db = getFirestore();
  const ref = db.collection(pilot ? 'studentRankPilotProfiles' : 'studentRankProfiles').doc(tokenHash);
  try {
    if (action === 'erase') {
      await ref.delete();
      return res.json({ erased: true });
    }
    if (!Number.isInteger(grade) || grade < 1 || grade > 5) {
      return res.status(400).json({ error: 'INVALID_GRADE' });
    }
    const result = await db.runTransaction(async (tx) => {
      const profile = (await tx.get(ref)).data() ?? {};
      const grades = profile.grades ?? {};
      const progress = grades[grade] ?? {};
      if (action === 'position') {
        const points = profile[`points${grade}`] ?? 0;
        const base = ref.parent.where(`points${grade}`, '>', 0);
        const [participants, ahead] = await Promise.all([
          tx.get(base.count()),
          points > 0 ? tx.get(ref.parent.where(`points${grade}`, '>', points).count()) : null,
        ]);
        return { points, participants: participants.data().count, rank: ahead ? ahead.data().count + 1 : null };
      }
      if (action === 'start') {
        const manifest = await publishedManifest(tx);
        const ids = manifest.data().questionIdsByLevel?.[levelId];
        if (typeof levelId !== 'string' || !manifest.data().levelOrderByGrade[grade]?.includes(levelId)
            || !ids || manifest.id !== latestContentVersion) fail('invalid-argument', 'INVALID_LEVEL');
        const existing = profile.round;
        if (existing?.grade === grade && existing.levelId === levelId && existing.expires > Date.now()) {
          return { roundId: existing.id, questionIds: existing.ids };
        }
        if (Date.now() - (profile.lastStart ?? 0) < 3000) fail('resource-exhausted', 'RETRY_LATER');
        const idsForRound = selectQuestionIds(ids, manifest.data().questionTypes, randomInt(ids.length));
        if (idsForRound.length !== 4) fail('failed-precondition', 'CONTENT_NOT_READY');
        const round = { id: randomUUID(), grade, levelId, ids: idsForRound, expires: Date.now() + 3600000 };
        tx.set(ref, { round, lastStart: Date.now() }, { merge: true });
        return { roundId: round.id, questionIds: round.ids };
      }
      if (action !== 'finish' || typeof roundId !== 'string') fail('invalid-argument', 'INVALID_REQUEST');
      if (profile.lastResult?.id === roundId) return profile.lastResult;
      const round = profile.round;
      if (!round || round.id !== roundId || round.grade !== grade || round.expires < Date.now()
          || !exactKeys(answers, round.ids)) fail('failed-precondition', 'INVALID_ROUND');
      const questions = db.collection('contentVersions').doc(latestContentVersion).collection('questions');
      const keys = db.collection('privateQuestionKeys');
      const snapshots = await tx.getAll(
        ...round.ids.map((id) => questions.doc(id)),
        ...round.ids.map((id) => keys.doc(Buffer.from(`${latestContentVersion}|${id}`).toString('base64url'))),
      );
      if (snapshots.some((doc) => !doc.exists)) fail('failed-precondition', 'CONTENT_NOT_READY');
      const correct = round.ids.filter((id, index) => {
        const item = snapshots[index].data();
        return evaluateAnswer(item.type, answers[id], snapshots[index + 4].data().answer, item.payload);
      }).length;
      const stars = Math.max(0, correct - 1);
      const nextProgress = { ...progress, [round.levelId]: Math.max(stars, progress[round.levelId] ?? 0) };
      const points = Object.values(nextProgress).reduce((total, value) => total + value, 0);
      const lastResult = { id: round.id, points };
      tx.set(ref, { grades: { ...grades, [grade]: nextProgress }, [`points${grade}`]: points, round: FieldValue.delete(), lastResult }, { merge: true });
      return lastResult;
    });
    return res.json(result);
  } catch (error) {
    const status = error instanceof HttpsError ? 400 : 503;
    return res.status(status).json({ error: 'RANKING_UNAVAILABLE' });
  }
});
