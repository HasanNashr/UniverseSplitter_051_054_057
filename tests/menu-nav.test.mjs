import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { bindMenuNav, rovingIndex } from '../public/ui/menu-nav.mjs';

test('rovingIndex cycles a menu in both directions', () => {
  assert.equal(rovingIndex(0, 4, 'ArrowDown'), 1);
  assert.equal(rovingIndex(3, 4, 'ArrowDown'), 0);
  assert.equal(rovingIndex(0, 4, 'ArrowUp'), 3);
  assert.equal(rovingIndex(2, 4, 'ArrowRight'), 3);
  assert.equal(rovingIndex(2, 4, 'ArrowLeft'), 1);
  assert.equal(rovingIndex(2, 4, 'Enter'), 2);
});

test('rovingIndex handles empty lists and focus entry', () => {
  assert.equal(rovingIndex(0, 0, 'ArrowDown'), -1);
  assert.equal(rovingIndex(-1, 4, 'ArrowDown'), 0);
  assert.equal(rovingIndex(-1, 4, 'ArrowUp'), 3);
  assert.equal(rovingIndex(1, 4, 'Home'), 0);
  assert.equal(rovingIndex(1, 4, 'End'), 3);
});

test('bindMenuNav is safe without a container', () => {
  assert.equal(typeof bindMenuNav(null), 'function');
});

test('the field menu navigation is wired to the menu navigator', () => {
  const html = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');
  assert.match(html, /bindMenuNav/);
  assert.match(html, /expedition-nav/);
});
