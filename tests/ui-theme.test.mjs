import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const css = readFileSync(new URL('../public/game-ui.css', import.meta.url), 'utf8');
const html = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');

function channel(value) {
  const c = value / 255;
  return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
}

function luminance(hex) {
  const [r, g, b] = hex.slice(1).match(/../g).map(h => parseInt(h, 16));
  return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b);
}

export function contrast(a, b) {
  const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (hi + 0.05) / (lo + 0.05);
}

test('theme tokens centralize the palette, typography, and motion timings', () => {
  for (const token of [
    '--bg: #141518', '--gold: #C5A46D', '--bronze: #8F7045', '--ink: #F1E7D2',
    '--muted: #B7AD9C', '--highlight: #E3C68A', '--hp: #A94442', '--mp: #497DA8',
    '--serif:', '--ui:', '--dur-fast: 140ms', '--dur-slow: 260ms', '--ease:',
  ]) {
    assert.ok(css.includes(token), `token hilang: ${token}`);
  }
});

test('ivory text and gold accents stay readable on dark panels', () => {
  for (const [fg, bg, min] of [
    ['#F1E7D2', '#141518', 7], ['#B7AD9C', '#141518', 4.5], ['#C5A46D', '#141518', 4.5],
    ['#F1E7D2', '#202126', 4.5], ['#E3C68A', '#2B2A2D', 4.5],
    ['#2C2621', '#F2EDE4', 7], ['#6B4F2A', '#F2EDE4', 4.5],
  ]) {
    const ratio = contrast(fg, bg);
    assert.ok(ratio >= min, `${fg} di ${bg}: ${ratio.toFixed(2)} < ${min}`);
  }
});

test('ornamental assets, reusable frame, and reduced-motion rules are wired in', () => {
  assert.match(css, /ui\/corner\.svg/);
  assert.match(css, /ui\/divider\.svg/);
  assert.match(css, /\.jrpg-frame/);
  assert.match(css, /@media \(prefers-reduced-motion: reduce\)/);
  assert.match(css, /animation-duration: 1ms !important/);
});

test('the dialogue box is a parchment bubble with dark ink and a bronze nameplate', () => {
  // Aturan terakhir menang di CSS; periksa deklarasi efektif, bukan yang lama.
  const rule = [...css.matchAll(/#dialogue \{[^}]*\}/g)].at(-1)?.[0] ?? '';
  assert.match(rule, /background: linear-gradient\(/);
  assert.match(rule, /ui\/parchment\.png/);
  assert.match(rule, /color: var\(--parchment-ink\)/);
  assert.match(rule, /clip-path: polygon\(/);
  const speaker = [...css.matchAll(/#dlg-speaker \{[^}]*\}/g)].at(-1)?.[0] ?? '';
  assert.match(speaker, /color: var\(--parchment-accent\)/);
  assert.match(speaker, /font-family: var\(--serif\)/);
});

test('selection markers use diamonds like the reference interface', () => {
  assert.match(css, /#expedition-nav button::before \{[^}]*content: '◆'/);
  assert.match(css, /#battle-order li::before \{ content: '◆ '/);
});

test('the title screen carries an ornamental divider and the pause menu a premium header', () => {
  assert.match(html, /class="login-divider"/);
  assert.match(html, /class="[^"]*ff-bar/);
  assert.match(css, /\.login-divider \{[^}]*ui\/divider\.svg/);
});

test('generated UI assets exist and are wired into the stylesheet', async () => {
  const { existsSync, statSync } = await import('node:fs');
  for (const file of ['ornament-corner.png', 'parchment.png']) {
    const path = new URL(`../public/ui/${file}`, import.meta.url);
    assert.ok(existsSync(path), `aset hilang: ${file}`);
    assert.ok(statSync(path).size > 1000, `aset kosong: ${file}`);
  }
  assert.match(css, /url\('\.\/ui\/ornament-corner\.png'\)/);
  assert.match(css, /url\('\.\/ui\/parchment\.png'\)/);
});
