import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { integerScale, particleStep, postProcessSteps } from '../public/hd2d-demo.mjs';

test('the HD-2D prototype keeps integer scaling for crisp pixels', () => {
  assert.equal(integerScale(240, 960), 4);
  assert.equal(integerScale(240, 1000), 4);
  assert.equal(integerScale(480, 960), 2);
  assert.equal(integerScale(0, 960), 1);
  assert.equal(integerScale(240, 0), 1);
});

test('post-processing order is deterministic and every effect can be disabled', () => {
  assert.deepEqual(postProcessSteps({}), ['base', 'dof', 'bloom', 'grade', 'vignette', 'grain', 'particles']);
  assert.deepEqual(postProcessSteps({ bloom: false, grain: false }), ['base', 'dof', 'grade', 'vignette', 'particles']);
  assert.deepEqual(postProcessSteps({}, true), ['base', 'dof', 'bloom', 'grade', 'vignette', 'grain']);
  assert.deepEqual(postProcessSteps({ particles: false }, false), ['base', 'dof', 'bloom', 'grade', 'vignette', 'grain']);
});

test('reduced motion freezes particle drift', () => {
  assert.equal(particleStep(120, true), 0);
  assert.equal(particleStep(120, false), 120);
});

test('the prototype page is isolated and exposes the effect toggles', () => {
  const html = readFileSync(new URL('../public/hd2d-demo.html', import.meta.url), 'utf8');
  for (const id of ['view', 'fx-bloom', 'fx-dof', 'fx-grade', 'fx-vignette', 'fx-grain', 'fx-particles', 'fx-motion']) {
    assert.match(html, new RegExp(`id="${id}"`), id);
  }
  assert.match(html, /Prototipe terisolasi/);
});
