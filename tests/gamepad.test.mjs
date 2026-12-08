import test from 'node:test';
import assert from 'node:assert/strict';
import { createGamepadInput, gamepadState } from '../public/ui/gamepad.mjs';

const padButtons = () => Array.from({ length: 16 }, () => ({ pressed: false, value: 0 }));

test('gamepadState maps standard buttons and the stick with a deadzone', () => {
  const buttons = padButtons();
  buttons[0].pressed = true;  // A
  buttons[12].pressed = true; // dpad atas
  const pad = { connected: true, buttons, axes: [0, 0] };
  assert.equal(gamepadState(pad), 16 | 1);

  pad.axes = [-0.8, 0.7];
  assert.equal(gamepadState(pad), 16 | 1 | 4 | 2, 'stick kiri+bawah menambah arah');

  pad.axes = [-0.2, 0.1];
  assert.equal(gamepadState(pad), 16 | 1, 'di dalam deadzone tidak menambah arah');

  assert.equal(gamepadState(null), 0);
  assert.equal(gamepadState({ connected: false }), 0);
});

test('createGamepadInput presses once and releases each bit', () => {
  const events = [];
  const gameInput = {
    press: (source, bit) => events.push(['press', source, bit]),
    release: source => events.push(['release', source]),
  };
  const buttons = padButtons();
  const navigatorRef = { getGamepads: () => [{ connected: true, buttons, axes: [0, 0] }] };
  const input = createGamepadInput({ gameInput, navigatorRef });

  buttons[0].pressed = true;
  input.poll();
  input.poll(); // tetap ditahan: tidak ada press kedua
  buttons[0].pressed = false;
  input.poll();

  assert.deepEqual(events, [
    ['press', 'pad:16', 16],
    ['release', 'pad:16'],
  ]);
});

test('gamepad drives menu navigation while a menu is open', () => {
  const events = [];
  const gameInput = { press() {}, release() {} };
  const buttons = padButtons();
  const navigatorRef = { getGamepads: () => [{ connected: true, buttons, axes: [0, 0] }] };
  const input = createGamepadInput({
    gameInput, navigatorRef, menuActive: () => true,
    onNavigate: key => events.push(key),
    onConfirm: () => events.push('confirm'),
    onCancel: () => events.push('cancel'),
  });
  const tap = index => { buttons[index].pressed = true; input.poll(); buttons[index].pressed = false; input.poll(); };
  tap(13); // dpad bawah
  tap(0);  // A
  tap(1);  // B
  assert.deepEqual(events, ['ArrowDown', 'confirm', 'cancel']);
});
