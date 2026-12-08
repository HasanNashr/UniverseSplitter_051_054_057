const routes = [[1], [0, 2], [1, 3, 6], [2, 4], [3, 5], [4], [2, 7], [6]];

// Posisi tetap tiap wilayah pada peta jalur dunia (SVG 620x300).
export const WORLD_MAP_NODES = Object.freeze([
  { map: 0, x: 84, y: 196, labelDy: -16 },
  { map: 1, x: 168, y: 252 },
  { map: 2, x: 246, y: 192 },
  { map: 3, x: 336, y: 234 },
  { map: 4, x: 418, y: 182 },
  { map: 5, x: 500, y: 126 },
  { map: 6, x: 332, y: 112 },
  { map: 7, x: 430, y: 62 },
]);
const MAP_W = 620;
const MAP_H = 300;

// Pasangan wilayah unik untuk menggambar jalur.
export function worldRoutePairs() {
  const seen = new Set();
  const pairs = [];
  routes.forEach((neighbors, from) => {
    for (const to of neighbors) {
      const lo = Math.min(from, to);
      const hi = Math.max(from, to);
      const key = `${lo}-${hi}`;
      if (seen.has(key)) continue;
      seen.add(key);
      pairs.push([lo, hi]);
    }
  });
  return pairs;
}

// Peta jalur dunia bergaya jurnal JRPG: simpul wilayah, jalur, dan detail pilihan.
export function renderWorldMap(container, entries, current) {
  if (!container) return;
  const doc = container.ownerDocument;
  const ns = 'http://www.w3.org/2000/svg';
  const known = new Map(entries.map(({ map, name }) => [map, name]));
  const nodeAt = new Map(WORLD_MAP_NODES.map(node => [node.map, node]));
  const svg = doc.createElementNS(ns, 'svg');
  svg.setAttribute('viewBox', `0 0 ${MAP_W} ${MAP_H}`);
  svg.setAttribute('class', 'world-map-svg');
  svg.setAttribute('role', 'img');
  svg.setAttribute('aria-label', 'Peta jalur dunia Vector Valley');

  for (const [a, b] of worldRoutePairs()) {
    const na = nodeAt.get(a);
    const nb = nodeAt.get(b);
    const line = doc.createElementNS(ns, 'line');
    line.setAttribute('x1', na.x);
    line.setAttribute('y1', na.y);
    line.setAttribute('x2', nb.x);
    line.setAttribute('y2', nb.y);
    line.setAttribute('class', `wm-edge${known.has(a) && known.has(b) ? ' is-known' : ''}${a === current || b === current ? ' is-here' : ''}`);
    svg.append(line);
  }

  for (const node of WORLD_MAP_NODES) {
    const name = known.get(node.map);
    const g = doc.createElementNS(ns, 'g');
    g.setAttribute('class', `wm-node${name ? '' : ' is-unknown'}${node.map === current ? ' is-current' : ''}`);
    g.setAttribute('data-map', String(node.map));
    g.setAttribute('tabindex', '0');
    g.setAttribute('role', 'button');
    g.setAttribute('aria-label', name
      ? `${name}${node.map === current ? ', lokasi saat ini' : ''}`
      : 'Wilayah belum dijelajahi');
    const ring = doc.createElementNS(ns, 'circle');
    ring.setAttribute('cx', node.x);
    ring.setAttribute('cy', node.y);
    ring.setAttribute('r', node.map === current ? 13 : 9);
    ring.setAttribute('class', 'wm-ring');
    const dot = doc.createElementNS(ns, 'circle');
    dot.setAttribute('cx', node.x);
    dot.setAttribute('cy', node.y);
    dot.setAttribute('r', 3.5);
    dot.setAttribute('class', 'wm-dot');
    const label = doc.createElementNS(ns, 'text');
    label.setAttribute('x', node.x);
    label.setAttribute('y', node.y + (node.labelDy ?? 26));
    label.setAttribute('text-anchor', 'middle');
    label.setAttribute('class', 'wm-label');
    label.textContent = name ?? '?';
    g.append(ring, dot, label);
    svg.append(g);
  }

  const detail = doc.createElement('p');
  detail.className = 'wm-detail';
  detail.setAttribute('role', 'status');
  detail.textContent = 'Pilih wilayah untuk melihat jalurnya.';

  function select(map) {
    const name = known.get(map);
    if (!name) {
      detail.textContent = 'Wilayah belum dijelajahi.';
      return;
    }
    const neighbors = routes[map].map(next => known.get(next) ?? 'wilayah belum dijelajahi');
    detail.textContent = `${name}${map === current ? ' · lokasi saat ini' : ''} · terhubung ke ${neighbors.join(', ')}.`;
  }
  svg.addEventListener('click', event => {
    const node = event.target.closest?.('.wm-node');
    if (node) select(Number(node.dataset.map));
  });
  svg.addEventListener('keydown', event => {
    if (event.key !== 'Enter' && event.key !== ' ') return;
    const node = event.target.closest?.('.wm-node');
    if (!node) return;
    event.preventDefault();
    select(Number(node.dataset.map));
  });

  container.replaceChildren(svg, detail);
}

export function renderWorldRoutes(list, entries, current) {
  const known = new Map(entries.map(({ map, name }) => [map, name]));
  const doc = list.ownerDocument;
  list.replaceChildren(...routes.map((neighbors, id) => {
    const row = doc.createElement('li');
    const name = doc.createElement('strong');
    const links = doc.createElement('span');
    row.dataset.region = id;
    name.textContent = known.get(id) ?? '?';
    if (!known.has(id)) {
      row.dataset.unknown = '';
      row.setAttribute('aria-label', 'Wilayah belum dijelajahi');
      row.title = 'Wilayah belum dijelajahi';
    } else {
      const destinations = neighbors.map(next => known.get(next) ?? 'wilayah belum dijelajahi');
      links.className = 'sr-only';
      links.textContent = ` Terhubung ke ${destinations.join(', ')}.`;
    }
    if (id === current) row.setAttribute('aria-current', 'location');
    row.append(name, links);
    return row;
  }));
}

export function createBestiary(list, storage, profile) {
  const key = `vector-valley:bestiary:v1:${profile}`;
  const foes = new Map();
  try {
    const saved = JSON.parse(storage?.getItem(key) ?? '[]');
    for (const [name, hp, revealed] of saved) {
      if (typeof name === 'string' && Number.isInteger(hp) && Number.isInteger(revealed)) {
        foes.set(name, [hp, revealed]);
      }
    }
  } catch {
    // A new journal is available when loading is unavailable.
  }

  function render() {
    const doc = list.ownerDocument;
    const rows = Array.from(foes, ([name, [hp, revealed]]) => {
      const row = doc.createElement('li');
      const heading = doc.createElement('strong');
      heading.textContent = name;
      const weak = [revealed & 1 && 'Serang', revealed & 2 && 'Berat'].filter(Boolean);
      row.append(heading, ` · ${hp} HP · Kelemahan: ${weak.join(', ') || 'belum terungkap'}`);
      return row;
    });
    if (!rows.length) {
      const empty = doc.createElement('li');
      empty.textContent = 'Lawan yang ditemui akan tercatat di sini.';
      rows.push(empty);
    }
    list.replaceChildren(...rows);
  }

  render();
  return state => {
    if (!state?.foe) return;
    const old = foes.get(state.foe);
    const hp = Math.max(old?.[0] ?? 0, state.max_hp);
    const revealed = (old?.[1] ?? 0) | state.revealed;
    if (old?.[0] === hp && old[1] === revealed) return;
    foes.set(state.foe, [hp, revealed]);
    try {
      storage?.setItem(key, JSON.stringify(Array.from(foes, ([name, data]) => [name, ...data])));
    } catch {
      // Discoveries remain visible during this session.
    }
    render();
  };
}
