// Jurnal · teka-teki Gerbang Vektor Menara.
// Mesin WASM tetap yang memutuskan jawaban; modul ini hanya menyajikan
// keadaan JSON terstruktur dan meneruskan resultan yang diketik pemain.

const LETTERS = 'abcdef';
const ARROW_COLORS = ['#e8c07d', '#8fd3c7', '#e39ac0', '#a9c3ef', '#d8b4e2', '#c9d17e'];
const SVG_NS = 'http://www.w3.org/2000/svg';

function validTerms(terms) {
  if (!Array.isArray(terms)) return [];
  return terms.filter(term => Array.isArray(term)
    && term.length === 2
    && term.every(value => Number.isFinite(value)));
}

export function formatTerms(terms) {
  return validTerms(terms).map(([x, y]) => `(${x}, ${y})`).join(' + ');
}

export function vectorSum(terms) {
  return validTerms(terms).reduce(([ax, ay], [bx, by]) => [ax + bx, ay + by], [0, 0]);
}

// Model papan koordinat murni (tanpa DOM) supaya bisa diuji di Node: grid
// bilangan bulat, dua sumbu, dan tepat satu panah per vektor yang diberikan.
export function vectorBoard(terms, { width = 180, height = 140, pad = 16 } = {}) {
  const list = validTerms(terms);
  let minX = 0;
  let maxX = 0;
  let minY = 0;
  let maxY = 0;
  for (const [x, y] of list) {
    minX = Math.min(minX, x);
    maxX = Math.max(maxX, x);
    minY = Math.min(minY, y);
    maxY = Math.max(maxY, y);
  }
  // Satu petak ruang untuk label di luar ujung panah, dan grid minimal 4x4.
  minX = Math.floor(minX) - 1;
  maxX = Math.ceil(maxX) + 1;
  minY = Math.floor(minY) - 1;
  maxY = Math.ceil(maxY) + 1;
  while (maxX - minX < 4) maxX += 1;
  while (maxY - minY < 4) maxY += 1;
  const unit = Math.min((width - pad * 2) / (maxX - minX), (height - pad * 2) / (maxY - minY));
  const offsetX = (width - (maxX - minX) * unit) / 2;
  const offsetY = (height - (maxY - minY) * unit) / 2;
  const sx = x => offsetX + (x - minX) * unit;
  const sy = y => offsetY + (maxY - y) * unit;
  const origin = { x: sx(0), y: sy(0) };
  const grid = [];
  for (let x = minX; x <= maxX; x++) grid.push({ axis: 'x', value: x, x1: sx(x), y1: sy(minY), x2: sx(x), y2: sy(maxY) });
  for (let y = minY; y <= maxY; y++) grid.push({ axis: 'y', value: y, x1: sx(minX), y1: sy(y), x2: sx(maxX), y2: sy(y) });
  const axes = [
    { axis: 'x', x1: sx(minX), y1: origin.y, x2: sx(maxX), y2: origin.y },
    { axis: 'y', x1: origin.x, y1: sy(minY), x2: origin.x, y2: sy(maxY) },
  ];
  const ticks = [];
  for (let x = minX; x <= maxX; x++) {
    if (x !== 0) ticks.push({ axis: 'x', value: x, x: sx(x), y: origin.y + 9 });
  }
  for (let y = minY; y <= maxY; y++) {
    if (y !== 0) ticks.push({ axis: 'y', value: y, x: origin.x - 4, y: sy(y) + 3 });
  }
  const arrows = list.map(([x, y], i) => {
    const end = { x: sx(x), y: sy(y) };
    const angle = Math.atan2(end.y - origin.y, end.x - origin.x);
    const size = Math.min(7, Math.max(4, unit * 0.3));
    const cos = Math.cos(angle);
    return {
      index: i,
      letter: LETTERS[i] ?? String(i + 1),
      x, y, color: ARROW_COLORS[i % ARROW_COLORS.length],
      x1: origin.x, y1: origin.y, x2: end.x, y2: end.y,
      head: [
        [end.x, end.y],
        [end.x - size * Math.cos(angle - 0.48), end.y - size * Math.sin(angle - 0.48)],
        [end.x - size * Math.cos(angle + 0.48), end.y - size * Math.sin(angle + 0.48)],
      ],
      labelX: end.x + cos * (size + 7),
      labelY: end.y + Math.sin(angle) * (size + 7),
      anchor: cos < -0.35 ? 'end' : cos > 0.35 ? 'start' : 'middle',
    };
  });
  return { width, height, minX, maxX, minY, maxY, unit, origin, grid, axes, ticks, arrows };
}

// Umpan balik komponen tanpa membocorkan resultan: sebut sumbu yang salah,
// lalu satu petunjuk singkat yang sesuai jenis kekeliruannya.
export function gateFeedback(terms, x, y) {
  const [sumX, sumY] = vectorSum(terms);
  const checks = [];
  if (x !== sumX) checks.push({ axis: 'X', typed: x, expected: sumX });
  if (y !== sumY) checks.push({ axis: 'Y', typed: y, expected: sumY });
  const message = checks.map(({ axis, typed, expected }) => {
    const signSlip = typed !== 0 && expected !== 0
      && Math.sign(typed) !== Math.sign(expected) && Math.abs(typed) === Math.abs(expected);
    return signSlip
      ? `Komponen ${axis} belum tepat. Cek tanda minus saat menjumlahkan komponen ${axis}.`
      : `Komponen ${axis} belum tepat. Jumlahkan ulang komponen ${axis} dari ketiga vektor.`;
  }).join(' ');
  return { wrong: checks.map(check => check.axis), message };
}

function svgNode(doc, name, attrs = {}, text = '') {
  const node = doc.createElementNS(SVG_NS, name);
  for (const [key, value] of Object.entries(attrs)) node.setAttribute(key, String(value));
  if (text) node.textContent = text;
  return node;
}

function boardGroup(doc, className, children) {
  const group = svgNode(doc, 'g', { class: className });
  group.append(...children);
  return group;
}

// Papan koordinat: grid, sumbu berlabel, dan panah untuk tiap vektor soal.
// Resultan tidak pernah digambar supaya jawaban tidak bocor.
export function drawVectorBoard(svg, terms) {
  const doc = svg?.ownerDocument;
  if (!doc?.createElementNS) return;
  const model = vectorBoard(terms);
  svg.setAttribute('viewBox', `0 0 ${model.width} ${model.height}`);
  if (typeof svg.replaceChildren !== 'function') return;
  const origin = svgNode(doc, 'circle', { cx: model.origin.x, cy: model.origin.y, r: 2.2, class: 'board-origin' });
  svg.replaceChildren(
    boardGroup(doc, 'board-grid', model.grid.map(line => svgNode(doc, 'line', {
      x1: line.x1, y1: line.y1, x2: line.x2, y2: line.y2, class: 'board-grid-line',
    }))),
    boardGroup(doc, 'board-axes', [
      ...model.axes.map(line => svgNode(doc, 'line', {
        x1: line.x1, y1: line.y1, x2: line.x2, y2: line.y2, class: 'board-axis',
      })),
      svgNode(doc, 'text', { x: model.axes[0].x2 - 2, y: model.origin.y - 5, class: 'board-axis-label', 'text-anchor': 'end' }, 'x'),
      svgNode(doc, 'text', { x: model.origin.x + 5, y: model.axes[1].y2 + 9, class: 'board-axis-label' }, 'y'),
      svgNode(doc, 'text', { x: model.origin.x + 4, y: model.origin.y + 11, class: 'board-tick-label' }, 'O'),
    ]),
    boardGroup(doc, 'board-ticks', model.ticks.map(tick => svgNode(doc, 'text', {
      x: tick.x, y: tick.y, class: 'board-tick-label',
      'text-anchor': tick.axis === 'x' ? 'middle' : 'end',
    }, String(tick.value)))),
    boardGroup(doc, 'board-vectors', model.arrows.flatMap(arrow => [
      svgNode(doc, 'line', {
        x1: arrow.x1, y1: arrow.y1, x2: arrow.x2, y2: arrow.y2,
        stroke: arrow.color, class: 'board-arrow-line',
      }),
      svgNode(doc, 'polygon', {
        points: arrow.head.map(([x, y]) => `${x},${y}`).join(' '),
        fill: arrow.color, class: 'board-arrow-head',
      }),
      svgNode(doc, 'text', {
        x: arrow.labelX, y: arrow.labelY, fill: arrow.color,
        'text-anchor': arrow.anchor, class: 'board-arrow-label',
      }, `${arrow.letter} (${arrow.x}, ${arrow.y})`),
    ])),
    origin,
  );
  if (svg.dataset) svg.dataset.vectors = String(model.arrows.length);
}

function createBoardFigure(menu, form) {
  const doc = menu?.ownerDocument;
  if (!doc?.createElement || typeof form?.prepend !== 'function') return null;
  const existing = form.querySelector?.('#vector-board');
  if (existing) return existing;
  const figure = doc.createElement('figure');
  figure.id = 'vector-board';
  figure.className = 'vector-board';
  const svg = doc.createElementNS(SVG_NS, 'svg');
  svg.setAttribute('role', 'img');
  svg.setAttribute('aria-label', 'Grid koordinat dengan panah vektor arus yang diberikan.');
  figure.append(svg);
  const caption = doc.createElement('figcaption');
  caption.textContent = 'Tiap kotak 1 satuan. Panah adalah vektor yang diberikan.';
  figure.append(caption);
  form.prepend(figure);
  return figure;
}

export function bindVectorGate(menu, getEngine) {
  const field = id => menu.querySelector('#' + id);
  const form = field('vector-gate');
  const xInput = field('vector-x');
  const yInput = field('vector-y');
  const terms = field('vector-terms');
  const progress = field('vector-gate-progress');
  const message = field('vector-message');
  const board = createBoardFigure(menu, form);
  let latest = null;

  function readState() {
    try {
      return JSON.parse(getEngine()?.get_vector_gate?.() ?? 'null');
    } catch {
      return null;
    }
  }

  // Input tetap ramah keyboard: label komponen eksplisit dan tanpa saran isi
  // otomatis yang bisa menimpa angka sebelumnya.
  xInput?.setAttribute?.('aria-label', 'Komponen X');
  yInput?.setAttribute?.('aria-label', 'Komponen Y');
  for (const input of [xInput, yInput]) {
    input?.setAttribute?.('autocomplete', 'off');
    input?.setAttribute?.('enterkeyhint', 'go');
  }

  function markInvalid(input, invalid) {
    if (invalid) input?.setAttribute?.('aria-invalid', 'true');
    else input?.removeAttribute?.('aria-invalid');
  }

  function refresh() {
    const state = readState();
    if (!state) return;
    latest = state;
    terms.textContent = formatTerms(state.terms);
    form.hidden = !state.near || state.solved;
    progress.textContent = state.solved
      ? 'Gerbang vektor Menara Prisma sudah terbuka.'
      : state.near
        ? 'Jumlahkan arus di papan, lalu isi resultannya.'
        : 'Baca papan juru ukur di Menara Prisma, lalu buka Jurnal di dekatnya.';
    if (board) drawVectorBoard(board.querySelector('svg'), state.terms);
  }

  form.addEventListener('submit', event => {
    event.preventDefault();
    const x = xInput.valueAsNumber;
    const y = yInput.valueAsNumber;
    if (!Number.isInteger(x) || !Number.isInteger(y)) return;
    const solved = Boolean(getEngine()?.solve_vector_gate(x, y));
    markInvalid(xInput, false);
    markInvalid(yInput, false);
    if (solved) {
      message.textContent = 'Gerbang vektor terbuka.';
    } else {
      const feedback = gateFeedback((latest ?? readState())?.terms, x, y);
      message.textContent = feedback.message || 'Resultan belum cocok. Jumlahkan ulang ketiga arus.';
      const badX = feedback.wrong.includes('X');
      const badY = feedback.wrong.includes('Y');
      markInvalid(xInput, badX);
      markInvalid(yInput, badY);
      // Isian lama dipertahankan; fokus pindah ke komponen yang perlu dicek.
      const target = badX ? xInput : badY ? yInput : null;
      target?.focus?.();
      target?.select?.();
    }
    refresh();
  });

  menu.addEventListener('close', () => {
    message.textContent = '';
  });

  return refresh;
}
