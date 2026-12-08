import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';

const page = () => readFile(new URL('../public/index.html', import.meta.url), 'utf8');

function talismanFixture() {
  const data = new Map();
  const storage = { getItem: key => data.get(key), setItem: (key, value) => data.set(key, value) };
  const calls = [];
  const engine = { set_talisman(index) { calls.push(index); return true; } };
  const options = [0, 1, 2, 3].map(value => Object.assign(new EventTarget(), { value: String(value) }));
  const status = { textContent: '' };
  const choose = index => {
    for (const option of options) option.checked = Number(option.value) === index;
    options[index].dispatchEvent(new Event('change'));
  };
  const selected = () => options.findIndex(option => option.checked);
  return { data, storage, calls, engine, options, status, choose, selected };
}

test('equipping from the menu restores one choice for the same account only', async () => {
  const html = await page();
  const menu = html.match(/<dialog[^>]*id="field-menu"[^>]*>([\s\S]*?)<\/dialog>/)[1];
  assert.deepEqual([...menu.matchAll(/type="radio" name="talisman" value="([0-3])"/g)].map(match => match[1]), ['0', '1', '2', '3']);
  for (const effect of ['+1 AP', 'Mengurangi kerusakan', '+1 BP']) assert.ok(menu.includes(effect));
  assert.match(html, /attachTalisman\(engine, profile\)/);
  assert.match(html, /attachTalisman\(null\)/);
  const save = html.split("saveBtn.addEventListener('click'")[1];
  assert.doesNotMatch(save.match(/JSON\.stringify\(\{[\s\S]*?\}\)/)[0], /talisman/i);

  const { bindTalisman } = await import('../public/expedition.mjs');
  const f = talismanFixture();
  const attach = bindTalisman(f.options, f.status, f.storage);
  attach(f.engine, 51);
  assert.equal(f.selected(), 0);
  f.choose(1);
  f.choose(3);
  assert.equal(f.selected(), 3);
  assert.match(f.status.textContent, /Kompas/);
  assert.equal(f.data.size, 1);
  const reload = talismanFixture();
  const attachReload = bindTalisman(reload.options, reload.status, f.storage);
  attachReload(reload.engine, 54);
  assert.equal(reload.selected(), 0);
  attachReload(reload.engine, 51);
  assert.equal(reload.selected(), 3);
  reload.choose(0);
  attachReload(reload.engine, 51);
  assert.equal(reload.selected(), 0);
  assert.deepEqual(reload.calls, [0, 3, 0, 0]);
});

test('chapter flags restore after the map and save only changes per account', async () => {
  const html = await page();
  assert.ok(html.indexOf('engine.set_map(savedMap, data.pos_x, data.pos_y)') < html.indexOf('restoreStoryProgress(engine, storage, profile)'));
  assert.match(html, /function loop\(ts\)[\s\S]*?engine\.update\(\)[\s\S]*?syncStoryProgress\(\)/);
  const save = html.split("saveBtn.addEventListener('click'")[1];
  assert.doesNotMatch(save.match(/JSON\.stringify\(\{[\s\S]*?\}\)/)[0], /flags|story/i);

  const { restoreStoryProgress } = await import('../public/expedition.mjs');
  const data = new Map();
  const writes = [];
  const storage = {
    getItem: key => data.get(key),
    setItem(key, value) { writes.push(value); data.set(key, value); },
  };
  let flags;
  let map = 4;
  const engine = {
    set_story_flags(value) { flags = map >= 4 ? value | 1 : value; },
    get_story_flags: () => flags,
  };
  const sync = restoreStoryProgress(engine, storage, 51);
  assert.equal(flags, 1, 'let WASM infer the prerequisite for a legacy save');
  sync();
  assert.deepEqual(writes, ['1']);
  flags = 7;
  sync();
  sync();
  assert.deepEqual(writes, ['1', '7']);
  map = 0;
  restoreStoryProgress(engine, storage, 54);
  assert.equal(flags, 0);
  restoreStoryProgress(engine, storage, 51);
  assert.equal(flags, 7);
  assert.deepEqual(writes, ['1', '7']);
});

test('chapter notes use the current quest text in the play area and in the menu', async () => {
  const html = await page();
  assert.match(html, /class="chapter-note"[^>]*>\s*<h2[^>]*>Catatan Bab<\/h2>\s*<p id="chapter-text"/);
  assert.match(html, /<dialog[^>]*id="field-menu"[^>]*>[\s\S]*?<h3[^>]*>Catatan Bab<\/h3>\s*<p id="menu-chapter-text"[\s\S]*?Progres bab disimpan per akun hanya di peramban ini\.[\s\S]*?<\/dialog>/);
  assert.match(html, /function loop\(ts\)[\s\S]*?drawChapterNote\(engine\)/);

  const { bindChapterNote } = await import('../public/expedition.mjs');
  const updates = [[], []];
  const labels = updates.map(history => ({ set textContent(text) { history.push(text); } }));
  let quest = 'Cari Kristal Proyeksi.';
  const engine = { get_quest_text: () => quest };
  const render = bindChapterNote(...labels);
  render(engine);
  render(engine);
  quest = 'Lanjutkan ke Menara Prisma.';
  render(engine);
  for (const history of updates) assert.deepEqual(history, ['Cari Kristal Proyeksi.', 'Lanjutkan ke Menara Prisma.']);
});

test('side quest journal reads structured WASM state and ignores malformed payloads', async () => {
  const html = await page();
  assert.match(html, /<h3 class="eyebrow">Misi sampingan<\/h3>\s*<p id="side-quest-text"/);
  assert.match(html, /function loop\(ts\)[\s\S]*?drawSideQuest\(engine\)/);

  const { bindSideQuest } = await import('../public/expedition.mjs');
  const writes = [];
  const label = { set textContent(text) { writes.push(text); } };
  let payload = JSON.stringify({ title: 'Gema yang Hilang', objective: 'Cari Penjaga Mercusuar.' });
  const render = bindSideQuest(label);
  render({ get_side_quest_ui: () => payload });
  render({ get_side_quest_ui: () => payload });
  payload = 'bukan json';
  render({ get_side_quest_ui: () => payload });
  payload = JSON.stringify({ title: 'Gema yang Hilang', objective: 'Kalahkan Gema Karang.' });
  render({ get_side_quest_ui: () => payload });
  render({});
  assert.deepEqual(writes, [
    'Gema yang Hilang · Cari Penjaga Mercusuar.',
    'Gema yang Hilang · Kalahkan Gema Karang.',
  ]);
});

test('secondary jobs load per account and save only for that account', async () => {
  const html = await page();
  assert.match(html, /bindJobs\(\[\.\.\.document\.querySelectorAll\('\.job-options select'\)\]/);
  assert.match(html, /attachJobs\(engine, profile\)/);
  assert.match(html, /attachJobs\(null\)/);

  const { bindJobs } = await import('../public/expedition.mjs');
  const names = ['Penebas', 'Penyihir', 'Penjaga', 'Penyembuh'];
  const data = new Map();
  const storage = { getItem: key => data.get(key), setItem: (key, value) => data.set(key, value) };
  const makeSelect = ally => {
    const options = [255, 0, 1, 2, 3].map(value => ({
      value: String(value),
      textContent: value === 255 ? 'Tidak ada' : names[value],
      disabled: false,
    }));
    const select = Object.assign(new EventTarget(), {
      dataset: { ally: String(ally), name: `Ally${ally}` },
      options,
      value: '255',
      disabled: true,
    });
    Object.defineProperty(select, 'selectedIndex', {
      get() { return options.findIndex(option => option.value === this.value); },
    });
    return select;
  };
  const selects = [0, 1, 2, 3].map(makeSelect);
  const status = { textContent: '' };
  const calls = [];
  const engine = {
    get_job_ui: () => JSON.stringify({ jobs: names, allies: names.map(base => ({ base })) }),
    set_secondary_job: (ally, job) => { calls.push(['set', ally, job]); return job !== ally; },
    clear_secondary_job: ally => { calls.push(['clear', ally]); return true; },
  };

  const attach = bindJobs(selects, status, storage);
  attach(null);
  assert.ok(selects.every(select => select.disabled));

  attach(engine, 51);
  assert.ok(selects.every(select => !select.disabled));
  assert.ok(selects[0].options.find(option => option.value === '0').disabled, 'job utama tidak boleh dipilih');

  selects[0].value = '1';
  selects[0].dispatchEvent(new Event('change'));
  assert.deepEqual(calls.at(-1), ['set', 0, 1]);
  assert.equal(data.get('vector-valley:jobs:v1:51'), '1,255,255,255');

  selects[0].value = '0';
  selects[0].dispatchEvent(new Event('change'));
  assert.match(status.textContent, /tidak dapat/);

  const reloaded = selects.map((_, ally) => makeSelect(ally));
  bindJobs(reloaded, status, storage)(engine, 51);
  assert.equal(reloaded[0].value, '1', 'job tersimpan dipulihkan untuk akun yang sama');
  bindJobs(reloaded, status, storage)(engine, 54);
  assert.equal(reloaded[0].value, '255', 'akun lain tidak mewarisi job');
});

test('equipment is restored per account and a rejected change leaves the saved choice intact', async () => {
  const { bindEquipment } = await import('../public/expedition.mjs');
  assert.equal(typeof bindEquipment, 'function');
  const html = await page();
  assert.match(html, /attachEquipment\(engine, profile\)/);
  assert.match(html, /attachEquipment\(null\)/);
  const items = [
    { name: 'Tanpa perlengkapan', atk: 0, def: 0 },
    { name: 'Lencana Daya', atk: 4, def: 0 },
    { name: 'Jubah Pelindung', atk: 0, def: 4 },
  ];
  const data = new Map();
  const storage = { getItem: key => data.get(key), setItem: (key, value) => data.set(key, value) };
  const selects = [0, 1, 2, 3].map(ally => Object.assign(new EventTarget(), {
    dataset: { ally: String(ally), name: `Ally${ally}` },
    ownerDocument: { createElement: () => ({}) },
    replaceChildren(...options) { this.options = options; },
  }));
  const status = { textContent: '' };
  let battle = false;
  const equipped = [0, 0, 0, 0];
  const engine = {
    get_equipment_ui: () => JSON.stringify({ items, equipped }),
    set_equipment(ally, item) {
      if (battle) return false;
      equipped[ally] = item;
      return true;
    },
    get_party_status: () => JSON.stringify({ allies: Array.from({ length: 4 }, () => ({ atk: 12, def: 4 })) }),
  };
  const attach = bindEquipment(selects, status, storage);
  const change = (ally, item) => {
    selects[ally].value = String(item);
    selects[ally].dispatchEvent(new Event('change'));
  };
  attach(engine, 51);
  assert.match(selects[1].options[1].textContent, /Lencana Daya.*\+4 ATK.*ATK 12 → 16/);
  change(1, 1);
  change(2, 2);
  battle = true;
  change(1, 2);
  assert.equal(selects[1].value, '1');
  assert.match(status.textContent, /tidak dapat/);
  assert.deepEqual(equipped, [0, 1, 2, 0]);
  battle = false;
  attach(engine, 54);
  assert.deepEqual(equipped, [0, 0, 0, 0]);
  attach(engine, 51);
  assert.deepEqual(equipped, [0, 1, 2, 0]);
  attach(null);
  assert.ok(selects.every(select => select.disabled));
});

test('job progress persists only when it changes and restores for the same account', async () => {
  const { restoreJobProgress } = await import('../public/expedition.mjs');
  assert.equal(typeof restoreJobProgress, 'function');
  const html = await page();
  assert.match(html, /restoreJobProgress\(engine, storage, profile\)/);
  assert.match(html, /if \(wasInBattle && !inBattle\) \{\s*syncJobProgress\(\)/);
  assert.match(html, /<ul id="job-progress"/);
  const zero = '[[0]]';
  const earned = '[[2]]';
  const data = new Map();
  const writes = [];
  const storage = {
    getItem: key => data.get(key),
    setItem(key, value) { data.set(key, value); writes.push(value); },
  };
  const makeEngine = () => ({
    progress: zero,
    get_job_progress() { return this.progress; },
    restore_job_progress(raw) {
      if (raw !== '' && raw !== earned) return false;
      this.progress = raw || zero;
      return true;
    },
  });
  const first = makeEngine();
  const sync = restoreJobProgress(first, storage, 51);
  sync();
  first.progress = earned;
  sync();
  sync();
  assert.deepEqual(writes, [earned]);
  const reloaded = makeEngine();
  restoreJobProgress(reloaded, storage, 51);
  assert.equal(reloaded.progress, earned);
  restoreJobProgress(reloaded, storage, 54);
  assert.equal(reloaded.progress, zero);
  data.set('vector-valley:job-progress:v1:54', 'corrupt');
  restoreJobProgress(reloaded, storage, 54);
  assert.equal(reloaded.progress, zero);
});

test('skill tree menu lists WASM rows and learns only available skills', async () => {
  const html = await page();
  assert.match(html, /<ul id="job-tree" aria-label="Skill job yang bisa dipelajari"><\/ul>/);
  assert.match(html, /<p id="job-tree-status" role="status"><\/p>/);
  assert.match(html, /refreshJobTree\(\);/);

  const { jobTreeRows, learnJobSkill } = await import('../public/expedition.mjs');
  const payload = {
    max_jp: 12,
    allies: [{
      ally: 0,
      name: 'Vektor',
      jobs: [{
        job: 0, name: 'Penebas', role: 'primary', jp: 5, spent: 0, available_jp: 5,
        skills: [
          { index: 0, name: 'Tebasan Silang', cost: 5, requires: null, learned: false, available: true, reason: 'ok' },
          { index: 1, name: 'Putaran Vektor', cost: 7, requires: 'Tebasan Silang', learned: false, available: false, reason: 'requires' },
        ],
      }],
    }],
  };
  const rows = jobTreeRows({ get_skill_tree_ui: () => JSON.stringify(payload) });
  assert.deepEqual(rows.map(row => [row.ally, row.job, row.index, row.name, row.cost, row.available]), [
    [0, 0, 0, 'Tebasan Silang', 5, true],
    [0, 0, 1, 'Putaran Vektor', 7, false],
  ]);
  assert.deepEqual(jobTreeRows({ get_skill_tree_ui: () => 'bukan json' }), []);
  assert.deepEqual(jobTreeRows({}), []);

  const calls = [];
  let allowed = true;
  const engine = { learn_job_skill: (ally, job, index) => { calls.push([ally, job, index]); return allowed; } };
  assert.deepEqual(learnJobSkill(engine, 0, 0, 0), { ok: true, message: 'Skill dipelajari.' });
  allowed = false;
  assert.deepEqual(learnJobSkill(engine, 0, 0, 1), { ok: false, message: 'Skill belum bisa dipelajari.' });
  assert.deepEqual(learnJobSkill({}, 0, 0, 0), { ok: false, message: 'Pohon skill belum tersedia.' });
  assert.deepEqual(calls, [[0, 0, 0], [0, 0, 1]]);
});

test('skill tree buttons reflect availability and persist after a successful learn', async () => {
  const { renderJobTree } = await import('../public/expedition.mjs');
  const makeDoc = () => {
    const make = tag => ({
      tag, children: [], attrs: {}, listeners: {},
      setAttribute(name, value) { this.attrs[name] = value; },
      addEventListener(type, listener) { this.listeners[type] = listener; },
      append(...items) { this.children.push(...items); },
      replaceChildren(...items) { this.children = items; },
    });
    const doc = { createElement: tag => make(tag) };
    return { doc, list: Object.assign(make('ul'), { ownerDocument: doc }) };
  };
  const { list } = makeDoc();
  let learned = 0;
  const engine = {
    get_skill_tree_ui: () => JSON.stringify({
      allies: [{
        ally: 0, name: 'Vektor',
        jobs: [{
          job: 0, name: 'Penebas', role: 'primary', available_jp: 5,
          skills: [
            { index: 0, name: 'Tebasan Silang', cost: 5, requires: null, learned: learned === 1, available: learned === 0, reason: learned === 1 ? 'learned' : 'ok' },
            { index: 1, name: 'Putaran Vektor', cost: 7, requires: 'Tebasan Silang', learned: false, available: false, reason: 'requires' },
          ],
        }],
      }],
    }),
    learn_job_skill() { learned = 1; return true; },
  };
  const status = { textContent: '' };
  const changes = [];
  renderJobTree(list, engine, status, () => changes.push('saved'));

  const buttons = () => list.children.map(item => item.children.at(-1));
  assert.equal(buttons()[0].disabled, false);
  assert.equal(buttons()[1].disabled, true);
  assert.match(buttons()[0].attrs['aria-label'], /Tebasan Silang untuk Vektor/);
  assert.equal(buttons()[1].textContent, 'Pelajari · 7 JP');
  assert.match(list.children[1].children[1].textContent, /Butuh Tebasan Silang/);

  buttons()[0].listeners.click();
  assert.equal(status.textContent, 'Skill dipelajari.');
  assert.deepEqual(changes, ['saved']);
  assert.equal(buttons()[0].disabled, true);
  assert.equal(buttons()[0].textContent, 'Dipelajari');
});
