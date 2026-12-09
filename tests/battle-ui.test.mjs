import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import * as ui from '../public/party-ui.mjs';

const menu = {
  phase: 'menu', actor: 1, foe: 'Penjaga', hp: 40, max_hp: 70,
  ap: 2, bp: 2, boost: 1, break_gauge: 2, selected: 1,
  skills: [{ name: 'Bara', cost: 1 }, { name: 'Nyala Besar', cost: 3 }], order: [1, -1, 2],
};

function battleFixture() {
  const calls = [];
  const gameInput = ui.createGameInput();
  const engine = {
    state: menu,
    get_battle_ui() { return JSON.stringify(this.state); },
    select_battle_skill: index => calls.push(['select', index]),
    adjust_battle_boost: delta => calls.push(['boost', delta]),
  };
  return { calls, gameInput, engine, act: (command, index) => ui.runBattleCommand(engine, gameInput, command, index) };
}

test('the battle card reads structured skill, resource, and timeline data from WASM', () => {
  assert.equal(typeof ui.readBattleState, 'function', 'missing the structured WASM battle reader');
  const { engine } = battleFixture();
  assert.deepEqual(ui.readBattleState(engine), menu);
  engine.state = null;
  assert.equal(ui.readBattleState(engine), null);
  assert.equal(ui.readBattleState({}), null);
  assert.equal(ui.readBattleState({ get_battle_ui: () => 'bad JSON' }), null);
});

test('weakness icons stay hidden until the matching hit reveals them', () => {
  assert.equal(typeof ui.weaknessLabel, 'function', 'missing the weakness label helper');
  assert.equal(ui.weaknessLabel({ ...menu, weak: 3, revealed: 0 }), 'Serang ? · Berat ?');
  assert.equal(ui.weaknessLabel({ ...menu, weak: 3, revealed: 1, broken: true }), 'Serang ✓ · Berat ? · BREAK!');
  assert.equal(ui.weaknessLabel({ ...menu, weak: 0 }), '');
});

test('the battle card labels only active effects and shows their remaining turns', () => {
  assert.equal(ui.statusLabel(menu), '');
  assert.equal(ui.statusLabel({ ...menu, burn: 2, poison: 3 }), 'Bakar (2) · Racun (3)');
  assert.equal(ui.statusLabel({ ...menu, burn: 0, poison: 1 }), 'Racun (1)');
});

test('Boost shows the current cap against the hard limit', () => {
  assert.equal(ui.boostLabel({ boost: 0, bp: 1 }), 'Boost 0/1 · maks 3');
  assert.equal(ui.boostLabel({ boost: 2, bp: 5 }), 'Boost 2/3 · maks 3');
});

test('Boost controls explain why they are locked', () => {
  assert.match(ui.boostUnavailable({ boost: 3, bp: 5 }, 1), /maksimal/);
  assert.match(ui.boostUnavailable({ boost: 1, bp: 1 }, 1), /BP tidak cukup/);
  assert.equal(ui.boostUnavailable({ boost: 1, bp: 5 }, 1), '');
  assert.match(ui.boostUnavailable({ boost: 0, bp: 5 }, -1), /minimal/);
});

test('the victory reward is labelled from actual engine data and empty when there is none', () => {
  assert.equal(ui.rewardLabel({ coins: 5, jp: 2 }), 'Hadiah: 5 koin · 2 JP');
  assert.equal(ui.rewardLabel({ coins: 15, jp: 0 }), 'Hadiah: 15 koin');
  assert.equal(ui.rewardLabel(null), '');
  assert.equal(ui.rewardLabel({ coins: 0, jp: 0 }), '');
});

test('mouse skill selection previews a skill without spending a turn, then confirm taps A', () => {
  assert.equal(typeof ui.runBattleCommand, 'function', 'missing the mouse-to-engine command bridge');
  const { act, calls, gameInput, engine } = battleFixture();
  act('select', 0);
  assert.deepEqual(calls, [['select', 0]]);
  assert.equal(gameInput.takeStep(), 0);
  engine.state = { ...menu, selected: 0 };
  act('confirm');
  assert.equal(gameInput.takeStep(), 16);
  assert.equal(gameInput.takeStep(), 0);
});

test('Boost controls obey limits and only call WASM during an ally command turn', () => {
  assert.equal(typeof ui.runBattleCommand, 'function', 'missing the Boost command bridge');
  const { act, calls, engine } = battleFixture();
  act('boost-up');
  act('boost-down');
  engine.state = { ...menu, boost: 2 };
  act('boost-up');
  engine.state = { ...menu, boost: 0 };
  act('boost-down');
  engine.state = { ...menu, phase: 'player' };
  act('boost-up');
  assert.deepEqual(calls, [['boost', 1], ['boost', -1]]);
});

test('quick command taps go through the same input bits as keyboard actions, only in the intended phase', () => {
  assert.equal(typeof ui.runBattleCommand, 'function', 'missing the phase-gated battle inputs');
  const { act, gameInput, engine } = battleFixture();
  for (const [phase, command, bit] of [
    ['menu', 'attack', 32], ['menu', 'guard', 64], ['menu', 'confirm', 0],
    ['menu', 'elak', 0], ['strike', 'timing', 16], ['strike', 'confirm', 0],
    ['enemy', 'elak', 32], ['enemy', 'parry', 64], ['enemy', 'attack', 0],
    ['resolve', 'parry', 0], ['won', 'timing', 0],
  ]) {
    engine.state = { ...menu, phase };
    act(command);
    assert.equal(gameInput.takeStep(), bit, `${phase}/${command}`);
    assert.equal(gameInput.takeStep(), 0);
  }
});

test('skill captions show actual outcomes and explain unavailable actions', () => {
  const caption = preview => ui.skillCaption({ ...menu, preview }, ['Vektor', 'Lina']);
  assert.match(caption({ kind: 'damage', normal: 17, precise: 21 }), /AP tidak cukup.*17.*21/);
  assert.match(caption({ kind: 'heal', target: 1, amount: 3 }), /Lina.*3 HP/);
  assert.match(caption({ kind: 'heal', target: null, amount: 0 }), /Tidak ada rekan/);
  assert.match(caption({ kind: 'guard', normal: 11, guarded: 5 }), /11.*5/);
});

test('the live page initializes battle controls and provides a field-only modal menu', () => {
  const html = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');
  assert.match(html, /createBattleUI\(battlePanel,/);
  assert.match(html, /drawBattle\(engine, battleText\)/);
  assert.match(html, /<ol id="battle-order"/);
  assert.match(html, /<dialog[^>]+id="field-menu"/);
  assert.match(html, /if \(!engine \|\| engine\.is_battle\(\) \|\| fieldMenu\.open \|\| cutsceneEast\.busy\(\)\) return/);
  assert.match(html, /if \(!fieldMenu\.open\) \{\s*engine\.set_input/);
  assert.match(html, /KeyW: 1[\s\S]+KeyS: 2[\s\S]+KeyA: 4[\s\S]+KeyD: 8/);
  assert.doesNotMatch(html, /A \/ Spasi/, 'petunjuk menyesatkan: huruf A menggerakkan ke kiri');
  assert.match(html, /id="dlg-hint">.*class="keyboard-hint">Spasi \/ Enter/);
  assert.match(html, /id="dlg-hint">.*class="touch-hint">Tombol A/);
});

test('click and Enter/Space share one activation path with no double navigation', () => {
  const source = readFileSync(new URL('../public/party-ui.mjs', import.meta.url), 'utf8');
  assert.match(source, /const activate = button =>/);
  assert.match(source, /activate\(button\)/);
  assert.match(source, /activate\(focusedButton\)/);
  assert.doesNotMatch(source, /navigate\('select'[^)]*\);\s*\n\s*navigate\('confirm'\)/,
    'satu tekanan tidak boleh mengirim dua navigasi');
});

test('the live page taps battle keys and CSS keeps hidden battle panels closed', () => {
  const html = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');
  const css = readFileSync(new URL('../public/ui/battle-navigation.css', import.meta.url), 'utf8');
  assert.match(html, /BATTLE_TAP_KEYS/);
  assert.match(html, /gameInput\.release\(source\)/);
  assert.match(css, /#battle-panel\[hidden\][\s\S]*?display:\s*none\s*!important/);
});

test('victory notice appears once per battle and clears itself without taking focus', async t => {
  t.mock.timers.enable({ apis: ['setTimeout'] });
  const { createBattleFeedback } = await import('../public/battle-feedback.mjs');
  const layer = { replaceChildren() {} };
  const result = { hidden: true };
  const feedback = createBattleFeedback(layer, result);
  const engine = { is_battle: () => true, get_battle_ui: () => JSON.stringify({ hp: 3 }), get_ally_hp: () => 10 };
  feedback.step(engine);
  feedback.victory();
  assert.equal(result.hidden, false);
  assert.equal(result.tabIndex, undefined, 'notifikasi kemenangan tidak boleh menjadi fokus');
  t.mock.timers.tick(800);
  feedback.victory();
  t.mock.timers.tick(800);
  assert.equal(result.hidden, true, 'notifikasi kedua tidak boleh memperpanjang pesan');
});
