import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { hd2dSteps } from '../public/hd2d-field.mjs';

test('field post-processing keeps a deterministic order and respects reduced motion', () => {
  assert.deepEqual(hd2dSteps({}), ['base', 'dof', 'bloom', 'grade', 'vignette', 'grain']);
  assert.deepEqual(hd2dSteps({ bloom: false }, true), ['base', 'dof', 'grade', 'vignette']);
  assert.deepEqual(hd2dSteps({ dof: false, grade: false, vignette: false, bloom: false }), ['base', 'grain']);
});

test('the main page exposes the optional HD-2D toggle and wires it into the loop', () => {
  const html = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');
  assert.match(html, /id="hd2d-effects"/);
  assert.match(html, /from '\.\/hd2d-field\.mjs'/);
  assert.match(html, /applyHd2d\(ctx, view\.width, view\.height/);
});
