import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import {
  DURATION, SHOT_FILES, SHOT_MARKS, SUBTITLE_MARKS, shotIndexAt, subtitleAt,
} from '../public/cutscene-east.mjs';

test('the insert lasts 8-12 seconds and shows three shots in order', () => {
  assert.ok(DURATION >= 8000 && DURATION <= 12000, `durasi ${DURATION} di luar 8-12 detik`);
  assert.equal(SHOT_MARKS.length, 3);
  assert.equal(SHOT_FILES.length, 3);
  for (let i = 1; i < SHOT_MARKS.length; i += 1) {
    assert.ok(SHOT_MARKS[i] > SHOT_MARKS[i - 1], 'penanda shot harus naik');
  }
  assert.equal(shotIndexAt(0), 0);
  assert.equal(shotIndexAt(SHOT_MARKS[1] - 1), 0);
  assert.equal(shotIndexAt(SHOT_MARKS[1]), 1);
  assert.equal(shotIndexAt(SHOT_MARKS[2]), 2);
  assert.equal(shotIndexAt(DURATION), 2);
});

test('subtitles switch exactly at their marks and always have text', () => {
  assert.equal(subtitleAt(0), SUBTITLE_MARKS[0][1]);
  assert.equal(subtitleAt(2999), SUBTITLE_MARKS[0][1]);
  assert.equal(subtitleAt(3000), SUBTITLE_MARKS[1][1]);
  assert.equal(subtitleAt(10199), SUBTITLE_MARKS[2][1]);
  assert.equal(subtitleAt(10200), SUBTITLE_MARKS[3][1]);
  assert.equal(subtitleAt(DURATION), SUBTITLE_MARKS[3][1]);
});

test('the page drives the insert from the WASM cutscene phase', () => {
  const html = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');
  assert.match(html, /from '\.\/cutscene-east\.mjs'/);
  assert.match(html, /engine\.get_cutscene_phase/);
  assert.match(html, /cinematic: cutscenePhase !== 0/);
  const module = readFileSync(new URL('../public/cutscene-east.mjs', import.meta.url), 'utf8');
  assert.match(module, /cutscene_insert_done/);
  assert.match(module, /skip_cutscene/);
  assert.match(module, /stopImmediatePropagation/);
});

test('final assets live in public/cutscenes and reduced motion is honored', () => {
  for (const file of SHOT_FILES) {
    const svg = readFileSync(new URL(`../public/cutscenes/east/${file}`, import.meta.url), 'utf8');
    assert.match(svg, /^<svg/, `${file} harus SVG`);
    assert.match(svg, /viewBox="0 0 640 360"/, `${file} harus 16:9`);
  }
  const css = readFileSync(new URL('../public/game-ui.css', import.meta.url), 'utf8');
  assert.match(css, /\.ce-overlay\.is-reduced/);
  assert.match(css, /ce-glow-soft/);
});
