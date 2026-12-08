import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const html = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');
test('expedition navigation keeps every existing section reachable and indicates the active page', async () => {
  assert.match(html, /id="expedition-nav"/);
  const { bindFieldPages } = await import('../public/field-pages.mjs');
  const pageNames = [...html.matchAll(/data-menu-page="([a-z]+)"/g)].map(m => m[1]);
  const names = [...html.matchAll(/data-menu-target="([a-z]+)"/g)].map(m => m[1]);
  assert.deepEqual([...new Set(pageNames)].sort(), [...names].sort());
  assert.equal(pageNames.length, 8);
  const buttons = names.map(name => Object.assign(new EventTarget(), { dataset: { menuTarget: name }, setAttribute(key, val) { this[key] = val; } }));
  const pages = pageNames.map(name => ({dataset:{menuPage:name}}));
  bindFieldPages(buttons, pages);
  for (const button of buttons) {
    button.dispatchEvent(new Event('click'));
    assert.deepEqual(pages.map(p => !p.hidden), pageNames.map(n => n === button.dataset.menuTarget));
    assert.deepEqual(buttons.map(b => b['aria-pressed']), buttons.map(b => String(b === button)));
  }
});

test('the pause menu shows party HP and job level like a classic JRPG menu', async () => {
  const { menuPartyRows } = await import('../public/expedition.mjs');
  assert.equal(typeof menuPartyRows, 'function');
  const html = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');
  assert.match(html, /id="menu-party"/);
  assert.match(html, /class="ff-command"/);
  const engine = {
    get_job_ui: () => JSON.stringify({ allies: [
      { ally: 0, name: 'Vektor', primary_progress: { jp: 4, level: 2 } },
      { ally: 1, name: 'Lina', primary_progress: { jp: 0, level: 1 } },
    ] }),
    get_ally_hp: i => [80, 70][i],
    get_ally_max_hp: i => [90, 70][i],
  };
  assert.deepEqual(menuPartyRows(engine), [
    { name: 'Vektor', level: 2, jp: 4, hp: 80, maxHp: 90 },
    { name: 'Lina', level: 1, jp: 0, hp: 70, maxHp: 70 },
  ]);
  assert.deepEqual(menuPartyRows(null), []);
  assert.deepEqual(menuPartyRows({ get_job_ui: () => 'rusak' }), []);
});

test('fullscreen toggle follows browser state and hides when unsupported', async () => {
  const { bindFullscreen } = await import('../public/field-pages.mjs');
  assert.equal(typeof bindFullscreen, 'function');
  const pageHtml = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');
  assert.match(pageHtml, /id="btn-fullscreen"/);
  assert.match(pageHtml, /bindFullscreen\(document\.getElementById\('btn-fullscreen'\)\)/);
  assert.match(pageHtml, /e\.code === 'KeyF'/);
  function fakeDoc(supported = true) {
    const root = { requestFullscreen: supported ? async function () { doc.fullscreenElement = root; doc.listeners.fullscreenchange(); } : undefined };
    const doc = Object.assign(new EventTarget(), {
      documentElement: root,
      fullscreenElement: null,
      listeners: {},
      exitFullscreen: async () => { doc.fullscreenElement = null; doc.listeners.fullscreenchange(); },
    });
    doc.addEventListener = (type, fn) => { doc.listeners[type] = fn; };
    return doc;
  }
  const doc = fakeDoc();
  const label = { textContent: '' };
  const button = Object.assign(new EventTarget(), { hidden: false, attrs: {}, setAttribute(k, v) { this.attrs[k] = v; }, querySelector: () => label });
  const toggle = bindFullscreen(button, doc);
  assert.equal(button.hidden, false);
  assert.equal(button.attrs['aria-pressed'], 'false');
  button.dispatchEvent(new Event('click'));
  await Promise.resolve();
  assert.equal(button.attrs['aria-pressed'], 'true');
  assert.equal(label.textContent, 'Keluar layar penuh');
  toggle();
  await Promise.resolve();
  assert.equal(button.attrs['aria-pressed'], 'false');
  assert.equal(label.textContent, 'Layar penuh');
  const unsupported = fakeDoc(false);
  const hidden = Object.assign(new EventTarget(), { hidden: false, setAttribute() {}, querySelector: () => label });
  bindFullscreen(hidden, unsupported);
  assert.equal(hidden.hidden, true);
});

test('one-screen mode moves party, region, and chapter notes onto the game screen', async () => {
  const { bindOneScreen } = await import('../public/field-pages.mjs');
  assert.equal(typeof bindOneScreen, 'function');
  const pageHtml = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');
  assert.match(pageHtml, /id="btn-one-screen"/);
  assert.match(pageHtml, /bindOneScreen\(document\.getElementById\('btn-one-screen'\), gameShell\)/);
  const css = readFileSync(new URL('../public/game-ui.css', import.meta.url), 'utf8');
  for (const selector of ['.region-row', '.party-panel', '.chapter-note', '.battle-panel']) {
    const at = css.indexOf(`.one-screen) ${selector}`);
    assert.ok(at >= 0, `aturan satu layar hilang: ${selector}`);
    assert.ok(css.slice(at, css.indexOf('}', at)).includes('position: absolute'), selector);
  }
  assert.match(css, /:is\(:fullscreen, \.one-screen\) \.screen/);
  const classes = new Set();
  const shell = { classList: { toggle: name => (classes.has(name) ? (classes.delete(name), false) : (classes.add(name), true)) } };
  const attrs = {};
  const button = Object.assign(new EventTarget(), { setAttribute: (key, value) => { attrs[key] = value; } });
  bindOneScreen(button, shell);
  button.dispatchEvent(new Event('click'));
  assert.ok(classes.has('one-screen'));
  assert.equal(attrs['aria-pressed'], 'true');
  button.dispatchEvent(new Event('click'));
  assert.ok(!classes.has('one-screen'));
  assert.equal(attrs['aria-pressed'], 'false');
});

test('the title menu reveals one page at a time and starts closed', async () => {
  const { bindTitleMenu } = await import('../public/field-pages.mjs');
  assert.equal(typeof bindTitleMenu, 'function');
  const html = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');
  assert.match(html, /id="title-menu"/);
  assert.match(html, /id="login-form" data-title-page="login" hidden/);
  const names = [...new Set([...html.matchAll(/data-title-target="([a-z]+)"/g)].map(m => m[1]))];
  const pageNames = [...new Set([...html.matchAll(/data-title-page="([a-z]+)"/g)].map(m => m[1]))];
  assert.deepEqual(names.sort(), pageNames.sort());
  const buttons = names.map(name => Object.assign(new EventTarget(), { dataset: { titleTarget: name }, setAttribute(k, v) { this[k] = v; } }));
  const pages = names.map(name => ({ dataset: { titlePage: name }, hidden: false }));
  const show = bindTitleMenu(buttons, pages);
  assert.equal(typeof show, 'function');
  for (const button of buttons) {
    button.dispatchEvent(new Event('click'));
    assert.deepEqual(pages.map(p => !p.hidden), names.map(n => n === button.dataset.titleTarget));
  }
});

test('the status page lists effective party stats from the engine', async () => {
  const { partyStatusRows } = await import('../public/expedition.mjs');
  assert.equal(typeof partyStatusRows, 'function');
  const html = readFileSync(new URL('../public/index.html', import.meta.url), 'utf8');
  assert.match(html, /data-menu-target="status"/);
  assert.match(html, /data-menu-page="status"/);
  assert.match(html, /id="party-status"/);
  const engine = { get_party_status: () => JSON.stringify({ allies: [
    { name: 'Vektor', role: 'Penebas', hp: 90, max_hp: 90, atk: 16, def: 4, speed: 6, equipment: 'Lencana Daya' },
  ] }) };
  assert.deepEqual(partyStatusRows(engine), [
    { name: 'Vektor', role: 'Penebas', hp: '90/90', atk: 16, def: 4, speed: 6, equipment: 'Lencana Daya' },
  ]);
  assert.deepEqual(partyStatusRows(null), []);
  assert.deepEqual(partyStatusRows({ get_party_status: () => 'rusak' }), []);
});
