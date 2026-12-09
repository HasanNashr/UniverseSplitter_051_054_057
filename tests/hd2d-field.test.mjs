import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { applyHd2d, hd2dSteps } from '../public/hd2d-field.mjs';

// ---------------------------------------------------------------------------
// Kanvas 2D perangkat lunak mini untuk Node.
//
// hd2d-field.mjs memakai document.createElement('canvas') dan API Canvas 2D.
// Stub ini menyimpan piksel RGBA sungguhan (bukan sekadar mencatat panggilan)
// supaya tes bisa mengukur hasil akhir: determinisme byte-per-byte, respons
// terhadap frame yang bergerak, dan edge energy per pita vertikal.
// ---------------------------------------------------------------------------

const WIDTH = 240;
const HEIGHT = 160;

function parseColor(css) {
  if (Array.isArray(css)) return css;
  const hex = /^#([0-9a-f]{3}|[0-9a-f]{6})$/i.exec(css);
  if (hex) {
    const h = hex[1].length === 3 ? hex[1].split('').map(c => c + c).join('') : hex[1];
    return [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16), 1];
  }
  const rgba = /^rgba?\(([^)]+)\)$/i.exec(css);
  if (!rgba) throw new Error(`unsupported color: ${css}`);
  const parts = rgba[1].split(',').map(part => Number(part.trim()));
  return [parts[0], parts[1], parts[2], parts.length > 3 ? parts[3] : 1];
}

class Gradient {
  constructor(kind, coords) {
    this.kind = kind;
    this.coords = coords;
    this.stops = [];
  }

  addColorStop(offset, color) {
    this.stops.push([offset, parseColor(color)]);
    this.stops.sort((a, b) => a[0] - b[0]);
  }

  sample(x, y) {
    let t;
    if (this.kind === 'linear') {
      const [x0, y0, x1, y1] = this.coords;
      const dx = x1 - x0;
      const dy = y1 - y0;
      const len = dx * dx + dy * dy;
      t = len === 0 ? 0 : ((x - x0) * dx + (y - y0) * dy) / len;
    } else {
      const [cx, cy, r0, r1] = this.coords;
      t = (Math.hypot(x - cx, y - cy) - r0) / (r1 - r0);
    }
    t = Math.max(0, Math.min(1, t));
    const stops = this.stops;
    if (stops.length === 0) return [0, 0, 0, 0];
    if (t <= stops[0][0]) return stops[0][1].slice();
    for (let i = 1; i < stops.length; i++) {
      if (t <= stops[i][0]) {
        const [t0, c0] = stops[i - 1];
        const [t1, c1] = stops[i];
        const k = t1 === t0 ? 0 : (t - t0) / (t1 - t0);
        return c0.map((value, channel) => value + (c1[channel] - value) * k);
      }
    }
    return stops.at(-1)[1].slice();
  }
}

function softLight(dst, src) {
  if (src <= .5) return dst - (1 - 2 * src) * dst * (1 - dst);
  const d = dst <= .25 ? ((16 * dst - 12) * dst + 4) * dst : Math.sqrt(dst);
  return dst + (2 * src - 1) * (d - dst);
}

function composite(data, i, sr, sg, sb, sa, op) {
  sa = Math.min(1, Math.max(0, sa));
  const da = data[i + 3] / 255;
  // destination-in must erase where the source is transparent, so handle it
  // before the sa <= 0 shortcut.
  if (op === 'destination-in') { data[i + 3] = da * sa * 255; return; }
  if (sa <= 0) return;
  const dr = data[i];
  const dg = data[i + 1];
  const db = data[i + 2];
  if (op === 'source-over') {
    const oa = sa + da * (1 - sa);
    if (oa <= 0) { data[i + 3] = 0; return; }
    data[i] = (sr * sa + dr * da * (1 - sa)) / oa;
    data[i + 1] = (sg * sa + dg * da * (1 - sa)) / oa;
    data[i + 2] = (sb * sa + db * da * (1 - sa)) / oa;
    data[i + 3] = oa * 255;
  } else if (op === 'destination-in') {
    data[i + 3] = da * sa * 255;
  } else if (op === 'screen') {
    const oa = sa + da - sa * da;
    if (oa <= 0) { data[i + 3] = 0; return; }
    data[i] = (sr * sa + dr * da - (sr * sa) * (dr * da) / 255) / oa;
    data[i + 1] = (sg * sa + dg * da - (sg * sa) * (dg * da) / 255) / oa;
    data[i + 2] = (sb * sa + db * da - (sb * sa) * (db * da) / 255) / oa;
    data[i + 3] = oa * 255;
  } else if (op === 'soft-light') {
    const br = softLight(dr / 255, sr / 255) * 255;
    const bg = softLight(dg / 255, sg / 255) * 255;
    const bb = softLight(db / 255, sb / 255) * 255;
    const oa = sa + da * (1 - sa);
    if (oa <= 0) { data[i + 3] = 0; return; }
    data[i] = (br * sa + dr * da * (1 - sa)) / oa;
    data[i + 1] = (bg * sa + dg * da * (1 - sa)) / oa;
    data[i + 2] = (bb * sa + db * da * (1 - sa)) / oa;
    data[i + 3] = oa * 255;
  } else {
    throw new Error(`unsupported composite operation: ${op}`);
  }
}

function boxBlur(image, radius) {
  if (radius < 1) return image;
  const { width, height } = image;
  const taps = radius * 2 + 1;
  const horizontal = new Uint8ClampedArray(image.data.length);
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      let r = 0, g = 0, b = 0, a = 0;
      for (let k = -radius; k <= radius; k++) {
        const xx = Math.min(width - 1, Math.max(0, x + k));
        const i = (y * width + xx) * 4;
        r += image.data[i]; g += image.data[i + 1]; b += image.data[i + 2]; a += image.data[i + 3];
      }
      const o = (y * width + x) * 4;
      horizontal[o] = r / taps; horizontal[o + 1] = g / taps; horizontal[o + 2] = b / taps; horizontal[o + 3] = a / taps;
    }
  }
  const out = new Uint8ClampedArray(image.data.length);
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      let r = 0, g = 0, b = 0, a = 0;
      for (let k = -radius; k <= radius; k++) {
        const yy = Math.min(height - 1, Math.max(0, y + k));
        const i = (yy * width + x) * 4;
        r += horizontal[i]; g += horizontal[i + 1]; b += horizontal[i + 2]; a += horizontal[i + 3];
      }
      const o = (y * width + x) * 4;
      out[o] = r / taps; out[o + 1] = g / taps; out[o + 2] = b / taps; out[o + 3] = a / taps;
    }
  }
  return { width, height, data: out };
}

function mapChannels(image, fn) {
  const out = new Uint8ClampedArray(image.data.length);
  for (let i = 0; i < image.data.length; i += 4) {
    out[i] = fn(image.data[i]);
    out[i + 1] = fn(image.data[i + 1]);
    out[i + 2] = fn(image.data[i + 2]);
    out[i + 3] = image.data[i + 3];
  }
  return { width: image.width, height: image.height, data: out };
}

function applyFilter(image, filter) {
  if (!filter || filter === 'none') return image;
  let out = image;
  for (const match of filter.matchAll(/([a-z-]+)\(([^)]+)\)/g)) {
    const name = match[1];
    const value = Number.parseFloat(match[2]);
    if (name === 'blur') out = boxBlur(out, Math.round(value));
    else if (name === 'brightness') out = mapChannels(out, channel => channel * value);
    else if (name === 'contrast') out = mapChannels(out, channel => ((channel / 255 - .5) * value + .5) * 255);
    else throw new Error(`unsupported filter: ${name}`);
  }
  return out;
}

class Context {
  constructor(canvas) {
    this.canvas = canvas;
    this.globalAlpha = 1;
    this.globalCompositeOperation = 'source-over';
    this.fillStyle = '#000';
    this.filter = 'none';
    this.imageSmoothingEnabled = true;
    this.stack = [];
  }

  save() {
    this.stack.push({
      globalAlpha: this.globalAlpha,
      globalCompositeOperation: this.globalCompositeOperation,
      fillStyle: this.fillStyle,
      filter: this.filter,
      imageSmoothingEnabled: this.imageSmoothingEnabled,
    });
  }

  restore() {
    const state = this.stack.pop();
    if (state) Object.assign(this, state);
  }

  clearRect(x, y, w, h) {
    const { width, height, data } = this.canvas;
    const x0 = Math.max(0, x), y0 = Math.max(0, y);
    const x1 = Math.min(width, x + w), y1 = Math.min(height, y + h);
    for (let yy = y0; yy < y1; yy++) data.fill(0, (yy * width + x0) * 4, (yy * width + x1) * 4);
  }

  fillRect(x, y, w, h) {
    const { width, height, data } = this.canvas;
    const x0 = Math.max(0, x), y0 = Math.max(0, y);
    const x1 = Math.min(width, x + w), y1 = Math.min(height, y + h);
    const gradient = this.fillStyle instanceof Gradient ? this.fillStyle : null;
    const solid = gradient ? null : parseColor(this.fillStyle);
    for (let yy = y0; yy < y1; yy++) {
      for (let xx = x0; xx < x1; xx++) {
        const [r, g, b, a] = gradient ? gradient.sample(xx + .5, yy + .5) : solid;
        composite(data, (yy * width + xx) * 4, r, g, b, a * this.globalAlpha, this.globalCompositeOperation);
      }
    }
  }

  drawImage(source, ...args) {
    let sx = 0, sy = 0, sw = source.width, sh = source.height;
    let dx, dy, dw, dh;
    if (args.length === 2) { [dx, dy] = args; dw = sw; dh = sh; }
    else if (args.length === 4) { [dx, dy, dw, dh] = args; }
    else if (args.length === 8) { [sx, sy, sw, sh, dx, dy, dw, dh] = args; }
    else throw new Error(`unsupported drawImage arity: ${args.length}`);
    const filtered = applyFilter({ width: source.width, height: source.height, data: source.data }, this.filter);
    const { width, height, data } = this.canvas;
    for (let yy = 0; yy < dh; yy++) {
      const ty = dy + yy;
      if (ty < 0 || ty >= height) continue;
      const srcY = sy + Math.min(sh - 1, Math.floor((yy + .5) * sh / dh));
      for (let xx = 0; xx < dw; xx++) {
        const tx = dx + xx;
        if (tx < 0 || tx >= width) continue;
        const srcX = sx + Math.min(sw - 1, Math.floor((xx + .5) * sw / dw));
        const si = (srcY * source.width + srcX) * 4;
        composite(
          data, (ty * width + tx) * 4,
          filtered.data[si], filtered.data[si + 1], filtered.data[si + 2],
          (filtered.data[si + 3] / 255) * this.globalAlpha,
          this.globalCompositeOperation,
        );
      }
    }
  }

  createLinearGradient(x0, y0, x1, y1) { return new Gradient('linear', [x0, y0, x1, y1]); }
  createRadialGradient(x0, y0, r0, x1, y1, r1) { return new Gradient('radial', [x1, y1, r0, r1]); }
}

function makeCanvas(width = 1, height = 1) {
  const canvas = {
    _width: width,
    _height: height,
    data: new Uint8ClampedArray(width * height * 4),
  };
  Object.defineProperty(canvas, 'width', {
    get() { return this._width; },
    set(value) { this._width = value; this.data = new Uint8ClampedArray(this._width * this._height * 4); },
  });
  Object.defineProperty(canvas, 'height', {
    get() { return this._height; },
    set(value) { this._height = value; this.data = new Uint8ClampedArray(this._width * this._height * 4); },
  });
  canvas.getContext = () => new Context(canvas);
  return canvas;
}

// hd2d-field.mjs membuat kanvas kerja lewat document.createElement saat dipakai.
globalThis.document ??= { createElement: () => makeCanvas() };

// ---------------------------------------------------------------------------
// Frame sintetis: tekstur berbutir resolusi tinggi + sprite terang yang bergerak
// satu petak tiap frame, jadi "animasi" dan detail tepi sama-sama deterministik.
// ---------------------------------------------------------------------------

function hash(x, y, seed = 0) {
  let h = (x * 374761393 + y * 668265263 + seed * 2246822519) >>> 0;
  h = Math.imul(h ^ (h >>> 13), 1274126177) >>> 0;
  return ((h ^ (h >>> 16)) >>> 0) / 0xffffffff;
}

function makeFrame(index) {
  const canvas = makeCanvas(WIDTH, HEIGHT);
  const data = canvas.data;
  for (let y = 0; y < HEIGHT; y++) {
    for (let x = 0; x < WIDTH; x++) {
      const i = (y * WIDTH + x) * 4;
      data[i] = 30 + Math.round(hash(x, y) * 170);
      data[i + 1] = 30 + Math.round(hash(x + 7, y + 3) * 170);
      data[i + 2] = 30 + Math.round(hash(x + 13, y + 11) * 170);
      data[i + 3] = 255;
    }
  }
  // Sprite bergerak: blok terang dengan tepi keras di pita tengah.
  const left = 40 + index * 9;
  for (let y = 68; y < 92; y++) {
    for (let x = left; x < left + 14; x++) {
      const i = (y * WIDTH + x) * 4;
      data[i] = 245; data[i + 1] = 225; data[i + 2] = 150; data[i + 3] = 255;
    }
  }
  // Garis horizon gelap agar ada struktur horizontal tambahan.
  for (let x = 0; x < WIDTH; x++) {
    const i = ((58 + (x % 3)) * WIDTH + x) * 4;
    data[i] = 12; data[i + 1] = 14; data[i + 2] = 22; data[i + 3] = 255;
  }
  return canvas;
}

function display() {
  const canvas = makeCanvas(WIDTH, HEIGHT);
  return { canvas, ctx: canvas.getContext('2d') };
}

// Jalankan frame sintetis melalui rantai efek penuh seperti di index.html:
// gambar frame ke kanvas tampilan, lalu applyHd2d memproses kanvas itu.
function renderFrame(index, options = {}) {
  const { canvas, ctx } = display();
  ctx.drawImage(makeFrame(index), 0, 0);
  applyHd2d(ctx, WIDTH, HEIGHT, options);
  return canvas;
}

function differingBytes(a, b) {
  assert.equal(a.length, b.length);
  let count = 0;
  for (let i = 0; i < a.length; i++) if (a[i] !== b[i]) count++;
  return count;
}

function assertSamePixels(actual, expected, message) {
  const diff = differingBytes(actual, expected);
  assert.equal(diff, 0, `${message} (${diff} byte berbeda)`);
}

function luma(data, i) {
  return .2126 * data[i] + .7152 * data[i + 1] + .0722 * data[i + 2];
}

// Rata-rata selisih tetangga horizontal (edge energy) pada pita baris [y0, y1).
function edgeEnergy(canvas, y0, y1) {
  const { width, data } = canvas;
  let total = 0;
  let samples = 0;
  for (let y = y0; y < y1; y++) {
    for (let x = 0; x < width - 1; x++) {
      const i = (y * width + x) * 4;
      total += Math.abs(luma(data, i) - luma(data, i + 4));
      samples++;
    }
  }
  return total / samples;
}

const band = (canvas, from, to) => edgeEnergy(canvas, Math.round(HEIGHT * from), Math.round(HEIGHT * to));
const middleBand = canvas => band(canvas, .44, .56);
const topBand = canvas => band(canvas, 0, .2);
const bottomBand = canvas => band(canvas, .8, 1);

// ---------------------------------------------------------------------------
// Tes
// ---------------------------------------------------------------------------

test('field post-processing keeps a deterministic order and respects reduced motion', () => {
  assert.deepEqual(hd2dSteps({}), ['base', 'dof', 'bloom', 'grade', 'vignette', 'grain']);
  assert.deepEqual(hd2dSteps({ bloom: false }, true), ['base', 'dof', 'grade', 'vignette']);
  assert.deepEqual(hd2dSteps({ dof: false, grade: false, vignette: false, bloom: false }), ['base', 'grain']);
});

test('the main page exposes the optional HD-2D toggle and wires it into the loop', () => {
  const html = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');
  assert.match(html, /id="hd2d-effects"/);
  assert.match(html, /from '\.\/hd2d-field\.mjs'/);
  assert.match(html, /applyHd2d\(ctx, view\.width, view\.height/);
});

test('the effect chain is byte-identical for a repeated frame and follows the animation', () => {
  const frames = [0, 1, 2, 3].map(index => renderFrame(index));
  for (let index = 0; index < frames.length; index++) {
    assertSamePixels(frames[index].data, renderFrame(index).data, `frame ${index} harus stabil saat dirender ulang`);
  }
  for (let index = 0; index < frames.length - 1; index++) {
    assert.ok(
      differingBytes(frames[index].data, frames[index + 1].data) > 0,
      `frame ${index} dan ${index + 1} harus berbeda karena sprite bergerak`,
    );
  }
  for (const [index, frame] of frames.entries()) {
    for (let i = 3; i < frame.data.length; i += 4) {
      assert.equal(frame.data[i], 255, `frame ${index} harus tetap buram penuh (alpha 255)`);
    }
  }
});

test('reduced motion drops the animated grain layer and freezes the frame', () => {
  // "Partikel" pipeline ini adalah butir grain beranimasi; hanya langkah itu
  // yang bergantung pada gerak, jadi reduced motion harus membuangnya.
  assert.ok(hd2dSteps({}, false).includes('grain'));
  assert.ok(!hd2dSteps({}, true).includes('grain'));
  assert.deepEqual(hd2dSteps({}, true), hd2dSteps({}, false).filter(step => step !== 'grain'));

  for (const index of [0, 1]) {
    const first = renderFrame(index, { reduced: true });
    const second = renderFrame(index, { reduced: true });
    assertSamePixels(first.data, second.data, `frame ${index} dengan reduced motion harus beku`);
  }

  // Semua efek dimatikan + reduced motion: rantai tidak punya langkah apa pun,
  // jadi kanvas harus dibiarkan persis seperti frame aslinya.
  const { canvas, ctx } = display();
  ctx.drawImage(makeFrame(2), 0, 0);
  const before = new Uint8ClampedArray(canvas.data);
  applyHd2d(ctx, WIDTH, HEIGHT, { dof: false, bloom: false, grade: false, vignette: false, reduced: true });
  assertSamePixels(canvas.data, before, 'tanpa efek dan tanpa gerak, frame tidak boleh diubah');
});

test('tilt-shift keeps the middle band sharper than the blurred top and bottom bands', () => {
  for (const index of [0, 1, 2]) {
    const processed = renderFrame(index);
    const middle = middleBand(processed);
    const top = topBand(processed);
    const bottom = bottomBand(processed);
    assert.ok(middle > top * 1.2, `frame ${index}: edge energy tengah ${middle.toFixed(2)} harus > atas ${top.toFixed(2)}`);
    assert.ok(middle > bottom * 1.2, `frame ${index}: edge energy tengah ${middle.toFixed(2)} harus > bawah ${bottom.toFixed(2)}`);

    // Kontrol: tanpa DOF, pita atas tidak lagi diblur dan edge energy-nya naik.
    const noDof = renderFrame(index, { dof: false });
    assert.ok(
      topBand(noDof) > top * 1.2,
      `frame ${index}: tanpa DOF pita atas harus lebih tajam (${topBand(noDof).toFixed(2)} vs ${top.toFixed(2)})`,
    );
  }
});

