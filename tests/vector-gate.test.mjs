import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import {
  bindVectorGate, drawVectorBoard, formatTerms, gateFeedback, vectorBoard, vectorSum,
} from '../public/vector-gate.mjs';

function fakeField(extra = {}) {
  return Object.assign(new EventTarget(), {
    hidden: false,
    textContent: '',
    valueAsNumber: 0,
    attrs: {},
    focused: 0,
    setAttribute(name, value) { this.attrs[name] = String(value); },
    removeAttribute(name) { delete this.attrs[name]; },
    focus() { this.focused += 1; },
    select() {},
    ...extra,
  });
}

function mount(state, solve) {
  const fields = {
    'vector-gate': fakeField(),
    'vector-x': fakeField({ valueAsNumber: 4 }),
    'vector-y': fakeField({ valueAsNumber: 5 }),
    'vector-terms': fakeField(),
    'vector-gate-progress': fakeField(),
    'vector-message': fakeField(),
  };
  const menu = new EventTarget();
  menu.querySelector = id => fields[id.replace(/^#/, '')];
  const calls = [];
  const engine = {
    get_vector_gate: () => JSON.stringify(state),
    solve_vector_gate: (x, y) => {
      calls.push([x, y]);
      return solve ? solve(state, x, y) : false;
    },
  };
  const refresh = bindVectorGate(menu, () => engine);
  return { fields, menu, refresh, calls };
}

const terms = [[2, -1], [3, 2], [-1, 4]];

test('formatTerms renders valid vectors and drops malformed ones', () => {
  assert.equal(formatTerms(terms), '(2, -1) + (3, 2) + (-1, 4)');
  assert.equal(formatTerms([[1, 2], 'x', [3], [4, 5]]), '(1, 2) + (4, 5)');
  assert.equal(formatTerms(null), '');
  assert.equal(formatTerms(undefined), '');
});

test('the form only appears near the sign and hides once solved', () => {
  const away = mount({ near: false, solved: false, terms });
  away.refresh();
  assert.equal(away.fields['vector-gate'].hidden, true);
  assert.match(away.fields['vector-gate-progress'].textContent, /Menara Prisma/);

  const near = mount({ near: true, solved: false, terms });
  near.refresh();
  assert.equal(near.fields['vector-gate'].hidden, false);
  assert.equal(near.fields['vector-terms'].textContent, '(2, -1) + (3, 2) + (-1, 4)');
  assert.match(near.fields['vector-gate-progress'].textContent, /Jumlahkan/);

  const solved = mount({ near: true, solved: true, terms });
  solved.refresh();
  assert.equal(solved.fields['vector-gate'].hidden, true);
  assert.match(solved.fields['vector-gate-progress'].textContent, /sudah terbuka/);
});

test('submitting forwards the typed resultant and reports the engine verdict', () => {
  const state = { near: true, solved: false, terms };
  const wrong = mount(state, () => false);
  wrong.refresh();
  wrong.fields['vector-gate'].dispatchEvent(new Event('submit'));
  assert.deepEqual(wrong.calls, [[4, 5]]);
  assert.match(wrong.fields['vector-message'].textContent, /belum cocok/);

  const right = mount(state, (s) => { s.solved = true; return true; });
  right.refresh();
  right.fields['vector-gate'].dispatchEvent(new Event('submit'));
  assert.equal(right.fields['vector-message'].textContent, 'Gerbang vektor terbuka.');
  assert.equal(right.fields['vector-gate'].hidden, true, 'form menutup setelah terjawab');
});

test('a wrong resultant keeps the entries and points at the component to recheck', () => {
  const state = { near: true, solved: false, terms };
  const { fields } = mount(state, () => false);
  fields['vector-x'].valueAsNumber = 2;
  fields['vector-y'].valueAsNumber = 5;
  fields['vector-gate'].dispatchEvent(new Event('submit'));
  const message = fields['vector-message'].textContent;
  assert.match(message, /Komponen X/);
  assert.doesNotMatch(message, /Komponen Y/);
  assert.doesNotMatch(message, /4|5/, 'jangan membocorkan resultan');
  assert.equal(fields['vector-x'].valueAsNumber, 2, 'isian X dipertahankan');
  assert.equal(fields['vector-y'].valueAsNumber, 5, 'isian Y dipertahankan');
  assert.equal(fields['vector-x'].attrs['aria-invalid'], 'true');
  assert.equal(fields['vector-y'].attrs['aria-invalid'], undefined);
  assert.equal(fields['vector-x'].focused, 1, 'fokus pindah ke komponen yang salah');
});

test('feedback names each wrong component and only hints at a sign slip when it fits', () => {
  assert.deepEqual(gateFeedback(terms, 4, 5), { wrong: [], message: '' });
  assert.deepEqual(gateFeedback(terms, -4, 5).wrong, ['X']);
  assert.match(gateFeedback(terms, -4, 5).message, /tanda minus/);
  assert.deepEqual(gateFeedback(terms, 4, -5).wrong, ['Y']);
  assert.match(gateFeedback(terms, 4, -5).message, /Komponen Y/);
  const both = gateFeedback(terms, 1, 1);
  assert.deepEqual(both.wrong, ['X', 'Y']);
  assert.match(both.message, /Komponen X/);
  assert.match(both.message, /Komponen Y/);
  assert.doesNotMatch(gateFeedback(terms, 1, 1).message, /tanda minus/, 'bukan kesalahan tanda');
  for (const message of [gateFeedback(terms, 1, 1).message, gateFeedback(terms, -4, 5).message]) {
    assert.doesNotMatch(message, /4|5/, 'tidak menyebut resultan');
  }
});

test('the coordinate board draws only the given vectors with axes and arrow labels', () => {
  const board = vectorBoard(terms);
  assert.equal(board.arrows.length, 3);
  assert.deepEqual(board.arrows.map(({ x, y }) => [x, y]), terms);
  assert.deepEqual(board.arrows.map(arrow => arrow.letter), ['a', 'b', 'c']);
  assert.equal(board.axes.length, 2);
  assert.equal(board.axes[0].y1, board.axes[0].y2, 'sumbu X mendatar');
  assert.equal(board.axes[1].x1, board.axes[1].x2, 'sumbu Y tegak');
  assert.ok(board.origin.x > 0 && board.origin.x < board.width);
  assert.ok(board.origin.y > 0 && board.origin.y < board.height);
  // (2, -1): ke kanan, dan ke bawah di layar karena sumbu Y terbalik.
  assert.ok(board.arrows[0].x2 > board.origin.x && board.arrows[0].y2 > board.origin.y);
  // Resultan (4, 5) tidak pernah menjadi panah.
  assert.ok(!board.arrows.some(({ x, y }) => x === 4 && y === 5));
  // Grid mencakup rentang bilangan bulat di sekitar semua vektor.
  assert.ok(board.grid.some(line => line.axis === 'x' && line.value === -2));
  assert.ok(board.grid.some(line => line.axis === 'y' && line.value === 5));
  assert.equal(board.ticks.filter(tick => tick.axis === 'y').length, board.maxY - board.minY);
  // Vektor rusak dilewati, bukan digambar.
  assert.equal(vectorBoard([[1, 2], 'x', [3], [4, 5]]).arrows.length, 2);
  assert.deepEqual(vectorBoard([]).arrows, []);
  assert.deepEqual(vectorSum(terms), [4, 5]);
});

test('drawing the board emits grouped SVG without the resultant', () => {
  const make = name => ({
    name, attrs: {}, children: [], textContent: '',
    setAttribute(key, value) { this.attrs[key] = String(value); },
    append(...nodes) { this.children.push(...nodes); },
  });
  const svg = {
    ownerDocument: { createElementNS: (ns, name) => make(name) },
    attrs: {}, dataset: {},
    setAttribute(key, value) { this.attrs[key] = String(value); },
    replaceChildren(...nodes) { this.children = nodes; },
  };
  drawVectorBoard(svg, terms);
  assert.equal(svg.attrs.viewBox, '0 0 180 140');
  const groups = svg.children.filter(node => node.name === 'g');
  const vectors = groups.find(group => group.attrs.class === 'board-vectors');
  assert.equal(vectors.children.filter(node => node.name === 'line').length, 3);
  assert.deepEqual(
    vectors.children.filter(node => node.name === 'text').map(node => node.textContent),
    ['a (2, -1)', 'b (3, 2)', 'c (-1, 4)'],
  );
  const axes = groups.find(group => group.attrs.class === 'board-axes');
  assert.deepEqual(axes.children.filter(node => node.name === 'text').map(node => node.textContent), ['x', 'y', 'O']);
  const [xLabel, yLabel, originLabel] = axes.children.filter(node => node.name === 'text');
  assert.ok(Number(xLabel.attrs.x) > Number(originLabel.attrs.x), 'label x di ujung kanan');
  assert.ok(Number(yLabel.attrs.y) < Number(originLabel.attrs.y), 'label y di ujung atas');
  assert.ok(!JSON.stringify(svg.children).includes('(4, 5)'), 'resultan tidak digambar');
});

test('non-integer input is ignored and malformed engine JSON does not throw', () => {
  const { fields, calls } = mount({ near: true, solved: false, terms }, () => true);
  fields['vector-x'].valueAsNumber = Number.NaN;
  fields['vector-gate'].dispatchEvent(new Event('submit'));
  assert.deepEqual(calls, []);

  const menu = new EventTarget();
  menu.querySelector = id => ({
    '#vector-gate': fakeField(),
    '#vector-x': fakeField(),
    '#vector-y': fakeField(),
    '#vector-terms': fakeField(),
    '#vector-gate-progress': fakeField(),
    '#vector-message': fakeField(),
  })[id];
  const refresh = bindVectorGate(menu, () => ({ get_vector_gate: () => 'rusak' }));
  assert.doesNotThrow(() => refresh());
});

function fakeElement(tag) {
  return {
    tag, id: '', className: '', textContent: '', attrs: {}, children: [],
    setAttribute(name, value) { this.attrs[name] = String(value); },
    append(...nodes) { this.children.push(...nodes); },
    replaceChildren(...nodes) { this.children = nodes; },
    querySelector(selector) {
      const matches = node => (selector.startsWith('#') ? '#' + node.id === selector : node.tag === selector);
      const walk = node => (matches(node) ? node : node.children.map(walk).find(Boolean));
      return this.children.map(walk).find(Boolean) ?? null;
    },
  };
}

test('the binder builds the coordinate board inside the existing section', () => {
  const form = Object.assign(new EventTarget(), fakeElement('form'), {
    hidden: false,
    prepend(node) { this.children.unshift(node); },
  });
  const fields = {
    'vector-gate': form,
    'vector-x': fakeField({ valueAsNumber: 4 }),
    'vector-y': fakeField({ valueAsNumber: 5 }),
    'vector-terms': fakeField(),
    'vector-gate-progress': fakeField(),
    'vector-message': fakeField(),
  };
  const menu = new EventTarget();
  menu.querySelector = id => fields[id.replace(/^#/, '')];
  const doc = {
    createElement: tag => Object.assign(fakeElement(tag), { ownerDocument: doc }),
    createElementNS: (ns, tag) => Object.assign(fakeElement(tag), { ownerDocument: doc }),
  };
  menu.ownerDocument = doc;
  const engine = {
    get_vector_gate: () => JSON.stringify({ near: true, solved: false, terms }),
    solve_vector_gate: () => false,
  };
  const refresh = bindVectorGate(menu, () => engine);
  refresh();
  const figure = form.children.find(child => child.id === 'vector-board');
  assert.ok(figure, 'figure dibuat dinamis, index.html tidak diubah');
  const svg = figure.children.find(child => child.tag === 'svg');
  assert.ok(svg);
  const vectors = svg.children
    .filter(node => node.tag === 'g')
    .find(group => group.attrs.class === 'board-vectors');
  assert.equal(vectors.children.filter(node => node.tag === 'line').length, 3);
  assert.deepEqual(
    vectors.children.filter(node => node.tag === 'text').map(node => node.textContent),
    ['a (2, -1)', 'b (3, 2)', 'c (-1, 4)'],
  );
});

test('the journal markup wires the vector gate section and binder', () => {
  const html = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');
  assert.match(html, /id="vector-gate-heading"/);
  assert.match(html, /id="vector-gate"/);
  assert.match(html, /id="vector-terms"/);
  assert.match(html, /id="vector-x"/);
  assert.match(html, /id="vector-y"/);
  assert.match(html, /import \{ bindVectorGate \} from '\.\/vector-gate\.mjs'/);
  assert.match(html, /bindVectorGate\(fieldMenu, \(\) => engine\)/);
  assert.match(html, /refreshVectorGate\(\)/);
});
