import test from 'node:test';
import assert from 'node:assert/strict';
import { createScore, musicPreference } from '../public/audio.mjs';

function rig() {
  const notes = [];
  const score = createScore((...args) => { const n = { args, stopped: false }; notes.push(n); return () => { n.stopped = true; }; });
  const tick = (time, scene = 'field', victory = false) => score.tick(time, scene, victory);
  return { notes, score, tick };
}

test('silent until opted in; switches arrangement without a backlog after a stall', () => {
  const { notes, score, tick } = rig();
  tick(0); assert.equal(notes.length, 0);
  score.enable(true); tick(1); const field = notes.slice();
  assert.ok(field.length); tick(1.01); assert.equal(notes.length, field.length);
  tick(1.02, 'battle'); assert.ok(field.every(n => n.stopped));
  assert.notDeepEqual(notes.slice(field.length).map(n=>n.args), field.map(n=>n.args));
  const count = notes.length; tick(500, 'battle'); assert.ok(notes.length - count <= 3);
  score.stop(); assert.ok(notes.slice(count).every(n=>n.stopped));
});

test('victory leaves room for the original effect and returns to field only after its final note', () => {
  const { notes, score, tick } = rig(); score.enable(true); tick(0, 'field', true);
  assert.ok(notes.length >= 4); const count = notes.length;
  assert.ok(notes.every(n => n.args[4] >= .36 && n.args[4] + n.args[1] < 3));
  tick(.8); assert.equal(notes.length, count); tick(3); assert.ok(notes.length > count);
  score.enable(false); tick(6, 'field', true); assert.ok(notes.at(-1).stopped);
});

test('music preference defaults off and tolerates blocked storage', () => {
  const broken = { getItem(){throw Error();}, setItem(){throw Error();} };
  const pref = musicPreference(broken); assert.equal(pref.get(), false); pref.set(true); assert.equal(pref.get(), true);
  const values = new Map(); const store = {getItem:k=>values.get(k),setItem:(k,v)=>values.set(k,v)};
  musicPreference(store).set(true); assert.equal(musicPreference(store).get(), true);
});

test('volume preference clamps values, persists, and survives blocked storage', async () => {
  const { volumePreference } = await import('../public/audio.mjs');
  const broken = { getItem(){ throw Error(); }, setItem(){ throw Error(); } };
  const empty = volumePreference(broken);
  assert.equal(empty.get(), 0.8);
  empty.set(0.35);
  assert.equal(empty.get(), 0.35);
  const values = new Map();
  const store = { getItem: key => values.get(key), setItem: (key, value) => values.set(key, value) };
  volumePreference(store).set(2);
  assert.equal(volumePreference(store).get(), 1);
  values.set('vv.volume.v1', 'bukan angka');
  assert.equal(volumePreference(store).get(), 0.8);
});
