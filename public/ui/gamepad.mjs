// Input gamepad standar (layout "standard") untuk Vector Valley.

// Tombol gamepad -> bit input WASM (1 atas, 2 bawah, 4 kiri, 8 kanan,
// 16 A, 32 B, 64 P, 128 lari).
export const GAMEPAD_BUTTONS = Object.freeze({
  0: 16,  // A -> aksi
  1: 32,  // B -> serang/elak
  2: 64,  // X -> jaga/parry
  3: 128, // Y -> lari
  12: 1,  // dpad atas
  13: 2,  // dpad bawah
  14: 4,  // dpad kiri
  15: 8,  // dpad kanan
});

export const GAMEPAD_DEADZONE = 0.45;

// Bitmask dari satu gamepad (atau 0 bila tidak ada / terputus).
export function gamepadState(pad, deadzone = GAMEPAD_DEADZONE) {
  if (!pad || pad.connected === false) return 0;
  let mask = 0;
  const buttons = pad.buttons ?? [];
  for (const [index, bit] of Object.entries(GAMEPAD_BUTTONS)) {
    const button = buttons[Number(index)];
    if (button && (button.pressed || button.value > 0.5)) mask |= bit;
  }
  const [ax = 0, ay = 0] = pad.axes ?? [];
  if (ax <= -deadzone) mask |= 4;
  if (ax >= deadzone) mask |= 8;
  if (ay <= -deadzone) mask |= 1;
  if (ay >= deadzone) mask |= 2;
  return mask;
}

/**
 * Jembatani gamepad ke createGameInput lewat sumber terpisah per bit.
 * Polling memakai setInterval supaya tidak bergantung pada rAF yang bisa
 * di-throttle saat tab tidak aktif.
 */
export function createGamepadInput({
  gameInput,
  navigatorRef = globalThis.navigator,
  intervalMs = 33,
  menuActive = () => false,
  onNavigate = () => {},
  onConfirm = () => {},
  onCancel = () => {},
} = {}) {
  let timer = null;
  let previous = 0;
  const directions = [[1, 'ArrowUp'], [2, 'ArrowDown'], [4, 'ArrowLeft'], [8, 'ArrowRight']];
  function poll() {
    const pads = navigatorRef?.getGamepads?.() ?? [];
    const pad = [...pads].find(item => item && item.connected) ?? null;
    const mask = gamepadState(pad);
    const changed = mask ^ previous;
    for (let bit = 1; bit <= 128; bit <<= 1) {
      if (!(changed & bit)) continue;
      if (mask & bit) gameInput?.press?.(`pad:${bit}`, bit);
      else gameInput?.release?.(`pad:${bit}`);
    }
    // Di menu, tombol yang sama berpindah fokus/aksi alih-alih menggerakkan pemain.
    if (changed && menuActive()) {
      for (const [bit, key] of directions) {
        if ((changed & bit) && (mask & bit)) onNavigate(key);
      }
      if ((changed & 16) && (mask & 16)) onConfirm();
      if ((changed & 32) && (mask & 32)) onCancel();
    }
    previous = mask;
    return mask;
  }
  return {
    poll,
    start() {
      if (timer === null) timer = setInterval(poll, intervalMs);
    },
    stop() {
      if (timer !== null) {
        clearInterval(timer);
        timer = null;
      }
      previous = 0;
    },
  };
}
