// Framebuffer fisik yang dikirim WASM: 480x320 (2x tata letak logis).
// Kamera dan penanda tetap memakai koordinat logis 240x160.
export const WIDTH = 480;
export const HEIGHT = 320;
const BASE_W = 240;
const BASE_H = 160;
const S = WIDTH / BASE_W;
const FULL = Object.freeze({ x: 0, y: 0, width: BASE_W, height: BASE_H });
const VIEW_W = 216;
const VIEW_H = 144;
const clamp = (value, min, max) => Math.max(min, Math.min(value, max));

// Rust exposes the whole map, not world tiles beyond the framebuffer. Crop at
// native-pixel boundaries and never ask the renderer for out-of-map pixels.
export function createCamera() {
  let previous = null;
  let left = 0;
  let top = 0;
  let leadX = 0;
  let leadY = 0;
  return ({ map, x, y, active, reduced, dt, cinematic = false }) => {
    if (!active || reduced || cinematic) {
      previous = null;
      return FULL;
    }
    const cut = !previous || previous.map !== map || Math.hypot(x - previous.x, y - previous.y) > 28;
    const elapsed = clamp(dt, 0, 48);
    const approach = 1 - Math.exp(-elapsed / 86);
    if (cut) {
      leadX = leadY = 0;
    } else if (elapsed > 0) {
      // Normalize actual movement, not held keys (walls should not pull the camera).
      const leadWeight = 1 - Math.exp(-elapsed / 75);
      const gain = 66 / Math.max(elapsed, 16);
      leadX += (clamp((x - previous.x) * gain, -10, 10) - leadX) * leadWeight;
      leadY += (clamp((y - previous.y) * gain, -7, 7) - leadY) * leadWeight;
    }
    const targetX = clamp(x + 8 + leadX - VIEW_W / 2, 0, BASE_W - VIEW_W);
    const targetY = clamp(y + 8 + leadY - VIEW_H / 2, 0, BASE_H - VIEW_H);
    left += (targetX - left) * (cut ? 1 : approach);
    top += (targetY - top) * (cut ? 1 : approach);
    previous = { map, x, y };
    return { x: Math.round(left), y: Math.round(top), width: VIEW_W, height: VIEW_H };
  };
}

export function createJournal(storage, userId) {
  const key = `vector-valley:regions:v1:${userId}`;
  const regions = new Map();
  let current = null;
  try {
    const saved = JSON.parse(storage?.getItem(key) ?? '[]');
    for (const entry of Array.isArray(saved) ? saved : []) {
      if (Number.isInteger(entry?.map) && entry.map >= 0 && typeof entry.name === 'string' && entry.name.trim()) {
        regions.set(entry.map, { map: entry.map, name: entry.name });
      }
    }
  } catch {
    // Unavailable browser storage should not block exploration.
  }
  const entries = () => Array.from(regions.values(), entry => ({ ...entry }));
  return {
    entries,
    visit(map, name) {
      if (current === map) return null;
      current = map;
      const discovered = !regions.has(map);
      const updated = regions.get(map)?.name !== name;
      if (updated) {
        regions.set(map, { map, name });
        try {
          storage?.setItem(key, JSON.stringify(entries()));
        } catch {
          // Keep the in-memory discovery even when persistence fails.
        }
      }
      return { map, name, discovered };
    },
  };
}

const WARNING = [[0, 0, WIDTH, 2 * S], [0, HEIGHT - 2 * S, WIDTH, 2 * S], [0, 0, 2 * S, HEIGHT], [WIDTH - 2 * S, 0, 2 * S, HEIGHT]];
const PALETTES = [
  { shadow: '39, 31, 66', light: '255, 213, 141', mist: '209, 147, 102', sun: [172, 37, 132] },
  { shadow: '20, 43, 57', light: '229, 242, 150', mist: '110, 155, 132', sun: [104, 29, 110] },
  { shadow: '24, 37, 75', light: '180, 239, 255', mist: '110, 173, 218', sun: [125, 49, 120] },
  { shadow: '39, 27, 71', light: '171, 214, 255', mist: '120, 111, 196', sun: [190, 83, 102] },
  { shadow: '37, 47, 48', light: '226, 208, 145', mist: '113, 163, 150', sun: [164, 53, 93] },
  { shadow: '45, 32, 62', light: '255, 220, 196', mist: '173, 145, 182', sun: [196, 70, 116] },
];
// Original pixel motifs on water or masonry, away from walkable cells. Paint
// before the camera crop so they never slide over actors or interaction cues.
const LANDMARKS = [
  // Pond reeds; forked notches on forest trunks; shallow lake wavelets.
  ['#bdb570', [[56,133,1,5],[54,132,1,3],[55,135,1,2],[58,131,1,4],[57,135,1,2]]],
  ['#c29b6c', [[86,42,1,5],[87,43,1,2],[88,42,1,2],[102,44,1,4],[103,44,2,1]]],
  ['#a1d5e2', [[42,74,5,1],[47,73,3,1],[52,76,6,1],[170,84,6,1],[176,83,3,1]]],
  // A split crystal vein, old water-level cuts, a leaded prism window.
  ['#baa8e2', [[75,70,1,6],[76,69,2,1],[73,75,2,1],[72,76,1,3],[76,73,1,1],[77,72,1,1]]],
  ['#b5bc94', [[89,37,1,14],[90,38,4,1],[90,42,2,1],[90,46,4,1],[90,50,2,1]]],
  ['#e8c5cf', [[186,29,1,11],[185,30,3,1],[184,31,1,7],[188,31,1,7],[185,38,3,1]]],
];
const color = (rgb, alpha) => `rgba(${rgb}, ${alpha})`;
const paintStops = (gradient, stops) => {
  for (const [at, value] of stops) gradient.addColorStop(at, value);
  return gradient;
};
const makeLayer = (width, height) => Object.assign(document.createElement('canvas'), { width, height });

export function createFieldRenderer(ctx, makeCanvas = makeLayer) {
  const camera = createCamera();
  const raw = makeCanvas(WIDTH, HEIGHT);
  const stage = makeCanvas(WIDTH, HEIGHT);
  const depth = makeCanvas(WIDTH, HEIGHT);
  const bloom = makeCanvas(WIDTH / 4, HEIGHT / 4);
  const rawCtx = raw.getContext('2d');
  const stageCtx = stage.getContext('2d');
  const depthCtx = depth.getContext('2d');
  const bloomCtx = bloom.getContext('2d');
  const highlights = bloomCtx.createImageData(bloom.width, bloom.height);
  const depthMask = paintStops(depthCtx.createLinearGradient(0, 0, 0, HEIGHT), [
    [0, 'rgba(0, 0, 0, 0.46)'], [0.24, 'transparent'],
    [0.77, 'transparent'], [1, 'rgba(0, 0, 0, 0.36)'],
  ]);
  const vignette = paintStops(ctx.createRadialGradient(120 * S, 77 * S, 48 * S, 120 * S, 77 * S, 145 * S), [
    [0, 'rgba(12, 13, 26, 0)'], [0.65, 'rgba(12, 13, 26, 0.11)'], [1, 'rgba(12, 13, 26, 0.53)'],
  ]);
  const grades = PALETTES.map(({ shadow, mist }) => ({
    shade: color(shadow, 0.27),
    fringe: paintStops(ctx.createLinearGradient(0, 0, 0, HEIGHT), [
      [0, color(shadow, 0.33)], [0.33, color(shadow, 0)], [0.62, color(mist, 0)],
      [0.89, color(mist, 0.11)], [1, color(mist, 0.29)],
    ]),
  }));

  return (frame, { map, x, y, battle = false, spotted = false, reduced = false, dt = 0, ts = 0, embeddedHud = false, cinematic = false }) => {
    const directFrame = battle || embeddedHud;
    const view = camera({ map, x, y, active: !directFrame, reduced, dt, cinematic });
    if (directFrame) {
      ctx.putImageData(frame, 0, 0);
      return;
    }

    const palette = PALETTES[map] ?? PALETTES[0];
    const grade = grades[map] ?? grades[0];
    // Both layers use the current frame at its original coordinates.
    if (spotted) rawCtx.putImageData(frame, 0, 0);
    stageCtx.putImageData(frame, 0, 0);
    const landmark = LANDMARKS[map];
    if (landmark) {
      stageCtx.fillStyle = landmark[0];
      stageCtx.globalAlpha = 0.64;
      for (const [lx, ly, lw, lh] of landmark[1]) stageCtx.fillRect(lx * S, ly * S, lw * S, lh * S);
      stageCtx.globalAlpha = 1;
    }
    ctx.save();
    ctx.imageSmoothingEnabled = false;
    ctx.drawImage(stage, view.x * S, view.y * S, view.width * S, view.height * S, 0, 0, WIDTH, HEIGHT);

    // Blend a defocused duplicate into the far/near edges, leaving the middle sharp.
    depthCtx.clearRect(0, 0, WIDTH, HEIGHT);
    depthCtx.filter = 'blur(2px)';
    depthCtx.drawImage(stage, view.x * S, view.y * S, view.width * S, view.height * S, 0, 0, WIDTH, HEIGHT);
    depthCtx.filter = 'none';
    depthCtx.globalCompositeOperation = 'destination-in';
    depthCtx.fillStyle = depthMask;
    depthCtx.fillRect(0, 0, WIDTH, HEIGHT);
    depthCtx.globalCompositeOperation = 'source-over';
    ctx.drawImage(depth, 0, 0);

    // Broad color grade, then a light pool anchored at a world position.
    ctx.globalCompositeOperation = 'multiply';
    ctx.fillStyle = grade.shade;
    ctx.fillRect(0, 0, WIDTH, HEIGHT);
    const sx = WIDTH / view.width;
    const sy = HEIGHT / view.height;
    const [worldX, worldY, radius] = palette.sun;
    const lightX = (worldX - view.x) * sx;
    const lightY = (worldY - view.y) * sy;
    ctx.globalCompositeOperation = 'screen';
    ctx.fillStyle = paintStops(ctx.createRadialGradient(lightX, lightY, 0, lightX, lightY, radius * sx), [
      [0, color(palette.light, 0.23)], [0.42, color(palette.light, 0.10)], [1, color(palette.light, 0)],
    ]);
    ctx.fillRect(0, 0, WIDTH, HEIGHT);

    // Bloom extracts the bright pixels only; the actual scene stays sharp.
    for (let by = 0; by < bloom.height; by++) {
      for (let bx = 0; bx < bloom.width; bx++) {
        const px = bx * 4 + 2;
        const py = by * 4 + 2;
        const from = (py * WIDTH + px) * 4;
        const to = (by * bloom.width + bx) * 4;
        const r = frame.data[from], g = frame.data[from + 1], b = frame.data[from + 2];
        const light = (Math.max(r, g, b) + (r + g + b) / 3) / 2;
        highlights.data[to] = r;
        highlights.data[to + 1] = g;
        highlights.data[to + 2] = b;
        highlights.data[to + 3] = clamp((light - 176) * 1.35, 0, 106);
      }
    }
    bloomCtx.putImageData(highlights, 0, 0);
    ctx.imageSmoothingEnabled = true;
    ctx.filter = 'blur(4px)';
    ctx.drawImage(bloom, view.x * S / 4, view.y * S / 4, view.width * S / 4, view.height * S / 4, 0, 0, WIDTH, HEIGHT);
    ctx.filter = 'none';

    // Haze and the lens vignette soften depth at the fringes, not the sprites.
    ctx.globalCompositeOperation = 'source-over';
    ctx.fillStyle = grade.fringe;
    ctx.fillRect(0, 0, WIDTH, HEIGHT);
    ctx.fillStyle = vignette;
    ctx.fillRect(0, 0, WIDTH, HEIGHT);
    if (!reduced) {
      ctx.fillStyle = color(palette.light, 0.37);
      for (let i = 0; i < 13; i++) {
        const px = ((i * 53 + ts * (0.004 + (i % 3) * 0.001) - view.x * S * 0.55) % WIDTH + WIDTH) % WIDTH;
        const py = ((i * 37 + 23 + Math.sin(ts / 1700 + i) * 5 - view.y * S * 0.45) % HEIGHT + HEIGHT) % HEIGHT;
        ctx.globalAlpha = 0.48 + Math.sin(ts / 930 + i) * 0.22;
        ctx.fillRect(Math.round(px), Math.round(py), i % 5 === 0 ? 2 : 1, 1);
      }
    }
    ctx.restore();

    if (spotted) {
      for (const rect of WARNING) ctx.drawImage(raw, ...rect, ...rect);
    }
  };
}

// Peta mini HUD: satu sel per petak untuk peta kecil; peta besar digabung per
// blok supaya jumlah simpul DOM dan ukuran string JSON tetap wajar.
const MINIMAP_MAX = 48;
const RANK = { '.': 0, '~': 1, '#': 2, 'e': 3, 'c': 4, 'n': 5, 'p': 6, '@': 7 };

export function minimapCells(state) {
  return minimapGrid(state, Infinity).cells;
}

function minimapGrid(state, max = MINIMAP_MAX) {
  if (!state || !Number.isInteger(state.w) || !Number.isInteger(state.h)
    || !Array.isArray(state.tiles) || state.tiles.length !== state.w * state.h) {
    return { cells: [], w: 0, h: 0 };
  }
  const step = Math.max(1, Math.ceil(Math.max(state.w, state.h) / max));
  const w = Math.ceil(state.w / step);
  const h = Math.ceil(state.h / step);
  const cells = new Array(w * h).fill('.');
  const put = (x, y, kind) => {
    const i = Math.floor(y / step) * w + Math.floor(x / step);
    if (RANK[kind] > RANK[cells[i]]) cells[i] = kind;
  };
  state.tiles.forEach((tile, i) => put(i % state.w, Math.floor(i / state.w), tile === 1 ? '#' : tile === 2 ? '~' : '.'));
  const mark = (list, kind) => {
    for (const [x, y] of list ?? []) {
      if (x >= 0 && x < state.w && y >= 0 && y < state.h) put(x, y, kind);
    }
  };
  mark(state.portals, 'p');
  mark(state.npcs, 'n');
  mark(state.chests, 'c');
  mark(state.enemies, 'e');
  if (state.px >= 0 && state.px < state.w && state.py >= 0 && state.py < state.h) put(state.px, state.py, '@');
  return { cells, w, h };
}

export function renderMinimap(container, state) {
  const grid = minimapGrid(state);
  if (!grid.cells.length) {
    container.replaceChildren();
    return;
  }
  container.style.gridTemplateColumns = `repeat(${grid.w}, 1fr)`;
  container.style.gridTemplateRows = `repeat(${grid.h}, 1fr)`;
  container.style.aspectRatio = `${grid.w} / ${grid.h}`;
  container.style.gap = grid.w > 24 ? '0px' : '1px';
  const doc = container.ownerDocument;
  container.replaceChildren(...grid.cells.map(kind => {
    const cell = doc.createElement('span');
    cell.dataset.kind = kind;
    return cell;
  }));
}

export function bindMinimap(container, intervalMs = 200, onState = null) {
  createMinimapToggle(container);
  let last = '';
  let lastState = null;
  let lastAt = -Infinity;
  return (engine, now = Date.now()) => {
    // get_minimap() menyerialkan seluruh grid; pada peta besar itu mahal,
    // jadi cukup beberapa kali per detik.
    if (now - lastAt < intervalMs) return;
    lastAt = now;
    const raw = engine?.get_minimap?.() ?? '';
    if (raw !== last) {
      last = raw;
      try {
        lastState = JSON.parse(raw);
        renderMinimap(container, lastState);
      } catch {
        lastState = null;
        container.replaceChildren();
      }
    }
    // Keadaan terakhir tetap dilaporkan walau peta tidak berubah: catatan bab
    // bisa berganti setelah dialog tanpa menggeser satu petak pun.
    onState?.(lastState);
  };
}

// Arah delapan penjuru untuk petunjuk tujuan di HUD.
const COMPASS = ['timur', 'tenggara', 'selatan', 'barat daya', 'barat', 'barat laut', 'utara', 'timur laut'];
const ARROWS = ['→', '↘', '↓', '↙', '←', '↖', '↑', '↗'];

function bearing(dx, dy) {
  const a = (Math.atan2(dy, dx) + Math.PI * 2) % (Math.PI * 2);
  return Math.round(a / (Math.PI / 4)) % 8;
}

// "42 petak timur" untuk satu titik yang diketahui.
function stepText(x, y, px, py) {
  const sector = bearing(x - px, y - py);
  const dist = Math.max(1, Math.round(Math.hypot(x - px, y - py)));
  return { sector, text: `${dist} petak ${COMPASS[sector]}` };
}

function portalLine(state, index) {
  const [x, y] = state?.portals?.[index] ?? [];
  if (!Number.isFinite(x) || !Number.isFinite(y)) return '';
  const { sector, text } = stepText(x, y, state.px ?? 0, state.py ?? 0);
  const name = state.portalNames?.[index];
  return `${ARROWS[sector]} ${name ? `Gerbang ke ${name}` : 'Gerbang'} · ${text}`;
}

// Petunjuk arah ke portal terdekat: "→ Gerbang ke Hutan Titik · 42 petak timur".
export function portalHint(state) {
  const portals = state?.portals;
  if (!Array.isArray(portals) || !portals.length) return '';
  const px = state.px ?? 0;
  const py = state.py ?? 0;
  let best = null;
  portals.forEach(([x, y], i) => {
    if (!Number.isFinite(x) || !Number.isFinite(y)) return;
    const d = Math.hypot(x - px, y - py);
    if (!best || d < best.d) best = { d, i };
  });
  return best ? portalLine(state, best.i) : '';
}

const FINISHED = /^selesai\b/i;

function goalText(chapter) {
  return String(chapter ?? '').trim().replace(/\s*[.!?:]\s*$/, '');
}

// Posisi kemunculan pertama (tanpa peduli huruf besar-kecil), -1 bila tidak ada.
function mentionAt(text, term) {
  if (!term) return -1;
  return text.toLocaleLowerCase('id').indexOf(String(term).toLocaleLowerCase('id'));
}

// Sasaran yang bisa dicocokkan ke isi catatan bab: NPC dan tujuan portal di
// peta ini. Yang disebut lebih dulu di catatan dianggap tujuan utama.
function chapterTargets(state, text) {
  const targets = [];
  const add = (label, at, x, y) => {
    if (at >= 0 && Number.isFinite(x) && Number.isFinite(y)) targets.push({ label, at, x, y });
  };
  (state?.npcNames ?? []).forEach((name, i) => {
    const [x, y] = state?.npcs?.[i] ?? [];
    add(name, mentionAt(text, name), x, y);
  });
  (state?.portalNames ?? []).forEach((name, i) => {
    const [x, y] = state?.portals?.[i] ?? [];
    add(`Gerbang ke ${name}`, mentionAt(text, name), x, y);
  });
  return targets.sort((a, b) => a.at - b.at);
}

function nearestChest(state) {
  const px = state?.px ?? 0;
  const py = state?.py ?? 0;
  let best = null;
  for (const [x, y] of state?.chests ?? []) {
    if (!Number.isFinite(x) || !Number.isFinite(y)) continue;
    const d = Math.hypot(x - px, y - py);
    if (!best || d < best.d) best = { d, x, y };
  }
  return best;
}

// Satu tujuan utama untuk HUD. Sebelum dialog, catatan bab menyebut Kakek
// sehingga Kakek yang ditunjuk; sesudahnya catatan berganti ke tujuan
// berikutnya. Portal hanya menjadi tujuan utama bila catatan tidak lagi
// memberi tujuan aktif, supaya portal pulang di wilayah baru tidak menipu.
export function objectiveHint(state, chapter = '') {
  const text = goalText(chapter);
  if (!text || FINISHED.test(text)) return portalHint(state);
  const px = state?.px ?? 0;
  const py = state?.py ?? 0;
  const target = chapterTargets(state, text)[0];
  if (target) return `◆ ${target.label} · ${stepText(target.x, target.y, px, py).text}`;
  if (/\bpeti\b/i.test(text)) {
    const chest = nearestChest(state);
    if (chest) return `◆ Peti terdekat · ${stepText(chest.x, chest.y, px, py).text}`;
  }
  // Tujuan aktif tapi belum bisa dilacak di peta ini: tampilkan teksnya saja,
  // jangan arahkan pemain ke portal pulang.
  return `◆ ${text}`;
}

// Tombol ringkas/buka untuk peta mini. Dibuat dari sini karena index.html
// hanya menyediakan wadah .minimap-wrap.
export function createMinimapToggle(container) {
  const wrap = container?.parentElement;
  const doc = container?.ownerDocument;
  if (!wrap || typeof doc?.createElement !== 'function' || typeof wrap.querySelector !== 'function') return null;
  if (wrap.querySelector('.minimap-toggle')) return null;
  const button = doc.createElement('button');
  button.type = 'button';
  button.className = 'minimap-toggle';
  if (container.id) button.setAttribute('aria-controls', container.id);
  const setCollapsed = collapsed => {
    wrap.classList?.toggle('is-collapsed', collapsed);
    button.setAttribute('aria-expanded', String(!collapsed));
    button.textContent = collapsed ? 'Peta ▸' : 'Peta ▾';
  };
  setCollapsed(false);
  button.addEventListener('click', () => setCollapsed(!wrap.classList?.contains('is-collapsed')));
  wrap.insertBefore(button, container);
  return button;
}
