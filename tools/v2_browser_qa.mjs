import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { createServer } from 'node:http';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { extname, join, resolve } from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';

const [urlArgument, evidenceArgument, suite = 'all'] = process.argv.slice(2);
assert(urlArgument && evidenceArgument, 'Usage: node browser-qa.mjs <loopback URL or local build directory> <evidence dir>');
const server = urlArgument.startsWith('http://') ? null : await serve(resolve(urlArgument));
const exportUrl = new URL(server ? `http://127.0.0.1:${server.address().port}/index.html` : urlArgument);
assert.equal(exportUrl.protocol, 'http:');
assert.equal(exportUrl.hostname, '127.0.0.1', 'QA must run on a disposable loopback origin');
assert(exportUrl.port, 'QA requires an explicit disposable port');
const evidence = resolve(evidenceArgument);
await mkdir(evidence, { recursive: true });
const profile = join(evidence, `chrome-profile-${Date.now()}`);
await mkdir(profile);
const browserLog = [];
const report = { origin: exportUrl.origin, profile, cases: [], errors: [], screenshots: [], notes: [] };
const webUrl = new URL(exportUrl);
webUrl.searchParams.set('vf2', '1');
const exploreUrl = new URL(exportUrl);
exploreUrl.searchParams.set('explore2', '1');
exploreUrl.searchParams.set('vf2', '1');
const lightingUrl = new URL(exploreUrl);
lightingUrl.searchParams.set('environment8', '1');
lightingUrl.searchParams.set('lighting9', '1');
const legacyUrl = new URL(exportUrl);
legacyUrl.searchParams.delete('vf2');

async function serve(root) {
  const allowedTypes = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.png': 'image/png' };
  const files = new Map();
  const server = createServer(async (request, response) => {
    const { pathname } = new URL(request.url, 'http://127.0.0.1');
    const name = pathname.substring(1);
    if (name === 'isolation.html') {
      response.writeHead(200, { 'Content-Type': 'text/html' });
      response.end('<!doctype html><title>Vector Valley isolation probe</title>');
      return;
    }
    if (name === 'favicon.ico') {
      response.writeHead(204).end();
      return;
    }
    if (!/^index\.[\w.-]+$/.test(name)) {
      response.writeHead(404).end();
      return;
    }
    try {
      if (!files.has(name)) files.set(name, await readFile(join(root, name)));
      const data = files.get(name);
      response.writeHead(200, {
        'Content-Length': data.length, 'Content-Type': allowedTypes[extname(name)] ?? 'application/octet-stream',
        'Cache-Control': 'no-store',
      });
      response.end(data);
    } catch {
      response.writeHead(404).end();
    }
  });
  await new Promise((resolve, reject) => server.listen(0, '127.0.0.1', resolve).once('error', reject));
  return server;
}

async function waitFor(label, callback, timeout = 6000) {
  const end = performance.now() + timeout;
  let lastError;
  do {
    try {
      const result = await callback();
      if (result) return result;
    } catch (error) {
      lastError = error;
    }
    await delay(85);
  } while (performance.now() < end);
  throw new Error(`Timed out waiting for ${label}${lastError ? ` (${lastError.message})` : ''}`);
}

class Cdp {
  id = 0;
  pending = new Map();
  listeners = [];

  constructor(socket) {
    this.socket = socket;
    socket.addEventListener('close', () => {
      for (const callback of this.pending.values()) {
        clearTimeout(callback.timer);
        callback.reject(new Error('Browser closed its DevTools websocket'));
      }
      this.pending.clear();
    });
    socket.addEventListener('message', ({ data }) => {
      const response = JSON.parse(data);
      if (!response.id) {
        for (const listener of this.listeners) listener(response);
        return;
      }
      const callback = this.pending.get(response.id);
      if (!callback) return;
      this.pending.delete(response.id);
      clearTimeout(callback.timer);
      if (response.error) callback.reject(new Error(response.error.message));
      else callback.resolve(response.result);
    });
  }

  rpc(method, params = {}, sessionId) {
    if (this.socket.readyState !== WebSocket.OPEN) return Promise.reject(new Error(`Browser websocket unavailable for ${method}`));
    return new Promise((resolve, reject) => {
      const id = ++this.id;
      const timer = setTimeout(() => {
        this.pending.delete(id);
        reject(new Error(`CDP response timed out for ${method}`));
      }, 15000);
      this.pending.set(id, { resolve, reject, timer });
      this.socket.send(JSON.stringify({ id, method, params, sessionId }));
    });
  }
}

const cssKeys = {
  Enter: ['Enter', 13], Escape: ['Escape', 27], Tab: ['Tab', 9],
  ArrowDown: ['ArrowDown', 40], ArrowRight: ['ArrowRight', 39],
  m: ['KeyM', 77], e: ['KeyE', 69], d: ['KeyD', 68], f: ['KeyF', 70],
};

class Page {
  static async open(cdp, size, label) {
    const { browserContextId } = await cdp.rpc('Target.createBrowserContext');
    const { targetId } = await cdp.rpc('Target.createTarget', { url: 'about:blank', browserContextId });
    const { sessionId } = await cdp.rpc('Target.attachToTarget', { targetId, flatten: true });
    const page = new Page(cdp, browserContextId, sessionId, label);
    await Promise.all(['Page.enable', 'Runtime.enable', 'Log.enable', 'Network.enable'].map(method => page.rpc(method)));
    await page.rpc('Page.bringToFront');
    await page.resize(...size);
    return page;
  }

  constructor(cdp, context, sessionId, label) {
    Object.assign(this, { cdp, context, sessionId, label });
    cdp.listeners.push(event => {
      if (event.sessionId !== sessionId) return;
      const { method, params } = event;
      if (method === 'Runtime.consoleAPICalled') {
        const message = params.args.map(arg => arg.value ?? arg.description).join(' ');
        browserLog.push({ label, level: params.type, message });
        if (params.type === 'error') report.errors.push({ label, message });
      } else if (method === 'Runtime.exceptionThrown') {
        const message = params.exceptionDetails.exception?.description || params.exceptionDetails.text;
        report.errors.push({ label, message });
      } else if (method === 'Log.entryAdded' && params.entry.level === 'error') {
        browserLog.push({ label, level: 'error', message: params.entry.text });
      } else if (method === 'Page.javascriptDialogOpening') {
        const message = `Unexpected browser-native dialog: ${params.message}`;
        report.errors.push({ label, message });
        console.error(message);
        void this.rpc('Page.handleJavaScriptDialog', { accept: false }).catch(() => {});
      } else if (!this.closing && (method === 'Inspector.targetCrashed' || method === 'Inspector.detached')) {
        const message = `${method}: ${JSON.stringify(params)}`;
        report.errors.push({ label, message });
        console.error(message);
      }
    });
  }

  rpc(method, params = {}) { return this.cdp.rpc(method, params, this.sessionId); }

  async evaluate(expression) {
    const { result, exceptionDetails } = await this.rpc('Runtime.evaluate', {
      expression, awaitPromise: true, returnByValue: true, userGesture: false,
    });
    if (exceptionDetails) throw new Error(exceptionDetails.exception?.description || exceptionDetails.text);
    return result.value;
  }

  async resize(width, height) {
    await this.rpc('Emulation.setDeviceMetricsOverride', {
      width, height, screenWidth: width, screenHeight: height, deviceScaleFactor: 1, mobile: false,
    });
    await delay(250);
  }

  async navigate(url) {
    const nav = await this.rpc('Page.navigate', { url: String(url) });
    if (nav.errorText) throw new Error(nav.errorText);
    await waitFor(`navigation to ${url}`, () => this.evaluate(
      `location.href === ${JSON.stringify(String(url))} && document.readyState === 'complete'`));
  }

  async key(key, hold = 35, modifiers = 0) {
    const [code, windowsVirtualKeyCode] = cssKeys[key];
    const settings = { key, code, windowsVirtualKeyCode, nativeVirtualKeyCode: windowsVirtualKeyCode, modifiers };
    if (key.length === 1) settings.text = key;
    await this.rpc('Input.dispatchKeyEvent', { type: 'keyDown', ...settings });
    await delay(hold);
    await this.rpc('Input.dispatchKeyEvent', { type: 'keyUp', ...settings });
    await delay(100);
  }

  async mouse(x, y, type, props = {}) {
    await this.rpc('Input.dispatchMouseEvent', { x, y, type, ...props });
  }

  async tap(x, y) {
    await this.mouse(x, y, 'mouseMoved');
    await this.mouse(x, y, 'mousePressed', { button: 'left', buttons: 1, clickCount: 1 });
    await delay(45);
    await this.mouse(x, y, 'mouseReleased', { button: 'left', buttons: 0, clickCount: 1 });
    await delay(180);
  }

  async canvasRect() {
    return this.evaluate(`(() => {
      const rect = document.querySelector('canvas').getBoundingClientRect();
      return [rect.x, rect.y, rect.width, rect.height];
    })()`);
  }

  async snapshot() {
    return this.evaluate(`(() => {
      if (typeof window.__vvV2Snapshot !== 'function') return null;
      window.__vvV2Snapshot();
      return window.__vvV2 ?? null;
    })()`);
  }

  async battleSnapshot() {
    return this.evaluate(`(() => {
      if (typeof window.__vvBattleSnapshot !== 'function') return null;
      window.__vvBattleSnapshot();
      return window.__vvBattle ?? null;
    })()`);
  }

  async requireMenu(page) {
    return waitFor(page ? `${this.label} menu page ${page}` : `${this.label} V2 menu`, async () => {
      const snapshot = await this.snapshot();
      return snapshot?.page && (!page || snapshot.page === page) ? snapshot : false;
    });
  }

  async logicalPoint(snapshot, x, y) {
    const [left, top, width, height] = await this.canvasRect();
    return [left + x * width / snapshot.vp[0], top + y * height / snapshot.vp[1]];
  }

  async screenshot(name) {
    const output = join(evidence, `${name}.png`);
    const { data } = await this.rpc('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
    await writeFile(output, Buffer.from(data, 'base64'));
    if (!report.screenshots.includes(output)) report.screenshots.push(output);
  }

  async close() {
    this.closing = true;
    await this.cdp.rpc('Target.disposeBrowserContext', { browserContextId: this.context });
  }
}

function control(snapshot, name) {
  if (snapshot.dialog_buttons?.[name]) return snapshot.dialog_buttons[name];
  const rectangles = snapshot.rects ?? {};
  const direct = rectangles[name];
  if (direct) return Array.isArray(direct) ? direct : direct.rect;
  const found = Object.entries(rectangles).find(([key]) => key.toLowerCase().split('/').at(-1) === name.toLowerCase());
  const rect = found?.[1];
  return Array.isArray(rect) ? rect : rect?.rect;
}

function controlState(snapshot, name, field) {
  const data = snapshot.controls?.[name] ?? snapshot.rects?.[name];
  return data?.[field] ?? snapshot[field]?.[name];
}

function bounds(rect) {
  return [rect[0], rect[1], rect[0] + rect[2], rect[1] + rect[3]];
}

async function click(page, name, { rail = false, popup = false } = {}) {
  for (let step = 0; step < 8; step++) {
    const snapshot = await page.requireMenu();
    const rect = control(snapshot, name);
    assert(rect, `Missing ${name} on ${snapshot.page}: ${Object.keys(snapshot.rects ?? {}).join(', ')}`);
    const [left, top, right, bottom] = bounds(rect);
    const area = !rail && !popup ? bounds(control(snapshot, 'PageScroll') ?? [0, 0, ...snapshot.vp]) : [0, 0, ...snapshot.vp];
    const x = (left + right) / 2;
    const y = (top + bottom) / 2;
    if (y >= area[1] + 3 && y <= area[3] - 3 && x >= area[0] && x <= area[2] && y >= 0 && y < snapshot.vp[1]) {
      await page.tap(...await page.logicalPoint(snapshot, x, y));
      return;
    }
    if (rail || popup) break;
    const pointer = await page.logicalPoint(snapshot, (area[0] + area[2]) / 2, (area[1] + area[3]) / 2);
    const sign = y < area[1] ? -1 : 1;
    await page.mouse(...pointer, 'mouseWheel', { deltaX: 0, deltaY: sign * 220 });
    await delay(140);
  }
  throw new Error(`${name} could not be reached in browser viewport`);
}

const pageNames = ['journal', 'map', 'inventory', 'gear', 'jobs', 'party', 'settings', 'save'];

async function navigateMenu(page, name) {
  await click(page, `Nav${name}`, { rail: true });
  return page.requireMenu(name);
}

async function openMenu(page) {
  await page.key('m');
  return page.requireMenu('party');
}

async function world(page, predicate = state => state.map >= 0, timeout = 6000) {
  return waitFor(`${page.label} world state`, async () => {
    const state = await page.evaluate('window.__vvState ?? {}');
    return predicate(state) ? state : false;
  }, timeout);
}

async function closeMenu(page) {
  const before = (await world(page)).ticks;
  await page.key('Escape');
  return world(page, state => state.ticks > before);
}

async function closeMenuButton(page) {
  const before = (await world(page)).ticks;
  await click(page, 'CloseMenu', { rail: true });
  return world(page, state => state.ticks > before);
}

async function command(page, value) {
  await page.evaluate(`window.__vvCmd(${JSON.stringify(value)})`);
  await delay(370);
}


async function battleState(page) {
  return page.evaluate('window.__vvState ?? {}');
}


// Real pointer input on Battle V2 controls, using the QA snapshot rectangles.
async function clickBattle(page, name) {
  for (let step = 0; step < 10; step++) {
    const snapshot = await page.battleSnapshot();
    const rect = snapshot ? control(snapshot, name) : null;
    if (rect) {
      // Battle snapshot rects are [left, top, right, bottom] (Control.get_global_rect),
      // unlike the menu snapshot's [x, y, width, height].
      const [left, top, right, bottom] = rect;
      const point = await page.logicalPoint(snapshot, (left + right) / 2, (top + bottom) / 2);
      await page.tap(...point);
      return point;
    }
    await delay(150);
  }
  throw new Error(`Missing battle control ${name}`);
}

async function dbList(page) {
  return page.evaluate('indexedDB.databases()');
}

async function saveFiles(page) {
  return page.evaluate(`(async () => {
    const database = (await indexedDB.databases()).find(item => item.name === '/userfs');
    if (!database) return {};
    const db = await new Promise((resolve, reject) => {
      const request = indexedDB.open(database.name);
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
    });
    try {
      return await new Promise((resolve, reject) => {
        const request = db.transaction('FILE_DATA').objectStore('FILE_DATA').openCursor();
        const files = {};
        request.onerror = () => reject(request.error);
        request.onsuccess = () => {
          const cursor = request.result;
          if (!cursor) return resolve(files);
          if (/\\/vector_valley\\/[^/]+\\/(local|slot[123])\\.json$/.test(cursor.key) && cursor.value.contents) {
            files[cursor.key] = JSON.parse(new TextDecoder().decode(cursor.value.contents));
          }
          cursor.continue();
        };
      });
    } finally { db.close(); }
  })()`);
}

async function persistedSlot(page, number, revision) {
  return waitFor(`IndexedDB slot ${number} revision ${revision}`, async () => {
    const files = await saveFiles(page);
    const entry = Object.entries(files).find(([key, value]) => key.endsWith(`/slot${number}.json`) && value.revision === revision);
    return entry ? entry[1] : false;
  }, 12000);
}

async function title(page, url) {
  await page.navigate(url);
  const ready = await waitFor(`${page.label} QA title`, () => page.evaluate('window.__vvTitle ?? null'), 65000);
  assert(ready.persistent, 'Godot reports browser user filesystem is not persistent');
  const [left, top] = await page.canvasRect();
  await page.tap(left + 2, top + 2);
  return ready;
}

async function play(page) {
  await page.key('Enter');
  return world(page, state => state.map >= 0, 18000);
}

async function measure(page, label) {
  const sample = await page.evaluate(`new Promise(resolve => {
    let previous;
    const deltas = [];
    function frame(time) {
      if (previous !== undefined) deltas.push(time - previous);
      previous = time;
      if (deltas.length < 90) requestAnimationFrame(frame);
      else {
        deltas.sort((a, b) => a - b);
        resolve({samples: deltas.length, p50Ms: deltas[45], p95Ms: deltas[85]});
      }
    }
    requestAnimationFrame(frame);
  })`);
  report.notes.push({ label, raf: sample });
  console.log(`RAF ${label}: samples=${sample.samples} p50=${sample.p50Ms.toFixed(1)}ms p95=${sample.p95Ms.toFixed(1)}ms`);
}

// Reads the actual WebGL renderer the browser is using, so hardware
// acceleration is verified instead of assumed from launch flags.
async function gpuInfo(page) {
  const info = await page.evaluate(`(() => {
    const canvas = document.createElement('canvas');
    const gl = canvas.getContext('webgl2') || canvas.getContext('webgl');
    if (!gl) return { error: 'webgl unavailable' };
    const ext = gl.getExtension('WEBGL_debug_renderer_info');
    return {
      vendor: ext ? gl.getParameter(ext.UNMASKED_VENDOR_WEBGL) : gl.getParameter(gl.VENDOR),
      renderer: ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER),
      version: gl.getParameter(gl.VERSION),
    };
  })()`);
  report.notes.push({ label: 'gpu', info });
  console.log(`GPU: ${JSON.stringify(info)}`);
}

async function check(name, action, page) {
  try {
    const details = await action();
    report.cases.push({ name, pass: true, details });
    console.log(`PASS ${name}`);
    return details;
  } catch (error) {
    report.cases.push({ name, pass: false, error: error.message });
    console.error(`FAIL ${name}: ${error.message}`);
    if (page) await page.screenshot(`FAIL-${name.replaceAll(/[^\w-]+/g, '-').toLowerCase()}`).catch(() => {});
  }
}

function gearValue(snapshot, index = 0) { return snapshot.party.equipped[index]; }
function talismanValue(snapshot) { return snapshot.party.talisman; }

await run();

async function run() {
  const chrome = process.env.VV_QA_CHROME ?? 'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe';
  // VV_QA_HW=1 requests real GPU rendering instead of SwiftShader; the GPU
  // probe below is what actually proves which renderer the browser used.
  const hardware = process.env.VV_QA_HW === '1';
  const headed = process.env.VV_QA_HEADED === '1';
  const processChrome = spawn(chrome, [
    ...(headed ? [] : ['--headless=new']), '--no-first-run', '--no-default-browser-check', '--disable-background-networking',
    '--disable-crashpad-for-testing', '--disable-crash-reporter', '--disable-breakpad',
    '--enable-webgl',
    ...(hardware ? ['--ignore-gpu-blocklist', '--enable-gpu-rasterization'] : ['--use-angle=swiftshader', '--enable-unsafe-swiftshader']),
    '--remote-debugging-port=0', `--user-data-dir=${profile}`, 'about:blank',
  ], { windowsHide: true, stdio: ['ignore', 'ignore', 'pipe'] });
  processChrome.on('error', error => browserLog.push({ level: 'error', message: error.message }));
  processChrome.on('exit', (code, signal) => browserLog.push({ level: 'exit', message: `Browser exit ${code} (${signal})` }));
  processChrome.stderr.on('data', data => browserLog.push({ level: 'stderr', message: String(data) }));
  let client;
  try {
    const portInfo = await waitFor('isolated DevTools port', () => readFile(join(profile, 'DevToolsActivePort'), 'utf8'));
    const [port, endpoint] = portInfo.trim().split(/\r?\n/);
    const socket = new WebSocket(`ws://127.0.0.1:${port}${endpoint}`);
    await new Promise((resolve, reject) => {
      socket.addEventListener('open', resolve, { once: true });
      socket.addEventListener('error', reject, { once: true });
    });
    client = new Cdp(socket);
    report.browser = await client.rpc('Browser.getVersion');
    await testBrowser(client);
  } catch (error) {
    report.cases.push({ name: 'Browser runner', pass: false, error: error.stack });
    console.error(error.stack);
  } finally {
    if (client) await client.rpc('Browser.close').catch(() => processChrome.kill());
    else processChrome.kill();
    await writeFile(join(evidence, 'browser-console.json'), JSON.stringify(browserLog, null, 2));
    await writeFile(join(evidence, 'browser-report.json'), JSON.stringify(report, null, 2));
    server?.close();
    server?.closeAllConnections();
    process.exitCode = report.cases.some(result => !result.pass) || report.errors.length ? 1 : 0;
  }
}

async function testBrowser(client) {
  const probe = new URL('/isolation.html', webUrl);
  if (suite === 'legacy') {
    const page = await Page.open(client, [1280, 720], 'isolated-legacy');
    await page.navigate(probe);
    assert.deepEqual(await dbList(page), []);
    await title(page, legacyUrl);
    await gpuInfo(page);
    assert.deepEqual(await saveFiles(page), {});
    await testLegacy(page);
    await page.close();
    return;
  }
  const qa = await Page.open(client, [1280, 720], 'v2');
  await qa.navigate(probe);
  assert.deepEqual(await dbList(qa), [], 'Expected a clean IndexedDB origin before loading any game code');
  report.notes.push({ isolation: 'preboot origin IndexedDB database list empty' });
  const startUrl = suite === 'lighting9' ? lightingUrl : (suite === 'explore' ? exploreUrl : webUrl);
  const titleState = await title(qa, startUrl);
  await gpuInfo(qa);
  assert.deepEqual(await saveFiles(qa), {}, 'Expected no existing RPG save files after title boot');
  report.notes.push({ titleState });
  await qa.screenshot('web-1280-title');
  await play(qa);
  if (suite === 'isolation') {
    await check('Independent browser context at the same origin starts empty after real slot write', async () => {
      await openMenu(qa);
      await navigateMenu(qa, 'save');
      await click(qa, 'Slot2');
      await click(qa, 'Save');
      const slot = await persistedSlot(qa, 2, 1);
      await qa.navigate(probe);
      const independent = await Page.open(client, [1280, 720], 'isolated-save-probe');
      try {
        await independent.navigate(probe);
        assert.deepEqual(await dbList(independent), []);
        assert.deepEqual(await saveFiles(independent), {});
        assert.deepEqual(await persistedSlot(qa, 2, 1), slot);
      } finally {
        await independent.close();
      }
      return { savedSlot: slot.slot, cleanDatabaseList: [] };
    }, qa);
    await qa.close();
    return;
  }
  if (suite === 'saves') {
    await command(qa, 'vf2fixture');
    await command(qa, 'region:6');
    await testSave(qa);
    await testIsolation(client, qa, probe, false);
    return;
  }
  if (suite === 'actions') {
    await testGameplay(qa);
    return;
  }
  if (suite === 'battle') {
    await testBattle(qa);
    return;
  }
  if (suite === 'explore') {
    await testExplore(qa);
    return;
  }
  if (suite === 'lighting9') {
    await testLighting(qa);
    await qa.close();
    return;
  }
  for (const [w, h] of [[1280, 720], [390, 844]]) {
    await qa.resize(w, h);
    await openMenu(qa);
    for (const name of pageNames) {
      await check(`${w}x${h} click ${name}`, async () => {
        const snapshot = await navigateMenu(qa, name);
        for (const nav of pageNames) {
          const rect = control(snapshot, `Nav${nav}`);
          assert(rect, `Missing nav control ${nav}`);
          const [left, top, right, bottom] = bounds(rect);
          assert(left >= -1 && top >= -1 && right <= snapshot.vp[0] + 1 && bottom <= snapshot.vp[1] + 1, `Nav ${nav} outside logical viewport: ${rect} / ${snapshot.vp}`);
        }
        await qa.screenshot(`web-${w}-${name}`);
        return { viewport: snapshot.vp, focused: snapshot.focus };
      }, qa);
    }
    await closeMenu(qa);
  }
  await qa.resize(1280, 720);
  await check('World and menu frame pacing', async () => {
    await measure(qa, 'world idle');
    await openMenu(qa);
    await measure(qa, 'V2 idle');
    await closeMenu(qa);
    return qa.evaluate(`({ marks: window.__vvMarks ?? {}, resources: performance.getEntriesByType('resource').filter(item => /\\.(wasm|pck)$/.test(item.name)).map(({name, duration, transferSize, encodedBodySize, decodedBodySize}) => ({name, duration, transferSize, encodedBodySize, decodedBodySize})) })`);
  }, qa);
  await testGameplay(qa);
  await testIsolation(client, qa, probe);
}

// Independent Web QA lane for Battle Interface V2 and the legacy fallback.
async function testBattle(qa) {
  await command(qa, 'battleui:v2');
  await command(qa, 'encounter:0');
  await waitFor('battle V2 mounts', async () => {
    const state = await battleState(qa);
    return state.battle === true && state.battle_v2 === true;
  }, 20000);
  await waitFor('battle command menu ready', async () => (await qa.battleSnapshot())?.rects?.Quick, 20000);
  await qa.screenshot('battle-command');

  // Real pointer selection: the QA snapshot publishes logical-viewport rects
  // and logicalPoint maps them onto the actual browser canvas, so this taps
  // the button exactly where it is drawn.
  await clickBattle(qa, 'Skills');
  await waitFor('skill picker opens (pointer)', async () => (await qa.battleSnapshot())?.rects?.Skill0, 8000);
  await qa.key('Enter');
  await waitFor('target marker shows', async () => (await qa.battleSnapshot())?.rects?.EnemyTarget, 8000);
  await qa.screenshot('battle-target');
  await qa.key('Escape');
  await waitFor('target cancelled', async () => !(await qa.battleSnapshot())?.rects?.EnemyTarget, 8000);

  // Escape returns focus to the Skills button, so Enter reopens the picker.
  await qa.key('Enter');
  await waitFor('skill picker reopens', async () => (await qa.battleSnapshot())?.rects?.Skill0, 8000);
  await qa.key('Enter');
  for (let step = 0; step < 12; step++) {
    const snapshot = await qa.battleSnapshot();
    if (snapshot?.focus === 'Confirm') break;
    await qa.key('Tab');
  }
  await qa.key('Enter');
  await qa.key('Enter');
  await qa.screenshot('battle-timing');
  await waitFor('battle result', async () => (await qa.battleSnapshot())?.result === true, 25000);
  await qa.screenshot('battle-victory');
  await qa.key('Enter');
  await waitFor('return to field', async () => (await battleState(qa)).battle !== true, 15000);

  // Legacy battle fallback: same encounter, original interface.
  await command(qa, 'battleui:legacy');
  await command(qa, 'encounter:0');
  await waitFor('legacy battle mounts', async () => {
    const state = await battleState(qa);
    return state.battle === true && state.battle_v2 !== true;
  }, 20000);
  await qa.screenshot('battle-legacy');
  await command(qa, 'battle:auto');
  await delay(1500);
  await qa.key('Enter');
  await delay(800);

  // Compact layout for the V2 battle.
  await qa.resize(390, 844);
  await command(qa, 'battleui:v2');
  await command(qa, 'encounter:0');
  await waitFor('compact battle mounts', async () => (await qa.battleSnapshot())?.rects?.Quick, 20000);
  // Compact pointer reachability: the command row is a fixed region, so the
  // tap must open the picker at 390x844 too.
  await clickBattle(qa, 'Skills');
  await waitFor('compact pointer opens the skill picker', async () => (await qa.battleSnapshot())?.rects?.Skill0, 8000);
  await qa.screenshot('battle-compact');
  await command(qa, 'battle:auto');
  await delay(800);
}

// Exploration V2 lane: HUD, minimap, real keyboard movement, region change,
// NPC dialogue, puzzle modal, menu and battle transitions. Uses the same QA
// bridge commands as the other lanes for world routing, but every interaction
// under test is a real key event.
async function testLighting(qa) {
  await check('M9 outdoor field accepts real keyboard movement', async () => {
    const before = await world(qa, state => state.map === 0 && state.exploration_v2);
    await qa.key('d', 320);
    const after = await world(qa, state => state.cx > before.cx);
    await qa.screenshot('m9-kampung');
    return { from: before.cx, to: after.cx };
  }, qa);
  for (const [map, name] of [[2, 'danau'], [3, 'gua']]) {
    await check(`M9 ${name} renders after a region change`, async () => {
      await command(qa, `region:${map}`);
      await world(qa, state => state.map === map && state.minimap_w > 0);
      await qa.screenshot(`m9-${name}`);
    }, qa);
  }
}

async function testExplore(qa) {
  const state = () => qa.evaluate('window.__vvState ?? {}');
  await waitFor('exploration state published', async () => (await state()).region_hud !== undefined, 20000);
  await check('Exploration HUD V2 is active with a sized minimap', async () => {
    const st = await state();
    assert.equal(st.exploration_v2, true);
    assert(st.minimap_w > 0 && st.minimap_h > 0, `minimap not laid out: ${st.minimap_w}x${st.minimap_h}`);
    return { region: st.region_hud, minimap: [st.minimap_w, st.minimap_h] };
  }, qa);
  await qa.screenshot('explore-hud');

  await check('Keyboard movement moves the player', async () => {
    const before = await state();
    await qa.key('d', 320);
    await delay(250);
    const after = await state();
    assert(after.cx > before.cx, `player x did not advance (${before.cx} -> ${after.cx})`);
    return [before.cx, after.cx];
  }, qa);

  await check('Region transition updates the HUD and the minimap', async () => {
    const before = await state();
    await command(qa, 'region:5');
    await delay(500);
    const after = await state();
    assert.equal(after.map, 5);
    assert.notEqual(after.region_hud, before.region_hud);
    assert(after.minimap_w > 0, 'minimap lost its layout after the region change');
    return { from: before.region_hud, to: after.region_hud };
  }, qa);
  await qa.screenshot('explore-region');

  await check('NPC dialogue opens and closes with real keyboard input', async () => {
    await command(qa, 'teleport:6,184,104');
    await delay(400);
    assert.equal((await state()).near_kind, 'npc');
    await qa.key('e');
    await delay(350);
    const open = await state();
    assert.equal(open.dialogue, true);
    assert.equal(open.dialogue_hud, true);
    await qa.screenshot('explore-dialogue');
    for (let page = 0; page < 8 && (await state()).dialogue; page++) {
      await qa.key('e');
      await delay(220);
    }
    assert.equal((await state()).dialogue, false, 'dialogue did not finish');
    return open.dialogue_id;
  }, qa);

  await check('Puzzle modal opens and closes with real keyboard input', async () => {
    await command(qa, 'teleport:5,192,48');
    await delay(400);
    await qa.key('f');
    await delay(450);
    assert.equal(await qa.evaluate('window.__vvPuzzle'), true);
    await qa.screenshot('explore-puzzle');
    await qa.key('Escape');
    await delay(400);
    assert.equal(await qa.evaluate('window.__vvPuzzle'), false);
    return true;
  }, qa);

  await check('Menu transition returns ownership to exploration', async () => {
    await qa.key('Escape');
    await delay(450);
    assert.equal(await qa.evaluate('window.__vvMenu'), true);
    await qa.screenshot('explore-menu');
    await qa.key('Escape');
    await delay(450);
    assert.equal(await qa.evaluate('window.__vvMenu'), false);
    return true;
  }, qa);

  await check('Compact resize keeps the HUD inside the viewport', async () => {
    const before = await state();
    await qa.resize(390, 844);
    await delay(700);
    const after = await state();
    assert(after.hud_root_w < 400, `HUD did not adopt the compact width: ${after.hud_root_w}`);
    assert(after.minimap_w < before.minimap_w, `minimap did not shrink: ${before.minimap_w} -> ${after.minimap_w}`);
    assert(after.minimap_w > 0 && after.minimap_h > 0, 'minimap lost its layout');
    await qa.screenshot('explore-compact');
    await qa.resize(1280, 720);
    await delay(500);
    return { hud: [before.hud_root_w, after.hud_root_w], minimap: [before.minimap_w, after.minimap_w] };
  }, qa);

  await check('Battle opens from exploration with the V2 interface', async () => {
    await command(qa, 'battleui:v2');
    await command(qa, 'encounter:0');
    await waitFor('battle mounts', async () => (await state()).battle === true, 20000);
    const st = await state();
    assert.equal(st.battle_v2, true, 'battle did not use the V2 interface');
    assert.notEqual(st.battle_phase, '');
    await qa.screenshot('explore-battle');
    return { phase: st.battle_phase, foe: st.battle_foe };
  }, qa);
}

async function testGameplay(qa) {
  await openMenu(qa);
  await check('Party keyboard member switch', async () => {
    const before = await qa.requireMenu('party');
    await qa.key('e');
    const after = await qa.requireMenu('party');
    assert.notEqual(after.selected, before.selected, 'Member must change from real E key event');
    return [before.selected, after.selected];
  }, qa);
  await check('Party pointer member switch', async () => {
    const before = await qa.requireMenu('party');
    const target = (before.selected + 1) % before.party.hp.length;
    await click(qa, `PartyMember${target}`);
    const after = await qa.requireMenu('party');
    assert.equal(after.selected, target);
    return [before.selected, after.selected];
  }, qa);
  await check('Gear preview, cancel, equip and talisman', async () => {
    const before = await navigateMenu(qa, 'gear');
    const selected = before.selected ?? 0;
    const start = gearValue(before, selected);
    const target = start === 1 ? 2 : 1;
    await click(qa, `Item${target}`);
    const preview = await qa.requireMenu('gear');
    assert.equal(gearValue(preview, selected), start, 'Preview must not equip before confirm');
    assert.match(controlState(preview, 'Preview', 'text') ?? '', /^Pratinjau .+\S/);
    for (const stat of ['Atk', 'Def']) {
      const current = controlState(preview, stat + 'Current', 'text');
      const proposed = controlState(preview, stat + 'Preview', 'text');
      const delta = controlState(preview, stat + 'Delta', 'text');
      assert.match(current ?? '', /^\d+$/);
      assert.match(proposed ?? '', /^\d+$/);
      const expected = Number(proposed) - Number(current);
      assert.equal(delta, expected > 0 ? `+${expected}` : String(expected));
    }
    await qa.screenshot('web-gear-stat-preview');
    await click(qa, 'Cancel');
    const canceled = await qa.requireMenu('gear');
    assert.equal(gearValue(canceled, selected), start);
    await click(qa, `Item${target}`);
    await click(qa, 'Confirm');
    const equipped = await qa.requireMenu('gear');
    assert.equal(gearValue(equipped, selected), target);
    const talisman = talismanValue(equipped) === 1 ? 2 : 1;
    await click(qa, `Talisman${talisman}`);
    await click(qa, 'TalismanConfirm');
    const finished = await qa.requireMenu('gear');
    assert.equal(talismanValue(finished), talisman);
    return { selected, equipment: [start, target], talisman };
  }, qa);
  await check('Skill and job insufficient JP', async () => {
    await navigateMenu(qa, 'jobs');
    await click(qa, 'Skill0');
    const snapshot = await qa.requireMenu('jobs');
    assert.equal(controlState(snapshot, 'Learn', 'disabled'), true, 'Learn button must be disabled');
    assert.match(controlState(snapshot, 'SkillDetail', 'text') ?? '', /JP/i);
    return controlState(snapshot, 'SkillDetail', 'text');
  }, qa);
  await check('Settings control dispatch', async () => {
    const snapshot = await navigateMenu(qa, 'settings');
    const before = controlState(snapshot, 'ReducedMotion', 'pressed');
    await click(qa, 'ReducedMotion');
    const after = await qa.requireMenu('settings');
    assert.equal(controlState(after, 'ReducedMotion', 'pressed'), !before);
    await click(qa, 'ReducedMotion');
    await click(qa, 'TextScale125');
    const enlarged = await qa.requireMenu('settings');
    assert(enlarged.scale > after.scale, `Text scale did not grow: ${after.scale} → ${enlarged.scale}`);
    await click(qa, 'TextScale100');
    const restored = await qa.requireMenu('settings');
    assert(Math.abs(restored.scale - after.scale) < 0.01);
    return { reducedMotion: [before, !before, before] };
  }, qa);
  await check('Journal and map region selection', async () => {
    const journal = await navigateMenu(qa, 'journal');
    assert(controlState(journal, 'MainText', 'text')?.length, 'Main quest text must be present');
    const map = await navigateMenu(qa, 'map');
    const chips = Object.keys(map.rects ?? {}).filter(name => /^MapChip[0-9]+$/i.test(name));
    assert(chips.length > 1, 'Map must expose multiple region controls');
    const before = controlState(map, 'Detail', 'text');
    await click(qa, chips.at(-1));
    const after = await qa.requireMenu('map');
    assert.notEqual(controlState(after, 'Detail', 'text'), before);
    return { regions: chips.length };
  }, qa);
  await closeMenu(qa);
  await check('Skill learning and secondary job (JP fixture)', async () => {
    await command(qa, 'vf2fixture');
    await openMenu(qa);
    await navigateMenu(qa, 'jobs');
    await click(qa, 'Member0');
    await click(qa, 'Skill0');
    const before = await qa.requireMenu('jobs');
    assert.equal(controlState(before, 'Learn', 'disabled'), false, 'Learn must be enabled with 6 JP fixture');
    await click(qa, 'Learn');
    const learned = await qa.requireMenu('jobs');
    assert.notDeepEqual(learned.party.job_progress, before.party.job_progress);
    const option = Object.keys(learned.rects ?? {}).find(name => /JobOption[0-3]$/.test(name) && !controlState(learned, name, 'disabled'));
    assert(option, 'Expected an enabled secondary job option');
    await click(qa, option);
    await click(qa, 'JobConfirm');
    const after = await qa.requireMenu('jobs');
    assert.notEqual(after.party.secondary[0], before.party.secondary[0]);
    return { jpBefore: before.party.job_progress, jpAfter: learned.party.job_progress, secondary: after.party.secondary[0] };
  }, qa);
  const stillInMenu = await qa.snapshot();
  if (stillInMenu) await closeMenu(qa);
  await check('Merchant purchase and tonic use (merchant and HP fixture)', async () => {
    await command(qa, 'teleport:6,184,112');
    const near = await world(qa, state => state.map === 6 && /pedagang/.test(state.near));
    await openMenu(qa);
    const before = await navigateMenu(qa, 'inventory');
    assert.equal(controlState(before, 'Buy', 'disabled'), false);
    await click(qa, 'Buy');
    const purchased = await qa.requireMenu('inventory');
    assert.equal(purchased.inventory.tonics, before.inventory.tonics + 1);
    assert(purchased.inventory.coins < before.inventory.coins);
    await click(qa, 'Use');
    const used = await qa.requireMenu('inventory');
    assert.equal(used.inventory.tonics, purchased.inventory.tonics - 1);
    assert(used.party.hp[0] > purchased.party.hp[0]);
    return { near: near.near, before: before.inventory, purchased: purchased.inventory, used: used.inventory, hp: [purchased.party.hp[0], used.party.hp[0]] };
  }, qa);
  if (await qa.snapshot()) await closeMenu(qa);
  await check('390x844 scroll to gear actions at 150% and return via on-screen button', async () => {
    await qa.resize(390, 844);
    await openMenu(qa);
    const settings = await navigateMenu(qa, 'settings');
    await click(qa, 'TextScale150');
    await waitFor('compact 150% text scale', async () => {
      const scaled = await qa.requireMenu('settings');
      return scaled.scale > settings.scale;
    });
    const gear = await navigateMenu(qa, 'gear');
    const [left, top, right, bottom] = bounds(control(gear, 'Actions'));
    assert(left >= 0 && right <= gear.vp[0], `Gear actions overrun viewport width: ${left}–${right} / ${gear.vp[0]}`);
    const target = gearValue(gear, gear.selected) === 1 ? 0 : 1;
    await click(qa, `Item${target}`);
    await click(qa, 'Cancel');
    const canceled = await qa.requireMenu('gear');
    assert.equal(gearValue(canceled, gear.selected), gearValue(gear, gear.selected));
    assert(canceled.scroll > 0, 'Narrow gear action should be reachable by scrolling');
    await qa.screenshot('web-390-gear-actions');
    await navigateMenu(qa, 'settings');
    await click(qa, 'TextScale100');
    await closeMenuButton(qa);
    return { actionBounds: [left, top, right, bottom], scroll: canceled.scroll };
  }, qa);
  if (await qa.snapshot()) await closeMenu(qa);
  await qa.resize(1280, 720);
  await testSave(qa);
}

async function testSave(qa) {
  let baseline;
  await check('V2 Save writes complete RPG payload to IndexedDB', async () => {
    baseline = await world(qa);
    await openMenu(qa);
    await navigateMenu(qa, 'save');
    await click(qa, 'Slot2');
    await click(qa, 'Save');
    const saved = await persistedSlot(qa, 2, 1);
    assert(saved.world && saved.party && saved.journal && saved.field_snapshot);
    assert.equal(saved.world.map_id, baseline.map);
    assert(Math.abs(saved.world.pos_x - baseline.x) < 1);
    assert(Math.abs(saved.world.pos_y - baseline.y) < 1);
    assert.deepEqual(saved.party.hp, baseline.party_hp);
    await qa.screenshot('web-save-persisted');
    return saved;
  }, qa);
  await check('Clear confirmation and cancellation preserve other slot', async () => {
    await click(qa, 'Slot3');
    await click(qa, 'Save');
    await persistedSlot(qa, 3, 1);
    const savedSlotPage = await qa.requireMenu('save');
    assert(controlState(savedSlotPage, 'SlotLine', 'text')?.includes(baseline.map_name),
      `Saved slot label must show the persisted region ${baseline.map_name}`);
    await qa.screenshot('web-slot3-region');
    await click(qa, 'Slot2');
    await click(qa, 'Save');
    await waitFor('overwrite confirmation dialog', async () => /Ganti/.test((await qa.snapshot())?.dialog));
    await qa.screenshot('web-overwrite-confirmation');
    await click(qa, 'Batal', { popup: true });
    await waitFor('overwrite cancelled', async () => !(await qa.requireMenu('save')).dialog);
    await persistedSlot(qa, 2, 1);
    await click(qa, 'Slot3');
    await click(qa, 'Clear');
    await waitFor('clear confirmation dialog', async () => (await qa.snapshot())?.dialog);
    await qa.screenshot('web-clear-confirmation');
    await qa.key('Escape');
    await waitFor('clear cancelled', async () => (await qa.requireMenu('save')).dialog ? false : true);
    await persistedSlot(qa, 3, 1);
    await click(qa, 'Clear');
    await waitFor('confirmation reopened', async () => (await qa.snapshot())?.dialog);
    await click(qa, 'Konfirmasi', { popup: true });
    await waitFor('slot 3 removed', async () => !Object.keys(await saveFiles(qa)).some(key => key.endsWith('/slot3.json')));
    await persistedSlot(qa, 2, 1);
  }, qa);
  await check('V2 menu Load round trip restores field e.g. position, flags and supplies', async () => {
    assert(baseline, 'Baseline save must exist');
    const slot = await persistedSlot(qa, 2, 1);
    await closeMenu(qa);
    const changedMap = baseline.map === 0 ? 1 : 0;
    await command(qa, `region:${changedMap}`);
    const changed = await world(qa, state => state.map === changedMap);
    assert.notEqual(changed.map, baseline.map);
    await openMenu(qa);
    const gear = await navigateMenu(qa, 'gear');
    const current = gearValue(gear, gear.selected);
    const alternate = current === 1 ? 2 : 1;
    await click(qa, `Item${alternate}`);
    await click(qa, 'Confirm');
    const mutated = await qa.requireMenu('gear');
    assert.equal(gearValue(mutated, gear.selected), alternate);
    assert.notDeepEqual(mutated.party, slot.party);
    await navigateMenu(qa, 'save');
    await click(qa, 'Slot2');
    await click(qa, 'Load');
    const loaded = await world(qa, state => state.map === baseline.map && state.ticks >= baseline.ticks);
    for (const item of ['map', 'flags', 'coins', 'tonics', 'party_hp', 'chest_taken', 'clues']) {
      assert.deepEqual(loaded[item], baseline[item], `Restored ${item}`);
    }
    assert(Math.abs(loaded.x - baseline.x) < 1 && Math.abs(loaded.y - baseline.y) < 1);
    const menu = await openMenu(qa);
    assert.deepEqual(menu.party, slot.party);
    await closeMenu(qa);
    return { map: loaded.map, x: loaded.x, y: loaded.y, partyHp: loaded.party_hp, coins: loaded.coins, tonics: loaded.tonics };
  }, qa);
}

async function testIsolation(client, qa, probe, runLegacy = true) {
  await check('Same-context browser reload persists and continues IndexedDB slot', async () => {
    const before = await persistedSlot(qa, 2, 1);
    const oldOriginTime = await qa.evaluate('performance.timeOrigin');
    await qa.rpc('Page.reload', { ignoreCache: true });
    await waitFor('reloaded title rendering', () => qa.evaluate(
      `performance.timeOrigin !== ${oldOriginTime} && Boolean(window.__vvTitle?.persistent)`), 65000);
    const after = await persistedSlot(qa, 2, 1);
    assert.deepEqual(after, before);
    await qa.screenshot('web-reloaded-save-title');
    const [left, top] = await qa.canvasRect();
    await qa.tap(left + 2, top + 2);
    await qa.key('Tab');
    await qa.key('Enter');
    await qa.key('Enter');
    const continued = await world(qa, state => state.map === before.world.map_id);
    assert(Math.abs(continued.x - before.world.pos_x) < 1 && Math.abs(continued.y - before.world.pos_y) < 1);
    return { slot: after.slot, revision: after.revision };
  }, qa);
  await qa.navigate(probe);
  const other = await Page.open(client, [1280, 720], 'isolated-legacy');
  await check('Independent browser context at the same origin starts empty', async () => {
    await other.navigate(probe);
    assert.deepEqual(await dbList(other), []);
    assert((await persistedSlot(qa, 2, 1)).revision === 1);
  }, other);
  await qa.close();
  if (runLegacy) {
    await title(other, legacyUrl);
    assert.deepEqual(await saveFiles(other), {});
    await testLegacy(other);
  }
  await other.close();
}

async function testLegacy(page) {
  await check('Legacy web fallback with flag disabled', async () => {
    await play(page);
    await page.key('m');
    await waitFor('legacy menu live', () => page.evaluate('window.__vvMenuState ?? false'));
    assert.equal(await page.evaluate('window.__vvV2 ?? null'), null);
    await page.screenshot('web-legacy-fallback');
  }, page);
}
