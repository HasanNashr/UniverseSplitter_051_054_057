import test from 'node:test';
import assert from 'node:assert/strict';
import { createScore, musicPreference, volumePreference } from '../public/audio.mjs';

// MIDI -> Hz, sama dengan rumus di public/audio.mjs.
const FREQ = note => 440 * 2 ** ((note - 69) / 12);
const close = (actual, expected, label) =>
  assert.ok(Math.abs(actual - expected) < 1e-9, `${label}: ${actual} != ${expected}`);

// Tone palsu deterministik: mencatat setiap nada dan setiap pembatalan (fade).
function rig() {
  const notes = [];
  const score = createScore((...args) => {
    const note = { args, cancelled: [] };
    notes.push(note);
    return (fade = 0) => { note.cancelled.push(fade); };
  });
  const tick = (time, scene = 'field', victory = false, region = 0) => score.tick(time, scene, victory, region);
  return { notes, score, tick };
}

// Storage tiruan seperti localStorage: nilai hilang mengembalikan null.
function memoryStore(initial = {}) {
  const values = new Map(Object.entries(initial));
  return {
    values,
    getItem: key => (values.has(key) ? values.get(key) : null),
    setItem: (key, value) => { values.set(key, String(value)); },
  };
}
const blockedStore = { getItem() { throw new Error('blocked'); }, setItem() { throw new Error('blocked'); } };

test('silent until opted in; switches arrangement without a backlog after a stall', () => {
  const { notes, score, tick } = rig();
  tick(0); assert.equal(notes.length, 0);
  score.enable(true); tick(1); const field = notes.slice();
  assert.ok(field.length); tick(1.01); assert.equal(notes.length, field.length);
  tick(1.02, 'battle'); assert.ok(field.every(n => n.cancelled.length));
  assert.notDeepEqual(notes.slice(field.length).map(n=>n.args), field.map(n=>n.args));
  const count = notes.length; tick(500, 'battle'); assert.ok(notes.length - count <= 3);
  score.stop(); assert.ok(notes.slice(count).every(n => n.cancelled.length));
});

test('victory leaves room for the original effect and returns to field only after its final note', () => {
  const { notes, score, tick } = rig(); score.enable(true); tick(0, 'field', true);
  assert.ok(notes.length >= 4); const count = notes.length;
  assert.ok(notes.every(n => n.args[4] >= .36 && n.args[4] + n.args[1] < 3));
  tick(.8); assert.equal(notes.length, count); tick(3); assert.ok(notes.length > count);
  score.enable(false); tick(6, 'field', true); assert.ok(notes.at(-1).cancelled.length);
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

test('music preference persists on and off across instances', () => {
  const store = memoryStore();
  assert.equal(musicPreference(store).get(), false);
  musicPreference(store).set(true);
  assert.equal(store.values.get('vv.music.v1'), 'on');
  assert.equal(musicPreference(store).get(), true);
  musicPreference(store).set(false);
  assert.equal(store.values.get('vv.music.v1'), 'off');
  assert.equal(musicPreference(store).get(), false);

  assert.equal(musicPreference(memoryStore({ 'vv.music.v1': 'on' })).get(), true);
  assert.equal(musicPreference(memoryStore({ 'vv.music.v1': 'bukan' })).get(), false);
  assert.equal(musicPreference(undefined).get(), false);
});

test('music and sfx volumes are independent, clamped, and persist per key', () => {
  const store = memoryStore();
  const music = volumePreference(store, 'vv.music-volume.v1', 1);
  const sfx = volumePreference(store, 'vv.sfx-volume.v1', 1);
  const master = volumePreference(store);
  assert.equal(music.get(), 1);
  assert.equal(sfx.get(), 1);
  assert.equal(master.get(), 0.8);

  music.set(0.3); sfx.set(0.9); master.set(0.5);
  assert.equal(music.get(), 0.3);
  assert.equal(sfx.get(), 0.9);
  assert.equal(master.get(), 0.5);
  assert.equal(store.values.get('vv.music-volume.v1'), '0.3');
  assert.equal(store.values.get('vv.sfx-volume.v1'), '0.9');
  assert.equal(store.values.get('vv.volume.v1'), '0.5');

  // Muat ulang halaman: instance baru membaca tiap kunci secara terpisah.
  assert.equal(volumePreference(store, 'vv.music-volume.v1', 1).get(), 0.3);
  assert.equal(volumePreference(store, 'vv.sfx-volume.v1', 1).get(), 0.9);
  assert.equal(volumePreference(store).get(), 0.5);

  music.set(-2); assert.equal(music.get(), 0);
  music.set(5); assert.equal(music.get(), 1);
  sfx.set('0.25'); assert.equal(sfx.get(), 0.25);
});

test('volume preference falls back for corrupt storage and keeps working when storage is blocked', () => {
  const store = memoryStore({ 'vv.music-volume.v1': 'bukan angka', 'vv.sfx-volume.v1': '2' });
  assert.equal(volumePreference(store, 'vv.music-volume.v1', 1).get(), 1);
  assert.equal(volumePreference(store, 'vv.sfx-volume.v1', 1).get(), 1);
  store.values.set('vv.sfx-volume.v1', '-1');
  assert.equal(volumePreference(store, 'vv.sfx-volume.v1', 1).get(), 0);
  store.values.set('vv.music-volume.v1', '0');
  assert.equal(volumePreference(store, 'vv.music-volume.v1', 1).get(), 0);

  const blocked = volumePreference(blockedStore, 'vv.music-volume.v1', 1);
  assert.equal(blocked.get(), 1);
  blocked.set(0.4);
  assert.equal(blocked.get(), 0.4);

  // Tanpa storage sama sekali: preferensi tetap hidup selama sesi.
  const session = volumePreference(undefined, 'vv.sfx-volume.v1', 1);
  assert.equal(session.get(), 1);
  session.set(0.6);
  assert.equal(session.get(), 0.6);
});

test('mute stops every sounding voice and schedules nothing until re-enabled', () => {
  const { notes, score, tick } = rig();
  score.enable(true);
  tick(0, 'battle');
  const playing = notes.slice();
  assert.ok(playing.length > 0);
  assert.ok(playing.every(n => n.cancelled.length === 0));

  score.enable(false);
  assert.ok(playing.every(n => n.cancelled.length === 1 && n.cancelled[0] === 0));
  const muted = notes.length;
  tick(1, 'battle'); tick(2, 'field');
  assert.equal(notes.length, muted);

  score.enable(true);
  tick(3, 'field');
  const resumed = notes.slice(muted);
  // Bar field baru dengan gain penuh, bukan sisa langkah battle atau ekor fade.
  assert.deepEqual(resumed.map(n => n.args[0]), [FREQ(50), FREQ(50), FREQ(74)]);
  assert.equal(resumed[0].args[3], 0.017);
});

test('field to battle crossfades the old voices and restarts the battle at step zero', () => {
  const { notes, score, tick } = rig();
  score.enable(true);
  tick(0); // field step 0
  const field = notes.slice();
  assert.deepEqual(field.map(n => n.args[0]), [FREQ(50), FREQ(50), FREQ(74)]);

  tick(0.5, 'battle');
  assert.ok(field.every(n => n.cancelled.length === 1 && n.cancelled[0] === 0.25));
  const battle = notes.slice(field.length);
  assert.deepEqual(battle.map(n => n.args[0]), [FREQ(50), FREQ(62)]);
  assert.ok(battle.every(n => n.args[2] === 'triangle'));
  close(battle[0].args[3], 0.025 * 0.15, 'battle root fades in');
  close(battle[1].args[3], 0.027 * 0.15, 'battle call fades in');

  let before = notes.length;
  tick(0.67, 'battle'); // ketukan berikutnya
  let fresh = notes.slice(before);
  assert.deepEqual(fresh.map(n => n.args[0]), [FREQ(69)]);
  close(fresh[0].args[3], 0.027 * (0.15 + 0.17 / 0.3), 'fade-in progresses');

  tick(0.84, 'battle'); // step 2: nada dasar + kuint
  before = notes.length;
  tick(1.01, 'battle'); // 0.51 dtk setelah transisi: fade selesai
  fresh = notes.slice(before);
  assert.deepEqual(fresh.map(n => n.args[0]), [FREQ(67)]);
  close(fresh[0].args[3], 0.027, 'full gain after the crossfade');
});

test('battle back to field restarts the field theme with the region drone', () => {
  const { notes, score, tick } = rig();
  score.enable(true);
  tick(0, 'battle');
  const battle = notes.slice();
  tick(0.2, 'field', false, 3);
  assert.ok(battle.every(n => n.cancelled.length === 1 && n.cancelled[0] === 0.25));

  const field = notes.slice(battle.length);
  assert.deepEqual(field.map(n => n.args[0]), [FREQ(53), FREQ(50), FREQ(74)]);
  assert.deepEqual(field[0].args.slice(1, 4), [2.4, 'sine', 0.017 * 0.15]);
  assert.equal(field[1].args[1], 0.81); // nada dasar field panjang
  assert.equal(field[2].args[2], 'sine'); // panggilan field memakai sine

  let count = notes.length;
  tick(0.52, 'field', false, 3); // step 1: istirahat
  assert.equal(notes.length, count);

  count = notes.length;
  tick(0.84, 'field', false, 3); // step 2: panggilan
  assert.deepEqual(notes.slice(count).map(n => n.args[0]), [FREQ(81)]);
  close(notes[count].args[3], 0.023, 'field call at full gain');
});

test('region drone follows the map and falls back for unknown regions', () => {
  for (const [region, note] of [[3, 53], [7, 41], [8, 50], [-1, 50], [undefined, 50]]) {
    const { notes, score, tick } = rig();
    score.enable(true);
    tick(0, 'field', false, region);
    assert.equal(notes[0].args[0], FREQ(note), `region ${region}`);
  }
});

test('a repeated tick at the same audio time schedules nothing twice', () => {
  const { notes, score, tick } = rig();
  score.enable(true);
  tick(1, 'field');
  const count = notes.length;
  tick(1, 'field');
  assert.equal(notes.length, count);
});

test('rapid scene changes do not cancel an already faded voice twice', () => {
  const { notes, score, tick } = rig();
  score.enable(true);
  tick(0); // bar field
  const field = notes.slice();
  tick(0.1, 'battle');
  tick(0.2, 'field'); // kembali sebelum fade field selesai
  assert.deepEqual(field.map(n => n.cancelled), [[0.25], [0.25], [0.25]]);
});

test('a held victory flag answers once instead of restarting the fanfare every frame', () => {
  const { notes, score, tick } = rig();
  score.enable(true);
  tick(0, 'battle', true);
  const fanfare = notes.slice();
  assert.equal(fanfare.length, 5);

  tick(0.016, 'battle', true); // frame berikutnya, flag masih menyala
  assert.equal(notes.length, fanfare.length);
  assert.ok(fanfare.every(n => n.cancelled.length === 0));

  tick(2, 'battle', true); // jawaban selesai: musik battle kembali
  assert.ok(notes.length > fanfare.length);

  tick(2.1, 'battle', false); // flag padam
  const before = notes.length;
  tick(2.2, 'battle', true); // kemenangan baru memainkan gending lagi
  assert.equal(notes.length - before, 5);
});
