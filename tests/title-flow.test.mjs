import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const html = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');

test('slot metadata is honest: only remembered saves show a region and time', async () => {
  const { readSlotMeta, rememberSlot, slotLabel } = await import('../public/title-flow.mjs');
  assert.deepEqual(readSlotMeta(null), [
    { slot: 1, region: '', savedAt: 0 },
    { slot: 2, region: '', savedAt: 0 },
    { slot: 3, region: '', savedAt: 0 },
  ]);
  const values = new Map();
  const storage = { getItem: key => values.get(key), setItem: (key, value) => values.set(key, value) };
  rememberSlot(storage, 2, 'Pasar Titik', Date.UTC(2026, 11, 7, 10, 30));
  const slots = readSlotMeta(storage);
  assert.equal(slots[1].region, 'Pasar Titik');
  assert.match(slotLabel(slots[1]), /Slot 2 · Pasar Titik/);
  assert.match(slotLabel(slots[0]), /belum ada catatan/);
  rememberSlot(storage, 9, 'x');
  assert.equal(readSlotMeta(storage)[1].region, 'Pasar Titik');
  values.set('vector-valley:slots:v1', 'rusak');
  assert.deepEqual(readSlotMeta(storage), readSlotMeta(null));
});

test('arrow keys cycle focus inside a menu and Home/End jump to the edges', async () => {
  const { nextFocusIndex } = await import('../public/title-flow.mjs');
  assert.equal(nextFocusIndex(0, 4, 'ArrowDown'), 1);
  assert.equal(nextFocusIndex(3, 4, 'ArrowDown'), 0);
  assert.equal(nextFocusIndex(0, 4, 'ArrowUp'), 3);
  assert.equal(nextFocusIndex(2, 4, 'Home'), 0);
  assert.equal(nextFocusIndex(1, 4, 'End'), 3);
  assert.equal(nextFocusIndex(2, 4, 'Tab'), 2);
  assert.equal(nextFocusIndex(0, 0, 'ArrowDown'), 0);
});

test('the title flow exposes continue, new game, slot picker, settings, and confirmation', () => {
  for (const mode of ['lanjut', 'baru']) {
    assert.match(html, new RegExp(`data-mode="${mode}"`), mode);
  }
  for (const target of ['slots', 'settings']) {
    assert.match(html, new RegExp(`data-title-target="${target}"`), target);
    assert.match(html, new RegExp(`data-title-page="${target}"`), target);
  }
  assert.match(html, /id="slot-list"/);
  assert.match(html, /id="slot-confirm"/);
  assert.match(html, /id="title-volume"/);
  assert.match(html, /id="title-music"/);
});

test('an explicit slot choice always wins over the last used slot', async () => {
  const { resolveSlotChoice, normalizeSlot, loginModeText, slotHistoryDetail } = await import('../public/title-flow.mjs');
  assert.equal(resolveSlotChoice({ mode: 'lanjut', explicit: 2, current: 3, last: 1 }), 2);
  assert.equal(resolveSlotChoice({ mode: 'lanjut', explicit: null, current: 3, last: 2 }), 2);
  assert.equal(resolveSlotChoice({ mode: 'baru', explicit: null, current: 3, last: 1 }), 3);
  assert.equal(resolveSlotChoice({ mode: 'baru', explicit: '3', current: 1, last: 1 }), 3);
  assert.equal(normalizeSlot('2'), 2);
  assert.equal(normalizeSlot('9'), 1);
  assert.match(loginModeText('lanjut', 2), /Lanjutkan Slot 2/);
  assert.match(loginModeText('baru', 3), /Slot 3/);
  assert.match(slotHistoryDetail({ slot: 1, savedAt: 0 }), /riwayat perangkat: belum ada catatan/);
});

test('slot selection is the single source for labels and the login request', () => {
  // Tombol slot tidak boleh membuka login tanpa membawa slot yang diklik.
  assert.match(html, /openLogin\('lanjut', entry\.slot\)/);
  assert.doesNotMatch(html, /if \(mode === 'lanjut'\) saveSlotSelect\.value = String\(lastSlot\(\)\)/);
  assert.match(html, /saveSlotSelect\.addEventListener\('change'/);
  assert.match(html, /const requestedSlot = selectedSlot\(\)/);
  assert.match(html, /const requestedMode = titleMode/);
  assert.match(html, /slot_has_save/);
});

test('the title screen stays usable on short and narrow viewports', () => {
  const css = readFileSync(new URL('../public/ui/design-system.css', import.meta.url), 'utf8');
  // Layar pendek: panel aktif mengisi layar dan bisa digulir.
  assert.match(css, /@media \(max-height: 560px\)/);
  // Ponsel portrait: panel boleh melebihi viewport tetapi tetap bisa digulir.
  assert.match(css, /@media \(max-width: 980px\) and \(min-height: 561px\)/);
  // Tombol kembali harus menempel dan selalu terlihat saat panel digulir.
  assert.match(css, /#login-box \.title-back \{[^}]*position: sticky/);
  // Panel aktif menggantikan sampul besar agar form tidak terdorong ke bawah.
  assert.match(css, /\.login-panel:has\(\[data-title-page\]:not\(\[hidden\]\)\)/);
});
