import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const html = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');
test('expedition navigation keeps every existing section reachable and indicates the active page', async () => {
  assert.match(html, /id="expedition-nav"/);
  const { bindFieldPages } = await import('../public/field-pages.mjs');
  const pageNames = [...html.matchAll(/data-menu-page="([a-z]+)"/g)].map(m => m[1]);
  const names = [...html.matchAll(/data-menu-target="([a-z]+)"/g)].map(m => m[1]);
  assert.deepEqual([...new Set(pageNames)].sort(), [...names].sort());
  assert.equal(pageNames.length, 6);
  const buttons = names.map(name => Object.assign(new EventTarget(), { dataset: { menuTarget: name }, setAttribute(key, val) { this[key] = val; } }));
  const pages = pageNames.map(name => ({dataset:{menuPage:name}}));
  bindFieldPages(buttons, pages);
  for (const button of buttons) {
    button.dispatchEvent(new Event('click'));
    assert.deepEqual(pages.map(p => !p.hidden), pageNames.map(n => n === button.dataset.menuTarget));
    assert.deepEqual(buttons.map(b => b['aria-pressed']), buttons.map(b => String(b === button)));
  }
});
