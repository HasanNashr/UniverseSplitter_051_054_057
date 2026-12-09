import assert from 'node:assert/strict';
import { readFileSync, existsSync } from 'node:fs';
import test from 'node:test';

const html = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');
const uiUrl = new URL('../public/party-ui.mjs', import.meta.url);
async function ui() {
  assert.ok(existsSync(uiUrl), 'the party UI module is missing');
  return import(uiUrl);
}

function rosterView() {
  return Array.from({ length: 4 }, () => {
    const hp = {};
    const meter = { removeAttribute(name) { delete this[name]; } };
    const attrs = new Map();
    return { hp, meter, attrs, dataset: {},
      querySelector(selector) { return selector === '.party-hp' ? hp : meter; },
      setAttribute(name, value) { attrs.set(name, value); },
      removeAttribute(name) { attrs.delete(name); },
    };
  });
}

test('roster reads actor and HP from the engine and clears active state between turns', async () => {
  const { createRoster } = await ui();
  let actor = 1;
  const cards = rosterView();
  const draw = createRoster(cards);
  const engine = {
    get_active_ally: () => actor,
    get_ally_hp: index => [24, 22, 0, 81][index],
    get_ally_max_hp: () => 80,
    get_battle_text: () => { throw Error('roster must not parse translated combat text'); },
  };
  draw(engine, true);
  assert.deepEqual(cards.map(card => card.attrs.get('aria-current')), [undefined, 'step', undefined, undefined]);
  assert.deepEqual(cards.map(card => card.hp.textContent), ['24/80 HP', '22/80 HP', 'KO', '80/80 HP']);
  assert.equal(cards[2].meter.value, 0);
  assert.equal(cards[2].dataset.state, 'down');
  actor = -1;
  draw(engine, true);
  assert.equal(cards[1].attrs.has('aria-current'), false);
  actor = 1;
  draw(engine, false);
  assert.equal(cards[1].attrs.has('aria-current'), false);
});

test('timing assist defaults off, applies on setup, and persists toggles', async () => {
  const { bindTimingAssist } = await ui();
  assert.equal(typeof bindTimingAssist, 'function', 'timing assist binding is missing');
  const control = new EventTarget();
  const storage = new Map();
  storage.getItem = storage.get.bind(storage);
  storage.setItem = storage.set.bind(storage);
  const calls = [];
  const engine = { set_timing_assist: enabled => calls.push(enabled) };
  const connect = bindTimingAssist(control, storage);
  assert.equal(control.checked, false);
  connect(engine);
  assert.deepEqual(calls, [false]);
  control.checked = true;
  control.dispatchEvent(new Event('change'));
  assert.deepEqual(calls, [false, true]);
  const restored = new EventTarget();
  bindTimingAssist(restored, storage)(engine);
  assert.equal(restored.checked, true);
  assert.deepEqual(calls, [false, true, true]);
});

test('timing assist remains usable when storage is blocked', async () => {
  const { bindTimingAssist } = await ui();
  const control = new EventTarget();
  const blocked = { getItem() { throw Error(); }, setItem() { throw Error(); } };
  const calls = [];
  const connect = bindTimingAssist(control, blocked);
  connect({ set_timing_assist: enabled => calls.push(enabled) });
  control.checked = true;
  control.dispatchEvent(new Event('change'));
  assert.deepEqual(calls, [false, true]);
  connect({});
  assert.equal(control.disabled, true);
});

test('quick taps survive until one simulation step and canceled taps do not fire', async () => {
  const { createGameInput } = await ui();
  assert.equal(typeof createGameInput, 'function', 'step-aware game input is missing');
  const input = createGameInput();
  input.press('pointer:1', 16);
  input.release('pointer:1');
  assert.equal(input.takeStep(), 16);
  assert.equal(input.takeStep(), 0);
  input.press('pointer:2', 32);
  input.release('pointer:2', true);
  assert.equal(input.takeStep(), 0);
});

test('held input is dropped at a phase change while released taps still fire once', async () => {
  const { createGameInput } = await ui();
  const input = createGameInput();
  input.press('key:Space', 16);
  assert.equal(input.takeStep(), 16);
  input.press('pointer:1', 32);
  input.dropHeld();
  assert.equal(input.takeStep(), 0, 'tahanan lama tidak boleh ikut ke fase berikutnya');
  input.press('pointer:2', 64);
  input.release('pointer:2');
  input.dropHeld();
  assert.equal(input.takeStep(), 64, 'ketukan yang sudah dilepas tetap dilayani sekali');
  assert.equal(input.takeStep(), 0);
});

test('keyboard and touch sources can hold the same action independently', async () => {
  const { createGameInput } = await ui();
  const input = createGameInput();
  input.press('key:Space', 16);
  input.press('pointer:1', 16);
  input.press('key:ArrowUp', 1);
  assert.equal(input.takeStep(), 17);
  input.release('pointer:1');
  input.release('key:ArrowUp');
  assert.equal(input.takeStep(), 16);
  input.clear();
  assert.equal(input.takeStep(), 0);
});

test('the live page links four distinct local SVG portraits in engine party order', () => {
  const portraits = [...html.matchAll(/class="party-portrait" src="(\.\/portraits\/([a-z]+)\.svg)"/g)];
  assert.deepEqual(portraits.map(match => match[2]), ['vektor', 'lina', 'bram', 'sari']);
  const artwork = portraits.map(match => readFileSync(new URL(`../public/${match[1]}`, import.meta.url), 'utf8'));
  assert.equal(new Set(artwork).size, 4);
  for (const svg of artwork) {
    assert.match(svg, /<svg\b[^>]*viewBox="0 0 128 120"/);
    assert.doesNotMatch(svg, /<(?:image|script|foreignObject)\b/);
  }
});

test('the live game connects roster, timing setting, and original WASM combat text', () => {
  assert.match(html, /type="checkbox" id="timing-assist"/);
  assert.match(html, /attachTimingAssist\(engine\)/);
  assert.match(html, /drawRoster\(engine, inBattle\)/);
  assert.match(html, /inBattle \? engine\.get_battle_text\(\)/);
  assert.match(html, /id="battle-text"/);
  assert.match(html, /href="\.\/game-ui\.css(?:\?[^"]+)?"/);
});

test('older engine bundles render unknown HP without inventing battle state', async () => {
  const { createRoster } = await ui();
  const cards = rosterView();
  createRoster(cards)({}, true);
  assert.ok(cards.every(card => card.hp.textContent === '— HP' && !card.attrs.has('aria-current') && card.meter.hidden));
});
