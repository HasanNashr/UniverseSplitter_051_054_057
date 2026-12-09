import assert from 'node:assert/strict';
import test from 'node:test';

// Import inside the cases so the first red run identifies the missing behavior.
test('field camera eases toward movement and stays inside the 240×160 map', async () => {
  const { createCamera } = await import('../public/exploration.mjs');
  const camera = createCamera();
  const sample = { map: 0, x: 112, y: 72, active: true, reduced: false, dt: 1000 / 60 };
  const start = camera(sample);
  assert.deepEqual(start, { x: 12, y: 8, width: 216, height: 144 });
  const moving = camera({ ...sample, x: 114 });
  assert.ok(moving.x > start.x && moving.x < 24);
  for (let x = 116; x <= 224; x += 2) {
    const view = camera({ ...sample, x, y: 140 });
    assert.ok(view.x >= 0 && view.x + view.width <= 240);
    assert.ok(view.y >= 0 && view.y + view.height <= 160);
    assert.ok(Number.isInteger(view.x) && Number.isInteger(view.y));
  }
});

test('camera cuts on a portal and does not animate in reduced motion or battle', async () => {
  const { createCamera } = await import('../public/exploration.mjs');
  const camera = createCamera();
  const sample = { map: 0, x: 112, y: 128, active: true, reduced: false, dt: 16 };
  camera(sample);
  assert.equal(camera({ ...sample, map: 1, y: 16 }).y, 0);
  const full = { x: 0, y: 0, width: 240, height: 160 };
  assert.deepEqual(camera({ ...sample, active: false }), full);
  assert.deepEqual(camera({ ...sample, reduced: true }), full);
  assert.equal(camera({ ...sample, x: 5 }).x, 0);
});

test('the journal records first visits, reports returns, and reloads per account', async () => {
  const { createJournal } = await import('../public/exploration.mjs');
  const data = new Map();
  const storage = { getItem: key => data.get(key), setItem: (key, value) => data.set(key, value) };
  const journal = createJournal(storage, 51);
  assert.deepEqual(journal.entries(), []);
  assert.equal(journal.visit(0, 'Kampung Vektor').discovered, true);
  assert.equal(journal.visit(0, 'Kampung Vektor'), null);
  assert.equal(journal.visit(1, 'Hutan Titik').discovered, true);
  assert.equal(journal.visit(0, 'Kampung Vektor').discovered, false);
  assert.deepEqual(createJournal(storage, 51).entries().map(entry => entry.name), ['Kampung Vektor', 'Hutan Titik']);
  assert.deepEqual(createJournal(storage, 54).entries(), []);
});

test('the journal stays usable when browser storage throws or contains bad data', async () => {
  const { createJournal } = await import('../public/exploration.mjs');
  for (const getItem of [() => '{', () => { throw Error('Storage is disabled'); }]) {
    const journal = createJournal({ getItem, setItem: () => { throw Error('Storage is full'); } }, 51);
    assert.deepEqual(journal.entries(), []);
    assert.equal(journal.visit(3, 'Gua Proyeksi').discovered, true);
    assert.equal(journal.entries()[0].name, 'Gua Proyeksi');
  }
});

test('field compositor preserves the full map and restores only the detection warning', async () => {
  const { createFieldRenderer } = await import('../public/exploration.mjs');
  const { ctx, trace, makeCanvas } = canvasFixture();
  const render = createFieldRenderer(ctx, makeCanvas);
  const frame = { width: 480, height: 320, data: new Uint8ClampedArray(480 * 320 * 4) };
  render(frame, { map: 3, x: 110, y: 50, dt: 16, spotted: true, ts: 300 });
  const raw = trace.find(line => line.method === 'putImageData').canvas;
  const drawn = trace.filter(call => call.canvas === 'display' && call.method === 'drawImage');
  const stage = drawn[0].args[0].id;
  assert.notEqual(stage, raw, 'warning strips come from the raw frame');
  assert.deepEqual(trace.filter(call => call.canvas === stage && ['putImageData', 'drawImage'].includes(call.method)),
    [{ canvas: stage, method: 'putImageData', args: [frame, 0, 0] }],
    'the graded map must use the full frame without substituting the old HUD strips');
  assert.deepEqual(drawn.filter(call => call.args[0].id === raw).map(call => call.args.slice(1)), [
    [0, 0, 480, 4, 0, 0, 480, 4], [0, 316, 480, 4, 0, 316, 480, 4],
    [0, 0, 4, 320, 0, 0, 4, 320], [476, 0, 4, 320, 476, 0, 4, 320],
  ]);
  assert.equal(trace.filter(call => call.canvas === 'display').at(-1), drawn.at(-1));
});

test('battle and older builds with embedded HUD draw the untouched framebuffer', async () => {
  const { createFieldRenderer } = await import('../public/exploration.mjs');
  const { ctx, trace, makeCanvas } = canvasFixture();
  const render = createFieldRenderer(ctx, makeCanvas);
  const frame = { width: 240, height: 160, data: new Uint8ClampedArray(240 * 160 * 4) };
  for (const options of [{ battle: true }, { embeddedHud: true, map: 0, x: 205, y: 65 }]) {
    trace.length = 0;
    render(frame, options);
    const output = trace.filter(call => call.canvas === 'display');
    assert.deepEqual(output, [{ canvas: 'display', method: 'putImageData', args: [frame, 0, 0] }]);
  }
});

test('reduced motion retains a still full-map field view without particle drawing', async () => {
  const { createFieldRenderer } = await import('../public/exploration.mjs');
  const { ctx, trace, makeCanvas } = canvasFixture();
  const render = createFieldRenderer(ctx, makeCanvas);
  const frame = { width: 480, height: 320, data: new Uint8ClampedArray(480 * 320 * 4) };
  const sample = { map: 2, x: 155, y: 95, ts: 300, reduced: true };
  render(frame, sample);
  const still = trace.filter(call => call.canvas === 'display');
  assert.deepEqual(still.find(call => call.method === 'drawImage').args.slice(1), [0, 0, 480, 320, 0, 0, 480, 320]);
  assert.equal(still.filter(call => call.method === 'fillRect' && call.args[2] < 3).length, 0);
});

test('field projects a blended depth layer from the map without softening the main pixel layer', async () => {
  const { createFieldRenderer } = await import('../public/exploration.mjs');
  const { ctx, trace, makeCanvas } = canvasFixture();
  const render = createFieldRenderer(ctx, makeCanvas);
  const frame = { width: 240, height: 160, data: new Uint8ClampedArray(240 * 160 * 4) };
  render(frame, { map: 0, x: 110, y: 50 });
  const main = trace.find(call => call.canvas === 'display' && call.method === 'drawImage');
  const softened = trace.find(call => call.method === 'drawImage' && call.canvas !== 'display' && call.args[0] === main.args[0]);
  assert.ok(softened, 'sample the sharp scene into a separate perimeter layer');
  assert.equal(main.smoothing, false);
  assert.equal(softened.filter, 'blur(2px)');
  assert.ok(trace.some(call => call.canvas === softened.canvas && call.method === 'fillRect' && call.composite === 'destination-in'));
});

test('the game page connects motion preference and journals to actual WASM frames and map IDs', async () => {
  const { readFile } = await import('node:fs/promises');
  const html = await readFile(new URL('../public/index.html', import.meta.url), 'utf8');
  assert.match(html, /import \{[^}]*createJournal[^}]*\} from '\.\/exploration\.mjs(?:\?[^']+)?'/);
  assert.match(html, /import \{ createGameViewport \} from '\.\/ui\/game-viewport\.mjs'/);
  assert.match(html, /matchMedia\('\(prefers-reduced-motion: reduce\)'\)/);
  assert.match(html, /const map = engine\.get_map_index\(\)/);
  assert.match(html, /journal\.visit\(map, mapName\)/);
  assert.match(html, /viewport\.draw\(engine, wasm\.memory, \{ battle: inBattle, cinematic: cutscenePhase !== 0 \}\)/);
  assert.match(html, /reduced: motionPreference\.matches/);
  assert.match(html, /<dialog[^>]*id="field-menu"[^>]*>\s*[\s\S]*?<ul id="journal-list"><\/ul>[\s\S]*?<\/dialog>/);
});

test('the game page forwards motion preference changes to the engine', async () => {
  const { readFile } = await import('node:fs/promises');
  const html = await readFile(new URL('../public/index.html', import.meta.url), 'utf8');
  assert.match(html, /engine\?\.set_reduced_battle_motion\?\.\(matches\)/);
  assert.match(html, /cutsceneEast\.setReducedMotion\(matches\)/);
});

test('each region has a distinct still landmark stamped onto the world layer', async () => {
  const { createFieldRenderer } = await import('../public/exploration.mjs');
  const motifs = new Set();
  for (let map = 0; map < 6; map++) {
    const { ctx, trace, makeCanvas } = canvasFixture();
    const render = createFieldRenderer(ctx, makeCanvas);
    const frame = { width: 480, height: 320, data: new Uint8ClampedArray(480 * 320 * 4) };
    function marks(ts, reduced) {
      trace.length = 0;
      render(frame, { map, x: 112, y: 96, reduced, ts });
      const stage = trace.find(c => c.canvas === 'display' && c.method === 'drawImage').args[0].id;
      return trace.filter(c => c.canvas === stage && c.method === 'fillRect').map(c => c.args);
    }
    const still = marks(0, true);
    assert.ok(still.length >= 3 && still.length <= 32, `sparse map ${map} detail`);
    for (const [x,y,w,h] of still) assert.ok(w > 0 && h > 0 && x >= 0 && y >= 0 && x+w <= 480 && y+h <= 320);
    assert.deepEqual(marks(4000, true), still);
    assert.deepEqual(marks(500, false), still, 'landmarks stay tied to terrain when the camera moves');
    const [ox, oy] = still[0];
    motifs.add(JSON.stringify(still.map(([x,y,w,h]) => [x-ox,y-oy,w,h])));
  }
  assert.equal(motifs.size, 6, 'different shapes, not only different tints');
});

// Recording context lets Node assert the real layer ordering without a browser.
function canvasFixture() {
  const trace = [];
  let count = 0;
  const methods = ['putImageData', 'drawImage', 'fillRect', 'clearRect', 'save', 'restore', 'setTransform'];
  function makeCanvas(width, height, id = `scratch-${++count}`) {
    const context = Object.fromEntries(methods.map(method => [method, (...args) => {
      const call = { canvas: id, method, args };
      if (method !== 'putImageData') {
        call.filter = context.filter;
        call.smoothing = context.imageSmoothingEnabled;
        call.composite = context.globalCompositeOperation;
      }
      trace.push(call);
    }]));
    context.canvas = { id, width, height };
    context.createImageData = (w, h) => ({ width: w, height: h, data: new Uint8ClampedArray(w * h * 4) });
    context.createRadialGradient = context.createLinearGradient = () => ({ addColorStop() {} });
    return { ...context.canvas, getContext: () => context };
  }
  return { ctx: makeCanvas(240, 160, 'display').getContext('2d'), trace, makeCanvas };
}

test('the minimap marks walls, water, landmarks, and the player tile', async () => {
  const { minimapCells, bindMinimap } = await import('../public/exploration.mjs');
  assert.equal(typeof bindMinimap, 'function');
  const state = {
    w: 3, h: 2, tiles: [0, 1, 2, 0, 0, 0], px: 1, py: 1,
    portals: [[2, 0]], npcs: [[0, 1]], chests: [[9, 9]], enemies: [],
  };
  assert.deepEqual(minimapCells(state), ['.', '#', 'p', 'n', '@', '.']);
  assert.deepEqual(minimapCells({ ...state, tiles: [0] }), []);
  assert.deepEqual(minimapCells(null), []);
});

test('the minimap re-reports its last state so the hint can follow a new chapter', async () => {
  const { bindMinimap } = await import('../public/exploration.mjs');
  const container = {
    style: {}, replaceChildren() {},
    ownerDocument: { createElement: () => ({ dataset: {} }) },
  };
  const engine = {
    get_minimap: () => JSON.stringify({
      w: 1, h: 1, tiles: [0], px: 0, py: 0, portals: [], npcs: [], chests: [], enemies: [],
    }),
  };
  const seen = [];
  const tick = bindMinimap(container, 200, state => seen.push(state));
  tick(engine, 0);
  tick(engine, 199);
  tick(engine, 400);
  assert.equal(seen.length, 2, 'same map, but the callback runs again for the chapter text');
  assert.deepEqual(seen[0], seen[1]);

  const broken = [];
  const badTick = bindMinimap(container, 0, state => broken.push(state));
  badTick({ get_minimap: () => 'rusak' }, 0);
  assert.deepEqual(broken, [null]);
});

test('the minimap toggle collapses the map and restores it', async () => {
  const { createMinimapToggle } = await import('../public/exploration.mjs');
  const classes = new Set();
  const listeners = {};
  const button = {
    attrs: {}, textContent: '',
    setAttribute(name, value) { this.attrs[name] = String(value); },
    addEventListener(type, fn) { listeners[type] = fn; },
  };
  const wrap = {
    classList: {
      toggle: (name, on) => (on ? classes.add(name) : classes.delete(name)),
      contains: name => classes.has(name),
    },
    inserted: null,
    querySelector: () => null,
    insertBefore(node, before) { this.inserted = { node, before }; },
  };
  const container = { id: 'minimap', parentElement: wrap, ownerDocument: { createElement: () => button } };
  assert.equal(createMinimapToggle(container), button);
  assert.equal(button.attrs['aria-controls'], 'minimap');
  assert.equal(button.attrs['aria-expanded'], 'true');
  assert.deepEqual(wrap.inserted, { node: button, before: container });
  listeners.click();
  assert.equal(button.attrs['aria-expanded'], 'false');
  assert.ok(classes.has('is-collapsed'));
  assert.equal(button.textContent, 'Peta ▸');
  listeners.click();
  assert.equal(button.attrs['aria-expanded'], 'true');
  assert.ok(!classes.has('is-collapsed'));
});

test('portal hint points at the nearest portal with its destination', async () => {
  const { portalHint } = await import('../public/exploration.mjs');
  const state = {
    w: 20, h: 20, tiles: [], px: 5, py: 5,
    portals: [[10, 5], [5, 15]], portalNames: ['Hutan Titik', 'Pasar Titik'],
  };
  assert.equal(portalHint(state), '→ Gerbang ke Hutan Titik · 5 petak timur');
  assert.equal(portalHint({ ...state, px: 5, py: 12 }), '↓ Gerbang ke Pasar Titik · 3 petak selatan');
  assert.equal(portalHint({ ...state, px: 9, py: 4 }), '↘ Gerbang ke Hutan Titik · 1 petak tenggara');
  assert.equal(portalHint({ ...state, portals: [] }), '');
  assert.equal(portalHint(null), '');
});

test('objective hint follows the chapter: Kakek first, then the next goal', async () => {
  const { objectiveHint } = await import('../public/exploration.mjs');
  const state = {
    w: 20, h: 20, tiles: [], px: 5, py: 5,
    portals: [[10, 5]], portalNames: ['Hutan Titik'],
    npcs: [[5, 1], [12, 5]], npcNames: ['Kakek Vektor', 'Anak Vektor'],
    chests: [],
  };
  // Sebelum dialog: Kakek jadi tujuan utama walau portal lebih dekat.
  assert.equal(objectiveHint(state, 'Bicaralah dengan Kakek Vektor di Kampung Vektor.'), '◆ Kakek Vektor · 4 petak utara');
  // Sesudah dialog: catatan berganti; portal pulang tidak boleh tampil sebagai tujuan.
  const after = objectiveHint(state, 'Cari Kunci Danau di peti tua hutan selatan.');
  assert.equal(after, '◆ Cari Kunci Danau di peti tua hutan selatan');
  assert.doesNotMatch(after, /Gerbang/);
  // Peti yang diketahui memberi arah dan jarak.
  assert.equal(objectiveHint({ ...state, chests: [[8, 5]] }, 'Cari Kunci Danau di peti tua hutan selatan.'), '◆ Peti terdekat · 3 petak timur');
});

test('objective hint points at the portal named by the chapter, not the nearest one', async () => {
  const { objectiveHint } = await import('../public/exploration.mjs');
  const state = {
    w: 20, h: 20, tiles: [], px: 5, py: 5,
    portals: [[10, 5], [5, 15]], portalNames: ['Hutan Titik', 'Pasar Titik'],
    npcs: [], npcNames: [], chests: [],
  };
  // Portal terdekat adalah portal pulang ke Hutan Titik, tetapi bab menunjuk Pasar Titik.
  assert.equal(objectiveHint(state, 'Antar surat ke Pasar Titik.'), '◆ Gerbang ke Pasar Titik · 10 petak selatan');
  // Tanpa tujuan aktif, portal terdekat tetap dipakai.
  assert.equal(objectiveHint(state, ''), '→ Gerbang ke Hutan Titik · 5 petak timur');
  assert.equal(objectiveHint(state, 'Selesai: Kristal Proyeksi telah ditemukan.'), '→ Gerbang ke Hutan Titik · 5 petak timur');
  assert.equal(objectiveHint(null, ''), '');
  assert.equal(objectiveHint(null, 'Bicaralah dengan Kakek Vektor.'), '◆ Bicaralah dengan Kakek Vektor');
});

test('the game page runs the wild spawner while the engine keeps towns safe', async () => {
  const { readFile } = await import('node:fs/promises');
  const html = await readFile(new URL('../public/index.html', import.meta.url), 'utf8');
  assert.match(html, /engine\.spawn_random_enemy\?\.\(\)/);
});
