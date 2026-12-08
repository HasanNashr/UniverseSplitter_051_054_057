import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { bindVectorGate, formatTerms } from '../public/vector-gate.mjs';

function fakeField(extra = {}) {
  return Object.assign(new EventTarget(), {
    hidden: false,
    textContent: '',
    valueAsNumber: 0,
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
