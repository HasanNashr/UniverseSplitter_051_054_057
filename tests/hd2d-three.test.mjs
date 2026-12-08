import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { cameraTilt, depthBand, windowScale } from '../public/hd2d-three.mjs';

test('camera tilt stays in a readable HD-2D range', () => {
  assert.equal(cameraTilt(22), 22);
  assert.equal(cameraTilt(5), 10);
  assert.equal(cameraTilt(80), 35);
  assert.equal(cameraTilt('x'), 22);
});

test('depth bands clamp to the three parallax layers', () => {
  assert.equal(depthBand(-9), 0);
  assert.equal(depthBand(0), 1);
  assert.equal(depthBand(7), 2);
  assert.equal(depthBand(99), 2);
  assert.equal(depthBand(NaN), 0);
});

test('window scaling stays integer', () => {
  assert.equal(windowScale(480, 960), 2);
  assert.equal(windowScale(480, 1000), 2);
  assert.equal(windowScale(0), 1);
});

test('the 3D prototype page is isolated and exposes camera controls', () => {
  const html = readFileSync(new URL('../public/hd2d-three.html', import.meta.url), 'utf8');
  for (const id of ['scene', 'view', 'tilt', 'rotate', 'dof', 'bloom', 'grade', 'motion']) {
    assert.match(html, new RegExp(`id="${id}"`), id);
  }
  assert.match(html, /Prototipe terisolasi/);
});

test('eight-way movement is normalized and collision respects world bounds', async () => {
  const { moveVector, blocked } = await import('../public/hd2d-three.mjs');
  assert.deepEqual(moveVector({}), { x: 0, z: 0 });
  const diagonal = moveVector({ right: true, down: true }, 4);
  assert.ok(Math.abs(Math.hypot(diagonal.x, diagonal.z) - 4) < 1e-9);
  assert.deepEqual(moveVector({ left: true }, 2), { x: -2, z: 0 });
  const house = [{ x: 2, z: 2, r: 2 }];
  assert.equal(blocked(2, 2, house), true);
  assert.equal(blocked(10, 10, house), false);
  assert.equal(blocked(2.2, 2.2, house, 0.5), true, 'tepi rumah terhalang');
  assert.equal(blocked(16, 0, []), true, 'di luar batas dunia');
  assert.equal(blocked(NaN, 0, []), true);
});

test('camera damping approaches the target without overshooting', async () => {
  const { damp } = await import('../public/hd2d-three.mjs');
  let value = 0;
  for (let i = 0; i < 120; i++) value = damp(value, 10, 1 / 60, 3.5);
  assert.ok(value > 9.9 && value <= 10, String(value));
  assert.equal(damp(4, 10, 0), 4);
  assert.equal(damp(NaN, 10, 1 / 60), 0);
  assert.equal(damp(4, NaN, 1 / 60), 4);
});

test('dead zone keeps the camera still inside the box and follows at its edge', async () => {
  const { deadZoneTarget } = await import('../public/hd2d-three.mjs');
  assert.equal(deadZoneTarget(0, 2, 2.5), 0, 'di dalam kotak: kamera diam');
  assert.equal(deadZoneTarget(0, 3, 2.5), 0.5, 'di luar kanan: ikut seperlunya');
  assert.equal(deadZoneTarget(0, -3, 2.5), -0.5, 'di luar kiri: ikut seperlunya');
  assert.equal(deadZoneTarget(0, 5, 0), 5, 'tanpa zona mati: langsung mengikuti');
  assert.equal(deadZoneTarget(4, 1, NaN), 4);
  assert.equal(deadZoneTarget(4, 1, -1), 4);
});

test('time of day palette interpolates between anchors and wraps at 24', async () => {
  const { timeOfDayPalette } = await import('../public/hd2d-three.mjs');
  const noon = timeOfDayPalette(12);
  const midnight = timeOfDayPalette(0);
  assert.match(noon.sky, /^#[0-9a-f]{6}$/i);
  assert.ok(noon.sunIntensity > midnight.sunIntensity);
  assert.ok(noon.hemiIntensity > midnight.hemiIntensity);
  assert.deepEqual(timeOfDayPalette(36), timeOfDayPalette(12));
  assert.deepEqual(timeOfDayPalette(-12), timeOfDayPalette(12));
  assert.deepEqual(timeOfDayPalette('x'), timeOfDayPalette(12));
});

test('foreground trees fade only when they stand between camera and hero', async () => {
  const { foregroundOpacity } = await import('../public/hd2d-three.mjs');
  assert.equal(foregroundOpacity(12), 1);
  assert.equal(foregroundOpacity(1), 0.3);
  const mid = foregroundOpacity(4);
  assert.ok(mid > 0.3 && mid < 1);
  assert.equal(foregroundOpacity(NaN), 1);
});

test('rain drops wrap inside the volume and stay put when frozen', async () => {
  const { rainDrop } = await import('../public/hd2d-three.mjs');
  const first = rainDrop(0, 7, 2.5);
  const later = rainDrop(0.5, 7, 2.5);
  assert.ok(later.y < first.y || later.y > 20, 'tetesan jatuh atau membungkus');
  assert.deepEqual(rainDrop(0.5, 7, 2.5, true), rainDrop(3, 7, 2.5, true));
  assert.equal(first.x >= -14 && first.x <= 14, true);
});
