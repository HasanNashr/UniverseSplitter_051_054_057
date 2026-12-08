import test from 'node:test';
import assert from 'node:assert/strict';
import { UI_CUES, playCue } from '../public/ui/ui-sounds.mjs';

test('every UI cue is a non-empty list of notes', () => {
  const names = Object.keys(UI_CUES);
  assert.ok(names.includes('confirm') && names.includes('back') && names.includes('quest'));
  for (const [name, notes] of Object.entries(UI_CUES)) {
    assert.ok(Array.isArray(notes) && notes.length > 0, `${name} harus punya nada`);
    for (const note of notes) {
      assert.equal(note.length, 5, `${name}: [freq, dur, type, vol, delay]`);
      assert.ok(note[0] > 0 && note[1] > 0);
    }
  }
});

test('playCue ensures audio and schedules every note through tone', () => {
  const calls = [];
  let ensured = 0;
  const ok = playCue('confirm', (...args) => calls.push(args), () => { ensured += 1; });
  assert.equal(ok, true);
  assert.equal(ensured, 1);
  assert.equal(calls.length, UI_CUES.confirm.length);
  assert.deepEqual(calls[0], UI_CUES.confirm[0]);

  assert.equal(playCue('tidak-ada', () => {}), false);
  assert.equal(playCue('confirm', null), false);
});
