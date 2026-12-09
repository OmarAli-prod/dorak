// Run: node --test functions/alerts.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const { queueAlerts, alertText } = require('./alerts');

// Promotions arrive unclaimed, like doneMachine writes them.
const machine = (on, ...waiting) => ({
  occupant: on && { memberId: on, claimed: false },
  waiting: waiting.map((memberId) => ({ memberId })),
});

test('promotion alerts the new occupant and everyone who moved up', () => {
  assert.deepEqual(queueAlerts(machine('a', 'b', 'c'), machine('b', 'c')), [
    { memberId: 'b', place: 0, kind: 'turn' },
    { memberId: 'c', place: 1, kind: 'moved' },
  ]);
});

test('own joins, leaves and finishes are silent', () => {
  assert.deepEqual(queueAlerts(machine('a', 'b'), machine('a', 'b', 'me')), []);
  assert.deepEqual(queueAlerts(machine('a', 'me'), machine('a')), []);
  assert.deepEqual(queueAlerts(machine('a'), machine(null)), []);
  assert.deepEqual(queueAlerts(undefined, machine('a')), []);
});

test('someone leaving ahead moves the member up', () => {
  assert.deepEqual(queueAlerts(machine('a', 'b', 'c', 'me'), machine('a', 'c', 'me')), [
    { memberId: 'c', place: 1, kind: 'moved' },
    { memberId: 'me', place: 2, kind: 'moved' },
  ]);
});

test('taking a skipped turn yourself is silent; others still move up', () => {
  const before = machine('a', 'b', 'c');
  const after = { occupant: { memberId: 'b', claimed: true }, waiting: [{ memberId: 'c' }] };
  assert.deepEqual(queueAlerts(before, after), [{ memberId: 'c', place: 1, kind: 'moved' }]);
});

test('text names the machine and place', () => {
  assert.deepEqual(alertText({ kind: 'turn', place: 0 }, 'Bench Press'), {
    title: "It's your turn",
    body: "Bench Press is yours. Open Dorak and tap I'm here within 2 min.",
  });
  assert.equal(alertText({ kind: 'moved', place: 1 }, 'Bench Press').title, "You're next");
  assert.equal(alertText({ kind: 'moved', place: 3 }, 'Bench Press').title, "You're #3");
});
