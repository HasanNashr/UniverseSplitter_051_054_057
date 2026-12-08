import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { typingStep } from '../public/dialogue.mjs';

test('dialogue text types out in steps and stops exactly at the end', () => {
  assert.deepEqual(typingStep('Halo', 0), { shown: 2, visible: 'Ha', done: false });
  assert.deepEqual(typingStep('Halo', 2), { shown: 4, visible: 'Halo', done: true });
  assert.deepEqual(typingStep('Halo', 9), { shown: 4, visible: 'Halo', done: true });
  assert.deepEqual(typingStep('', 0), { shown: 0, visible: '', done: true });
  assert.deepEqual(typingStep(null, 0), { shown: 0, visible: '', done: true });
});

test('the game page wires the typewriter and lets confirm reveal the rest of a line', () => {
  const html = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');
  assert.match(html, /from '\.\/dialogue\.mjs'/);
  assert.match(html, /typing\.shown = typing\.full\.length/);
  assert.match(html, /stopImmediatePropagation\(\)/);
});
