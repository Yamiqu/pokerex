import assert from 'node:assert/strict';
import test from 'node:test';
import {addOlderTurns, refreshTurns} from '../src/history.ts';

const turn = (n) => ({id: 'row-' + n, items: []});
const rows = (start, end) => Array.from({length: end - start + 1}, (_, i) => turn(start + i));
const ids = (values) => values.map((v) => v.id);
const item = (id, text = id) => ({id, type: 'agentMessage', text});

test('57 displayed turns keep their rows and positions on a fully overlapping page', () => {
  const live = rows(1, 57);
  const overlap = rows(47, 57);
  assert.equal(addOlderTurns(live, overlap), live);
  assert.equal(addOlderTurns(live, []), live);
});

test('partial overlap, repeated IDs and repeated pages only insert missing rows', () => {
  const current = rows(11, 18);
  const anchor = current[3];
  const page = [...rows(4, 8), ...rows(8, 14)];
  const expanded = addOlderTurns(current, page);
  assert.deepEqual(ids(expanded), ids(rows(4, 18)));
  assert.equal(expanded.indexOf(anchor), current.indexOf(anchor) + 7);
  assert.equal(addOlderTurns(expanded, page), expanded);
});

test('cursor boundary inserts disjoint pages between previously viewed live windows', () => {
  const first = rows(1, 3),
    newer = rows(13, 15);
  const displayed = refreshTurns(first, newer);
  const gap = addOlderTurns(displayed, rows(9, 12), newer[0].id);
  assert.deepEqual(ids(gap), ids([...first, ...rows(9, 15)]));
  assert.deepEqual(ids(addOlderTurns(gap, rows(3, 8), turn(9).id)), ids(rows(1, 15)));
});

test('late older response and live refresh commute and keep the updated items and diff', () => {
  const draft = {...turn(5), items: [item('answer', 'partial')]};
  const live = [...rows(3, 4), draft];
  const updated = {
    ...turn(5),
    items: [item('question'), item('answer', 'final'), item('tool')],
    diff: '+new',
  };
  const next = [turn(4), updated, turn(6)];
  const older = [...rows(1, 4), draft];
  const a = refreshTurns(addOlderTurns(live, older), next);
  const b = addOlderTurns(refreshTurns(live, next), older);
  assert.deepEqual(a, b);
  assert.deepEqual(ids(a), ids(rows(1, 6)));
  assert.equal(b[4], updated);
  assert.deepEqual(ids(b[4].items), ['question', 'answer', 'tool']);
});

test('a refresh adopts authoritative snapshot order including items and retains the older prefix', () => {
  const cached = [turn(1), turn(3), turn(2)];
  const fresh = [
    {...turn(2), items: [item('user'), item('tool'), item('answer')]},
    turn(3),
    turn(4),
  ];
  const got = refreshTurns(cached, fresh);
  assert.deepEqual(got, [cached[0], ...fresh]);
  assert.equal(got[1], fresh[0]);
  assert.deepEqual(refreshTurns(got, []), got);
});

test('per-target reading keys isolate devices, windows, runs, threads, stamps and views', async () => {
  const {readingKey} = await import('../src/types.ts');
  const {atLatest, locateRow, restoreY} = await import('../src/reading.ts');
  const t = {session: 'session', block: 'A', run: 'run', thread: 'thread', stamp: 'stamp'};
  const boxes = new Map([
    ['older', {y: 0, height: 140}],
    ['reading', {y: 145, height: 220}],
  ]);
  const pos = locateRow(186, boxes);
  assert.deepEqual(pos, {follow: false, y: 186, turn: 'reading', within: 41});
  const saved = new Map([
    [readingKey('mac', t, 'chat'), pos],
    [readingKey('mac', t, 'grid'), {x: 342, y: 505}],
  ]);
  for (const field of Object.keys(t)) {
    assert.equal(saved.get(readingKey('mac', {...t, [field]: 'other'}, 'chat')), undefined);
  }
  assert.equal(saved.get(readingKey('other mac', t, 'chat')), undefined);
  const returned = saved.get(readingKey('mac', {...t}, 'chat'));
  boxes.set('reading', {y: 545, height: 220});
  assert.equal(restoreY(returned, boxes), 586);
  assert.equal(restoreY(returned, new Map()), 186);
  assert.deepEqual(saved.get(readingKey('mac', {...t}, 'grid')), {x: 342, y: 505});
  assert.equal(atLatest.follow, true);
});
