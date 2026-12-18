import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { readFileSync } from 'node:fs';

const pilot = process.argv[2] === '--production-pilot';
assert.equal(process.env.GCLOUD_PROJECT, pilot ? 'matematik-evreni-dev' : 'demo-matematik-evreni');
const endpoint = pilot
  ? 'https://europe-west1-matematik-evreni-dev.cloudfunctions.net/studentRanking'
  : 'http://127.0.0.1:5001/demo-matematik-evreni/europe-west1/studentRanking';
const keys = new Map(JSON.parse(readFileSync('build/content/2026.11.1/private.json', 'utf8'))
  .map(({ questionId, answer }) => [questionId, answer.acceptedValuesByBlank
    ? { valuesByBlank: Object.fromEntries(Object.entries(answer.acceptedValuesByBlank).map(([id, values]) => [id, values[0]])) }
    : answer]));
const [first, second] = pilot
  ? JSON.parse(readFileSync(process.argv[3], 'utf8'))
  : [randomBytes(32).toString('hex'), randomBytes(32).toString('hex')];
async function command(token, action, data = {}, status = 200) {
  const reply = await fetch(endpoint, {
    method: 'POST',
    headers: { 'content-type': 'application/json', 'x-student-token': token },
    body: JSON.stringify({ action, ...data }),
  });
  assert.equal(reply.status, status, action);
  return reply.json();
}
const grade = 1;
try {
  if (pilot) await command(randomBytes(32).toString('hex'), 'position', { grade }, 503);
  assert.deepEqual(await command(first, 'position', { grade }), { points: 0, rank: null, participants: 0 });
  await command(first, 'finish', { grade, roundId: 'fabricated', points: 9999 }, 400);

  const firstRound = await command(first, 'start', { grade, levelId: 'g1_numbers_l04' });
  const secondRound = await command(second, 'start', { grade, levelId: 'g1_numbers_l04' });
  const proof = {
    grade,
    roundId: firstRound.roundId,
    answers: Object.fromEntries(firstRound.questionIds.map((id) => [id, keys.get(id)])),
  };
  await command(second, 'finish', proof, 400);
  assert.equal((await command(first, 'finish', proof)).points, 3);
  assert.equal((await command(first, 'finish', proof)).points, 3);
  const secondAnswers = Object.fromEntries(secondRound.questionIds.map((id, index) => [id, index < 2 ? keys.get(id) : {}]));
  assert.equal((await command(second, 'finish', { grade, roundId: secondRound.roundId, answers: secondAnswers })).points, 1);
  assert.deepEqual(await command(second, 'position', { grade }), { points: 1, rank: 2, participants: 2 });
  assert.deepEqual(await command(first, 'position', { grade: 2 }), { points: 0, rank: null, participants: 0 });
  await command(first, 'erase');
  assert.deepEqual(await command(second, 'position', { grade }), { points: 1, rank: 1, participants: 1 });
  await command(first, 'erase');
  console.log('STUDENT RANKING PASS');
} finally {
  await Promise.all([command(first, 'erase'), command(second, 'erase')]);
}
