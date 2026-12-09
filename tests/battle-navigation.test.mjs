import test from 'node:test';
import assert from 'node:assert/strict';
import * as navigation from '../public/ui/battle-navigation.mjs';
import { createBattleUI } from '../public/party-ui.mjs';
import { readFileSync } from 'node:fs';

const menu = { phase: 'menu', actor: 0, selected: 0, ap: 2, foe: 'Penjaga',
  skills: [{ name: 'Tebas', cost: 1 }, { name: 'Bara', cost: 3 }],
  preview: { kind: 'damage', normal: 12, precise: 15 } };

test('skills require an explicit target confirmation before executing', () => {
  assert.equal(typeof navigation.createBattleNavigation, 'function');
  const nav = navigation.createBattleNavigation();
  nav.sync(menu);
  nav.send('skills', menu);
  assert.equal(nav.view.page, 'skills');
  assert.equal(nav.send('confirm', menu), null);
  assert.equal(nav.view.page, 'target');
  assert.deepEqual(nav.send('confirm', menu), { command: 'confirm' });
});

test('navigation cancels one level and resets on phase, actor and explicit reset', () => {
  const nav = navigation.createBattleNavigation();
  nav.send('skills', menu);
  nav.send('confirm', menu);
  nav.send('cancel', menu);
  assert.equal(nav.view.page, 'skills');
  nav.send('cancel', menu);
  assert.equal(nav.view.page, 'main');
  nav.send('skills', menu);
  nav.sync({ ...menu, actor: 1 });
  assert.equal(nav.view.page, 'main');
  nav.send('skills', menu);
  nav.sync({ ...menu, phase: 'enemy' });
  assert.equal(nav.view.page, 'main');
  nav.send('skills', menu);
  nav.reset();
  assert.deepEqual(nav.view, { page: 'main', cursor: 0 });
  assert.equal(nav.send('attack', null), null);
});

test('unaffordable and targetless skills cannot enter confirmation or execute', () => {
  const nav = navigation.createBattleNavigation();
  const costly = { ...menu, selected: 1 };
  nav.send('skills', costly);
  assert.equal(nav.send('confirm', costly), null);
  assert.equal(nav.view.page, 'skills');
  assert.match(navigation.skillUnavailable(costly), /AP tidak cukup/);
  const heal = { ...menu, preview: { kind: 'heal', target: null, amount: 0 } };
  assert.match(navigation.skillUnavailable(heal), /Tidak ada rekan/);
  nav.send('confirm', heal);
  assert.equal(nav.view.page, 'skills');
  const missing = { ...menu, preview: null };
  assert.match(navigation.skillUnavailable(missing), /Pratinjau/);
});

test('targets are the sole foe, automatic heal target, or self from engine preview', () => {
  assert.match(navigation.battleTargetLabel(menu), /Target: Penjaga.*12.*15/);
  const heal = { ...menu, preview: { kind: 'heal', target: 1, amount: 8 } };
  assert.match(navigation.battleTargetLabel(heal, ['Vektor', 'Lina']), /otomatis: Lina.*8 HP/);
  assert.match(navigation.battleTargetLabel({ ...menu, preview: { kind: 'guard', normal: 10, guarded: 5 } }, ['Vektor']), /Diri sendiri: Vektor.*10.*5/);
});

test('main cursor, skills cursor, quick actions and unavailable Items stay non-consuming until committed', () => {
  const nav = navigation.createBattleNavigation();
  nav.sync(menu);
  nav.send('next', menu);
  assert.equal(nav.view.cursor, 1);
  assert.equal(nav.send('confirm', menu), null);
  assert.equal(nav.view.page, 'skills');
  assert.deepEqual(nav.send('next', menu), { command: 'select', index: 1 });
  assert.deepEqual(nav.send('select', menu, 0), { command: 'select', index: 0 });
  assert.equal(nav.send('select', menu, 99), null);
  assert.deepEqual(nav.send('attack', menu), { command: 'attack' });
  assert.deepEqual(nav.send('guard', menu), { command: 'guard' });
  nav.send('items', menu);
  assert.equal(nav.view.page, 'items');
  assert.equal(nav.send('confirm', menu), null);
  assert.match(navigation.TONIC_BATTLE_REASON, /di luar pertarungan/);
});

test('battle renderer exposes capture-key and reset hooks without mounting a DOM', () => {
  assert.equal(typeof createBattleUI, 'function');
  const source = readFileSync(new URL('../public/party-ui.mjs', import.meta.url), 'utf8');
  assert.match(source, /drawBattle\.handleKey\s*=/);
  assert.match(source, /drawBattle\.reset\s*=/);
});

test('one button activation yields at most one action plan', () => {
  assert.equal(typeof navigation.activationFor, 'function');
  const state = { ...menu, selected: 1 };
  assert.deepEqual(navigation.activationFor({ command: 'select', index: 0, disabled: false }, state),
    { type: 'navigate', action: 'select', index: 0 });
  // Skill yang sudah terpilih membuka target, bukan memilih ulang.
  assert.deepEqual(navigation.activationFor({ command: 'select', index: 1, disabled: false }, state),
    { type: 'navigate', action: 'confirm' });
  assert.deepEqual(navigation.activationFor({ nav: 'confirm', disabled: false }, state),
    { type: 'navigate', action: 'confirm', index: undefined });
  assert.deepEqual(navigation.activationFor({ command: 'boost-up', disabled: false }, state),
    { type: 'command', command: 'boost-up' });
  assert.equal(navigation.activationFor({ command: 'select', index: 0, disabled: true }, state), null);
  assert.equal(navigation.activationFor({ command: 'select', disabled: false }, state), null);
});

test('the target page names the action and its cost and offers a way back', () => {
  assert.equal(navigation.battleActionLabel(menu), 'Tebas · 1 AP');
  assert.equal(navigation.battleActionLabel({ ...menu, selected: 9 }), '');
  assert.match(navigation.TARGET_BACK_HINT, /Esc.*skill/);
});

test('cancel returns focus to the chosen skill or command', () => {
  assert.equal(navigation.focusAfterCancel('target'), 'skill');
  assert.equal(navigation.focusAfterCancel('skills'), 'main');
  assert.equal(navigation.focusAfterCancel('items'), 'main');
  assert.equal(navigation.focusAfterCancel('main'), null);
});