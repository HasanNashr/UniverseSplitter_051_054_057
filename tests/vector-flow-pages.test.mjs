import assert from 'node:assert/strict';
import test from 'node:test';

import {
  NO_JOB,
  bindVectorFlowPages,
  characterRoster,
  equipmentPreview,
  inventoryModel,
  jobModel,
  parsePathLegends,
  secondaryJobOptions,
  skillReasonText,
  tonicRecipient,
} from '../public/ui/vector-flow-pages.mjs';

// ---------------------------------------------------------------------------
// View-model murni
// ---------------------------------------------------------------------------

test('tonicRecipient mirrors injured_ally: lowest HP ratio, first wins ties, downed skipped', () => {
  // 80/100=.8, 30/60=.5, 40/80=.5 -> seri dimenangkan kandidat pertama (1).
  assert.equal(tonicRecipient([
    { hp: 80, max_hp: 100 },
    { hp: 30, max_hp: 60 },
    { hp: 40, max_hp: 80 },
  ]), 1);
  // HP lebih rendah belum tentu rasio lebih rendah: 35/70=.5 vs 40/100=.4.
  assert.equal(tonicRecipient([{ hp: 40, max_hp: 100 }, { hp: 35, max_hp: 70 }]), 0);
  // Persis seri -> yang pertama.
  assert.equal(tonicRecipient([{ hp: 1, max_hp: 3 }, { hp: 2, max_hp: 6 }]), 0);
  // Penuh dan tumbang dilewati; tanpa kandidat -> -1.
  assert.equal(tonicRecipient([{ hp: 90, max_hp: 90 }, { hp: 0, max_hp: 70, downed: true }]), -1);
  assert.equal(tonicRecipient([]), -1);
  assert.equal(tonicRecipient(null), -1);
});

test('inventoryModel lists items, coins, the real tonic recipient, and disabled reasons', () => {
  const allies = [
    { name: 'Vektor', hp: 70, max_hp: 90 },
    { name: 'Lina', hp: 20, max_hp: 70 },
    { name: 'Bram', hp: 120, max_hp: 120 },
    { name: 'Sari', hp: 40, max_hp: 75 },
  ];
  const model = inventoryModel({ supplies: { coins: 3, tonics: 2, merchant: false }, allies });
  assert.equal(model.use.target, 1, 'Lina punya rasio HP terburuk');
  assert.equal(model.use.targetName, 'Lina');
  assert.equal(model.use.hpBefore, 20);
  assert.equal(model.use.hpAfter, 40);
  assert.equal(model.use.heal, 20);
  assert.equal(model.use.disabled, false);
  assert.match(model.buy.reason, /Jauh dari pedagang/);
  assert.deepEqual(model.items, [{
    id: 'tonic',
    name: 'Tonik',
    effect: 'Memulihkan 20 HP anggota yang paling terluka.',
    count: 2,
    price: 5,
  }]);
  assert.equal(model.coins, 3);
  assert.equal(model.tonics, 2);

  const at = supplies => inventoryModel({ supplies, allies });
  assert.match(at({ coins: 9, tonics: 9, merchant: true }).buy.reason, /penuh \(9\)/);
  assert.match(at({ coins: 2, tonics: 1, merchant: true }).buy.reason, /Koin kurang: butuh 5, punya 2/);
  assert.match(at({ coins: 9, tonics: 0, merchant: true }).use.reason, /Tonik habis/);

  const full = allies.map(ally => ({ ...ally, hp: ally.max_hp }));
  assert.match(inventoryModel({ supplies: { coins: 9, tonics: 1, merchant: true }, allies: full }).use.reason, /HP penuh/);
  assert.match(inventoryModel({ supplies: { coins: 9, tonics: 1, merchant: true }, allies, battle: true }).use.reason, /bertarung/);
  assert.match(inventoryModel({ supplies: { coins: 9, tonics: 1, merchant: true }, allies, battle: true }).buy.reason, /bertarung/);

  // Penyembuhan dibatasi max_hp, dan anggota tumbang diberi catatan.
  assert.equal(inventoryModel({ supplies: { coins: 0, tonics: 1 }, allies: [{ name: 'Bram', hp: 115, max_hp: 120 }] }).use.hpAfter, 120);
  const downed = inventoryModel({
    supplies: { coins: 0, tonics: 1 },
    allies: [{ name: 'Vektor', hp: 90, max_hp: 90 }, { name: 'Lina', hp: 0, max_hp: 70, downed: true }],
  });
  assert.equal(downed.use.target, -1);
  assert.match(downed.use.note, /tumbang/);

  // Tanpa mesin: tidak mengarang angka.
  const empty = inventoryModel();
  assert.equal(empty.known, false);
  assert.equal(empty.rosterKnown, false);
  assert.match(empty.use.reason, /belum tersedia/);
});

test('equipmentPreview subtracts the worn bonus and adds the candidate bonus without mutating', () => {
  const items = [
    { name: 'Tanpa perlengkapan', atk: 0, def: 0 },
    { name: 'Lencana Daya', atk: 4, def: 0 },
    { name: 'Jubah Pelindung', atk: 0, def: 4 },
  ];
  const model = equipmentPreview({ items, equipped: [1, 0, 0, 0], stats: { atk: 16, def: 4 }, ally: 0, candidate: 2 });
  assert.deepEqual(model.now, { atk: 16, def: 4 });
  assert.deepEqual(model.base, { atk: 12, def: 4 }, 'bonus lama dilepas dulu');
  assert.deepEqual(model.preview, { atk: 12, def: 8 });
  assert.deepEqual(model.delta, { atk: -4, def: 4 });
  assert.equal(model.changed, true);
  assert.equal(model.next.name, 'Jubah Pelindung');
  assert.deepEqual(model.options[1].preview, { atk: 16, def: 4 });

  const same = equipmentPreview({ items, equipped: [1], stats: { atk: 16, def: 4 }, ally: 0 });
  assert.equal(same.changed, false);
  assert.deepEqual(same.preview, { atk: 16, def: 4 });

  // Kandidat tidak dikenal jatuh kembali ke item terpasang.
  assert.equal(equipmentPreview({ items, equipped: [0], stats: {}, ally: 0, candidate: 9 }).candidate, 0);
  assert.deepEqual(equipmentPreview({}).options, []);
});

test('skillReasonText and jobModel expose cost, prerequisites, JP, and lock reasons from WASM data', () => {
  assert.equal(skillReasonText({ learned: true, reason: 'learned' }), 'Sudah dipelajari.');
  assert.equal(skillReasonText({ reason: 'requires', requires: 'Tebasan', cost: 7 }), 'Terkunci: butuh Tebasan.');
  assert.equal(skillReasonText({ reason: 'requires', requires: null, cost: 7 }), 'Terkunci: prasyarat belum dipelajari.');
  assert.equal(skillReasonText({ reason: 'jp', cost: 3 }), 'JP kurang: butuh 3 JP.');
  assert.equal(skillReasonText({ reason: 'ok', cost: 5, available: true }), 'Siap dipelajari · 5 JP.');
  assert.equal(skillReasonText(null), '');

  const jobUi = {
    max_jp: 12,
    jobs: ['Penebas', 'Penyihir', 'Penjaga', 'Penyembuh'],
    allies: [{
      ally: 0,
      name: 'Vektor',
      base: 'Penebas',
      secondary: 'Penyihir',
      primary_progress: { jp: 6, level: 2 },
      secondary_progress: { jp: 2, level: 1 },
    }],
  };
  const treeUi = {
    max_jp: 12,
    allies: [{
      ally: 0,
      name: 'Vektor',
      jobs: [{
        job: 0,
        name: 'Penebas',
        role: 'primary',
        jp: 6,
        spent: 5,
        available_jp: 1,
        skills: [
          { index: 0, name: 'Tebasan', cost: 5, requires: null, learned: true, available: false, reason: 'learned' },
          { index: 1, name: 'Putaran', cost: 7, requires: 'Tebasan', learned: false, available: false, reason: 'requires' },
          { index: 2, name: 'Sayatan', cost: 3, requires: null, learned: false, available: false, reason: 'jp' },
        ],
      }],
    }],
  };
  const model = jobModel({
    jobUi,
    treeUi,
    ally: 0,
    pathActions: [{ action: 'Selidik', allyName: 'Vektor' }],
  });
  assert.equal(model.name, 'Vektor');
  assert.equal(model.primary, 'Penebas');
  assert.equal(model.secondary, 'Penyihir');
  assert.equal(model.maxJp, 12);
  assert.deepEqual(model.primaryProgress, { jp: 6, level: 2 });
  assert.deepEqual(model.pathAction, { action: 'Selidik', allyName: 'Vektor' });
  assert.deepEqual(model.skills.map(skill => [skill.name, skill.reasonText]), [
    ['Tebasan', 'Sudah dipelajari.'],
    ['Putaran', 'Terkunci: butuh Tebasan.'],
    ['Sayatan', 'JP kurang: butuh 3 JP.'],
  ]);
  assert.deepEqual(jobModel(), {
    ally: 0, name: '', primary: '', secondary: null, primaryProgress: null, secondaryProgress: null,
    maxJp: 12, jobs: [], skills: [], pathAction: null, secondaryOptions: [],
  });
});

test('secondaryJobOptions disables the primary job and marks the current pick', () => {
  const jobUi = {
    jobs: ['Penebas', 'Penyihir', 'Penjaga', 'Penyembuh'],
    allies: [{ ally: 0, name: 'Vektor', base: 'Penebas', secondary: 'Penyihir' }],
  };
  const options = secondaryJobOptions(jobUi, 0);
  assert.equal(options.length, 5);
  assert.equal(options[0].disabled, true);
  assert.match(options[0].reason, /Job utama/);
  assert.equal(options[1].current, true);
  assert.equal(options[1].disabled, false);
  assert.equal(options[4].index, NO_JOB);
  assert.equal(options[4].current, false);
  assert.deepEqual(secondaryJobOptions(null, 0), []);

  const none = secondaryJobOptions({
    jobs: ['Penebas', 'Penyihir'],
    allies: [{ ally: 0, base: 'Penebas', secondary: null }],
  }, 0);
  assert.equal(none[2].current, true);
});

test('parsePathLegends reads action names from the existing legend markup', () => {
  assert.deepEqual(parsePathLegends(['Selidik (Lina)', 'Kutil (Bram)', 'Penebas', 'Pulihkan (Sari)', '']), [
    { action: 'Selidik', allyName: 'Lina' },
    { action: 'Kutil', allyName: 'Bram' },
    { action: 'Pulihkan', allyName: 'Sari' },
  ]);
  assert.deepEqual(parsePathLegends(null), []);
});

test('characterRoster prefers party status and falls back to job UI', () => {
  assert.deepEqual(characterRoster({
    partyStatus: { allies: [{ name: 'Vektor', role: 'Penebas', hp: 90, max_hp: 90, downed: false }] },
  }), [{ index: 0, name: 'Vektor', role: 'Penebas', hp: 90, maxHp: 90, downed: false }]);
  assert.deepEqual(characterRoster({ jobUi: { allies: [{ name: 'Lina', base: 'Penyihir' }] } }), [
    { index: 0, name: 'Lina', role: 'Penyihir', hp: null, maxHp: null, downed: false },
  ]);
  assert.deepEqual(characterRoster(), []);
});

// ---------------------------------------------------------------------------
// Integrasi DOM tiruan: pratinjau tidak menyentuh mesin sampai konfirmasi
// ---------------------------------------------------------------------------

function createNode(tag, doc) {
  const listeners = new Map();
  const node = {
    tagName: tag.toUpperCase(),
    ownerDocument: doc,
    children: [],
    dataset: {},
    attributes: {},
    className: '',
    textContent: '',
    parentNode: null,
    parentElement: null,
    disabled: false,
    checked: false,
    value: '',
    type: '',
    title: '',
    src: '',
    alt: '',
    id: '',
    width: 0,
    height: 0,
    append(...items) {
      for (const item of items) {
        item.parentNode = node;
        item.parentElement = node;
        node.children.push(item);
      }
    },
    insertBefore(item, reference) {
      item.parentNode = node;
      item.parentElement = node;
      const index = reference ? node.children.indexOf(reference) : -1;
      if (index < 0) node.children.push(item);
      else node.children.splice(index, 0, item);
    },
    replaceChildren(...items) {
      node.children = [];
      node.append(...items);
    },
    setAttribute(name, value) {
      node.attributes[name] = String(value);
    },
    getAttribute(name) {
      return Object.hasOwn(node.attributes, name) ? node.attributes[name] : null;
    },
    addEventListener(type, listener) {
      if (!listeners.has(type)) listeners.set(type, []);
      listeners.get(type).push(listener);
    },
    dispatchEvent(event) {
      for (const listener of listeners.get(event.type) ?? []) listener(event);
      return true;
    },
    querySelector() {
      return null;
    },
    querySelectorAll() {
      return [];
    },
    closest() {
      return null;
    },
  };
  return node;
}

function walk(root, visit) {
  for (const child of root.children ?? []) {
    visit(child);
    walk(child, visit);
  }
}

function find(root, predicate) {
  let found = null;
  walk(root, node => {
    if (!found && predicate(node)) found = node;
  });
  return found;
}

function memoryStorage(entries = {}) {
  const data = new Map(Object.entries(entries));
  return {
    data,
    getItem: key => data.get(key) ?? null,
    setItem: (key, value) => data.set(key, value),
  };
}

test('bindVectorFlowPages previews gear and jobs without mutating until confirmed', () => {
  const doc = { createElement: tag => createNode(tag, doc) };
  const menu = createNode('dialog', doc);
  const inventory = createNode('section', doc);
  inventory.dataset.menuPage = 'inventory';
  const gearSection = createNode('section', doc);
  gearSection.dataset.menuPage = 'gear';
  const jobsSection = createNode('section', doc);
  jobsSection.dataset.menuPage = 'jobs';
  const sections = [inventory, gearSection, jobsSection];

  // Inventori
  const shelf = createNode('div', doc);
  const shopRow = createNode('div', doc);
  const effect = createNode('small', doc);
  effect.textContent = 'Memulihkan 20 HP anggota yang paling terluka.';
  const price = createNode('span', doc);
  price.textContent = '5 koin';
  shopRow.querySelector = selector => (selector === '.shop-info small' ? effect : selector === '.shop-price' ? price : null);
  const meter = createNode('meter', doc);
  meter.setAttribute('max', '9');
  inventory.append(shelf, shopRow);
  inventory.querySelector = selector => ({
    '.shop-shelf': shelf,
    '.shop-row': shopRow,
    '#tonic-stock': meter,
  }[selector] ?? null);

  // Perlengkapan
  const items = [
    { name: 'Tanpa perlengkapan', atk: 0, def: 0 },
    { name: 'Lencana Daya', atk: 4, def: 0 },
    { name: 'Jubah Pelindung', atk: 0, def: 4 },
  ];
  const equipmentGroup = createNode('div', doc);
  const gearSelects = [0, 1, 2, 3].map(ally => {
    const select = createNode('select', doc);
    select.dataset.ally = String(ally);
    select.value = '0';
    return select;
  });
  equipmentGroup.querySelector = selector => {
    const match = /data-ally="(\d)"/.exec(selector);
    return match ? gearSelects[Number(match[1])] : null;
  };
  gearSection.querySelector = selector => (selector === '.equipment-options' ? equipmentGroup : null);
  gearSection.append(equipmentGroup);

  // Skill & Job
  const jobGroup = createNode('div', doc);
  const jobSelects = [0, 1, 2, 3].map(ally => {
    const select = createNode('select', doc);
    select.dataset.ally = String(ally);
    select.value = String(NO_JOB);
    return select;
  });
  jobGroup.querySelector = selector => {
    const match = /data-ally="(\d)"/.exec(selector);
    return match ? jobSelects[Number(match[1])] : null;
  };
  jobsSection.querySelector = selector => (selector === '.job-options' ? jobGroup : null);
  jobsSection.append(jobGroup);

  const useButton = createNode('button', doc);
  const buyButton = createNode('button', doc);
  menu.querySelectorAll = selector => (selector === '[data-menu-page]' ? sections : []);
  menu.querySelector = selector => ({ '#use-tonic': useButton, '#buy-tonic': buyButton }[selector] ?? null);

  // Mesin tiruan dengan mutasi yang dicatat.
  const calls = [];
  const state = { equipped: [0, 0, 0, 0], secondary: [NO_JOB, NO_JOB, NO_JOB, NO_JOB] };
  const engine = {
    get_supplies: () => JSON.stringify({ coins: 3, tonics: 2, merchant: false }),
    get_party_status: () => JSON.stringify({
      allies: [
        { name: 'Vektor', role: 'Penebas', hp: 70, max_hp: 90, atk: 12, def: 4 },
        { name: 'Lina', role: 'Penyihir', hp: 20, max_hp: 70, atk: 14, def: 3 },
        { name: 'Bram', role: 'Penjaga', hp: 120, max_hp: 120, atk: 10, def: 7 },
        { name: 'Sari', role: 'Penyembuh', hp: 40, max_hp: 75, atk: 9, def: 4 },
      ],
    }),
    get_equipment_ui: () => JSON.stringify({ items, equipped: state.equipped }),
    set_equipment(ally, item) {
      calls.push(['equipment', ally, item]);
      state.equipped[ally] = item;
      return true;
    },
    get_job_ui: () => JSON.stringify({
      max_jp: 12,
      jobs: ['Penebas', 'Penyihir', 'Penjaga', 'Penyembuh'],
      allies: [{
        ally: 0, name: 'Vektor', base: 'Penebas', secondary: null,
        primary_progress: { jp: 5, level: 2 }, secondary_progress: null,
      }],
    }),
    get_skill_tree_ui: () => JSON.stringify({
      max_jp: 12,
      allies: [{
        ally: 0, name: 'Vektor',
        jobs: [{
          job: 0, name: 'Penebas', role: 'primary', jp: 5, spent: 0, available_jp: 5,
          skills: [
            { index: 0, name: 'Tebasan Silang', cost: 5, requires: null, learned: false, available: true, reason: 'ok' },
            { index: 1, name: 'Putaran Vektor', cost: 7, requires: 'Tebasan Silang', learned: false, available: false, reason: 'requires' },
          ],
        }],
      }],
    }),
    set_secondary_job(ally, job) {
      calls.push(['job', ally, job]);
      state.secondary[ally] = job;
      return true;
    },
    clear_secondary_job(ally) {
      calls.push(['clear', ally]);
      state.secondary[ally] = NO_JOB;
      return true;
    },
    is_battle: () => false,
  };
  // Handler asli pada <select> tetap pemilik mutasi.
  gearSelects.forEach((select, ally) => {
    select.addEventListener('change', () => engine.set_equipment(ally, Number(select.value)));
  });
  jobSelects.forEach((select, ally) => {
    select.addEventListener('change', () => {
      if (Number(select.value) === NO_JOB) engine.clear_secondary_job(ally);
      else engine.set_secondary_job(ally, Number(select.value));
    });
  });

  const storage = memoryStorage();
  const controller = bindVectorFlowPages(menu, { getEngine: () => engine, storage });
  assert.equal(bindVectorFlowPages(menu, { getEngine: () => engine }), controller, 'binding kedua tidak menggandakan panel');

  // Pratinjau inventori memakai penerima yang benar (Lina, rasio terburuk).
  const inventoryPanel = find(inventory, node => node.dataset?.vfPages === 'inventory');
  const target = find(inventoryPanel, node => node.className === 'vf-tonic-target');
  assert.match(target.textContent, /Lina · HP 20\/70 → 40 \(\+20\)/);
  assert.match(find(inventoryPanel, node => node.className === 'vf-reason').textContent, /Beli: Jauh dari pedagang/);

  // Perlengkapan: pilih opsi hanya pratinjau.
  const gearPanel = find(gearSection, node => node.dataset?.vfPages === 'gear');
  const preview = find(gearPanel, node => node.className === 'vf-gear-preview');
  assert.match(preview.textContent, /Saat ini Tanpa perlengkapan: ATK 12 → 12/);
  const option = find(gearPanel, node => node.className === 'vf-option' && node.dataset?.item === '1');
  option.dispatchEvent(new Event('click'));
  assert.deepEqual(calls, [], 'pratinjau tidak boleh mengubah mesin');
  assert.match(preview.textContent, /Pratinjau Lencana Daya/);
  assert.match(preview.textContent, /ATK 12 → 16 \(\+4\)/);

  // Batal tidak mengubah apa pun.
  const cancel = find(gearPanel, node => node.className === 'vf-cancel');
  cancel.dispatchEvent(new Event('click'));
  assert.deepEqual(calls, []);
  assert.equal(state.equipped[0], 0);

  // Konfirmasi memakai jalur handler yang sudah ada.
  find(gearPanel, node => node.className === 'vf-option' && node.dataset?.item === '1').dispatchEvent(new Event('click'));
  const confirm = find(gearPanel, node => node.className === 'vf-confirm');
  confirm.dispatchEvent(new Event('click'));
  assert.deepEqual(calls, [['equipment', 0, 1]]);
  assert.equal(state.equipped[0], 1);

  // Skill & Job: daftar skill dengan alasan kunci, job sekunder lewat select asli.
  const jobsPanel = find(jobsSection, node => node.dataset?.vfPages === 'jobs');
  const locked = find(jobsPanel, node => node.className === 'vf-skill is-locked');
  assert.match(locked.children[1].textContent, /Butuh|Terkunci|JP/);
  const jobOption = find(jobsPanel, node => node.className === 'vf-option' && node.dataset?.job === '1');
  jobOption.dispatchEvent(new Event('click'));
  assert.deepEqual(calls, [['equipment', 0, 1]], 'pratinjau job belum mengubah mesin');
  find(jobsPanel, node => node.className === 'vf-confirm').dispatchEvent(new Event('click'));
  assert.deepEqual(calls, [['equipment', 0, 1], ['job', 0, 1]]);
  assert.equal(state.secondary[0], 1);

  // Selector karakter menyimpan pilihan anggota.
  controller.selectAlly(2);
  assert.equal(controller.ally, 2);
  assert.equal(storage.data.get('vector-valley:menu-ally:v1'), '2');
});
