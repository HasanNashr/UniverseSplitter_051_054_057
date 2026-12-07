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
  assert.match(html, /attachTalisman\(engine, userId\)/);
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
  assert.ok(html.indexOf('engine.set_map(savedMap, data.pos_x, data.pos_y)') < html.indexOf('restoreStoryProgress(engine, storage, userId)'));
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
