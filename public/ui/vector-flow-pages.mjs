// Vector Flow: pengayaan halaman Inventori, Perlengkapan, dan Skill & Job.
//
// Modul ini menambah panel baca/pratinjau ke halaman [data-menu-page] yang
// sudah ada TANPA membuat ulang form atau ID yang diikat handler engine.
// Semua mutasi tetap lewat kontrol asli: tombol konfirmasi mengubah nilai
// <select> yang sudah diikat lalu mengirim event 'change', sehingga
// bindEquipment/bindJobs di expedition.mjs tetap pemilik satu-satunya
// pemanggilan set_equipment/set_secondary_job.
//
// Aturan angka disalin dari mesin Rust, bukan dikarang di peramban:
// - Penerima tonik: `injured_ally()` yang dipakai `use_tonic()` di
//   game_wasm/src/lib.rs (bandingkan hp/max_hp lewat perkalian silang,
//   seri dimenangkan kandidat pertama - sama dengan `min_by`).
// - Statistik efektif perlengkapan: `get_party_status()` sudah termasuk
//   bonus item terpasang; pratinjau = sekarang - bonus lama + bonus kandidat.

export const TONIC_HEAL = 20;
export const TONIC_PRICE = 5;
export const TONIC_MAX = 9;
export const NO_JOB = 255;

const ALLY_KEY = 'vector-valley:menu-ally:v1';
const DEFAULT_EFFECT = 'Memulihkan 20 HP anggota yang paling terluka.';

// Satu controller per dialog: pemanggilan kedua (mis. dari index.html setelah
// supplies.mjs) tidak boleh menggandakan panel.
const boundMenus = new WeakMap();

function numeric(value, fallback = 0) {
  return typeof value === 'number' && Number.isFinite(value) ? value : fallback;
}

function integer(value, fallback = 0) {
  return Number.isInteger(value) ? value : fallback;
}

function parseJson(raw, fallback = null) {
  if (raw && typeof raw === 'object') return raw;
  if (typeof raw !== 'string') return fallback;
  try {
    const value = JSON.parse(raw);
    return value ?? fallback;
  } catch {
    return fallback;
  }
}

function clampIndex(index, length) {
  if (!Number.isInteger(index) || index < 0) return 0;
  if (!length) return index;
  return Math.min(index, length - 1);
}

// ---------------------------------------------------------------------------
// View-model murni (tanpa DOM, mudah diuji)
// ---------------------------------------------------------------------------

// Salinan `injured_ally()` di lib.rs: lewati yang tumbang atau HP penuh, lalu
// pilih rasio hp/max_hp terkecil; bila seri, kandidat pertama menang.
export function tonicRecipient(allies) {
  if (!Array.isArray(allies)) return -1;
  let best = -1;
  for (let index = 0; index < allies.length; index += 1) {
    const ally = allies[index];
    if (!ally || ally.downed || !(ally.hp < ally.max_hp)) continue;
    if (best < 0) {
      best = index;
      continue;
    }
    const current = allies[best];
    // Rust: (a.hp * b.max_hp).cmp(&(b.hp * a.max_hp)); min_by menyimpan yang
    // pertama saat sama, jadi hanya ganti bila kandidat baru benar-benar lebih kecil.
    if (ally.hp * current.max_hp < current.hp * ally.max_hp) best = index;
  }
  return best;
}

// Model halaman Inventori: isi tas, koin, penerima tonik, dan alasan tombol mati.
export function inventoryModel({
  supplies = null,
  allies = null,
  battle = false,
  price = TONIC_PRICE,
  max = TONIC_MAX,
  effect = DEFAULT_EFFECT,
} = {}) {
  const known = supplies !== null && supplies !== undefined;
  const rosterKnown = Array.isArray(allies);
  const roster = rosterKnown ? allies : [];
  const coins = integer(supplies?.coins);
  const tonics = integer(supplies?.tonics);
  const merchant = supplies?.merchant === true;
  const target = tonicRecipient(roster);
  const ally = target >= 0 ? roster[target] : null;
  const hpBefore = ally ? integer(ally.hp) : null;
  const hpMax = ally ? integer(ally.max_hp) : null;
  const hpAfter = ally ? Math.min(hpMax, hpBefore + TONIC_HEAL) : null;

  const useReasons = [];
  if (battle) useReasons.push('Tidak bisa memakai tonik saat bertarung.');
  if (!known) useReasons.push('Data persediaan belum tersedia.');
  else if (tonics === 0) useReasons.push('Tonik habis.');
  else if (!rosterKnown) useReasons.push('Data regu belum tersedia.');
  else if (target < 0) useReasons.push('Semua anggota ber-HP penuh.');

  const buyReasons = [];
  if (battle) buyReasons.push('Tidak bisa membeli saat bertarung.');
  if (!known) buyReasons.push('Data persediaan belum tersedia.');
  else if (!merchant) buyReasons.push('Jauh dari pedagang: temui Pedagang Titik.');
  else if (tonics >= max) buyReasons.push(`Persediaan tonik penuh (${max}).`);
  else if (coins < price) buyReasons.push(`Koin kurang: butuh ${price}, punya ${coins}.`);

  const downed = roster.some(entry => entry?.downed);
  return {
    known,
    rosterKnown,
    coins,
    tonics,
    merchant,
    price,
    max,
    items: [{ id: 'tonic', name: 'Tonik', effect, count: tonics, price }],
    use: {
      disabled: useReasons.length > 0,
      reason: useReasons[0] ?? '',
      reasons: useReasons,
      target,
      targetName: ally?.name ?? '',
      hpBefore,
      hpMax,
      hpAfter,
      heal: ally ? hpAfter - hpBefore : 0,
      note: downed ? 'Tonik tidak membangunkan anggota tumbang.' : '',
    },
    buy: { disabled: buyReasons.length > 0, reason: buyReasons[0] ?? '', reasons: buyReasons },
  };
}

// Pratinjau perlengkapan. `stats` adalah statistik efektif saat ini (sudah
// termasuk item terpasang): dasar = sekarang - bonus lama; pratinjau = dasar +
// bonus kandidat. Tidak ada mutasi di sini.
export function equipmentPreview({ items = [], equipped = [], stats = {}, ally = 0, candidate = null } = {}) {
  const list = Array.isArray(items) ? items : [];
  const worn = Array.isArray(equipped) ? equipped : [];
  const current = clampIndex(integer(worn[ally]), Math.max(list.length, 1));
  const item = list[current] ?? { name: 'Tanpa perlengkapan', atk: 0, def: 0 };
  const now = { atk: integer(stats?.atk), def: integer(stats?.def) };
  const base = { atk: now.atk - integer(item.atk), def: now.def - integer(item.def) };
  const target = Number.isInteger(candidate) && list[candidate] ? candidate : current;
  const next = list[target] ?? item;
  const preview = { atk: base.atk + integer(next.atk), def: base.def + integer(next.def) };
  const options = list.map((option, index) => ({
    index,
    name: option?.name ?? `Item ${index}`,
    atk: integer(option?.atk),
    def: integer(option?.def),
    equipped: index === current,
    preview: { atk: base.atk + integer(option?.atk), def: base.def + integer(option?.def) },
  }));
  return {
    ally,
    current,
    candidate: target,
    changed: target !== current,
    item,
    next,
    now,
    base,
    preview,
    delta: { atk: preview.atk - now.atk, def: preview.def - now.def },
    options,
  };
}

// Teks alasan dari aturan Rust (reason: learned/requires/jp/ok).
export function skillReasonText(skill) {
  if (!skill) return '';
  if (skill.learned) return 'Sudah dipelajari.';
  if (skill.reason === 'requires') {
    return skill.requires ? `Terkunci: butuh ${skill.requires}.` : 'Terkunci: prasyarat belum dipelajari.';
  }
  if (skill.reason === 'jp') return `JP kurang: butuh ${skill.cost} JP.`;
  if (skill.reason === 'ok' || skill.available) return `Siap dipelajari · ${skill.cost} JP.`;
  return `Terkunci · ${skill.cost} JP.`;
}

// Pilihan job sekunder dari get_job_ui().allies[ally]; job utama tidak boleh
// dipakai sebagai job sekunder (aturan set_secondary_job di Rust).
export function secondaryJobOptions(jobUi, ally = 0) {
  const info = Array.isArray(jobUi?.allies) ? jobUi.allies[ally] : null;
  if (!info) return [];
  const jobs = Array.isArray(jobUi?.jobs) ? jobUi.jobs : [];
  const current = info.secondary == null ? NO_JOB : jobs.indexOf(info.secondary);
  const options = jobs.map((name, index) => ({
    index,
    name,
    current: index === current,
    disabled: name === info.base,
    reason: name === info.base ? 'Job utama tidak bisa dipakai sebagai job sekunder.' : '',
  }));
  options.push({
    index: NO_JOB,
    name: 'Tidak ada',
    current: current === NO_JOB || current < 0,
    disabled: false,
    reason: '',
  });
  return options;
}

// Detail per karakter untuk halaman Skill & Job.
export function jobModel({ jobUi = null, treeUi = null, ally = 0, pathActions = [] } = {}) {
  const info = Array.isArray(jobUi?.allies) ? jobUi.allies[ally] ?? null : null;
  const treeAlly = Array.isArray(treeUi?.allies)
    ? treeUi.allies.find(entry => entry?.ally === ally) ?? treeUi.allies[ally] ?? null
    : null;
  const maxJp = integer(jobUi?.max_jp, 12);
  const jobs = (Array.isArray(treeAlly?.jobs) ? treeAlly.jobs : []).map(job => ({
    job: integer(job?.job),
    name: job?.name ?? '',
    role: job?.role ?? 'primary',
    jp: integer(job?.jp),
    spent: integer(job?.spent),
    availableJp: integer(job?.available_jp),
    skills: (Array.isArray(job?.skills) ? job.skills : []).map(skill => ({
      ...skill,
      job: integer(job?.job),
      jobName: job?.name ?? '',
      role: job?.role ?? 'primary',
      reasonText: skillReasonText(skill),
    })),
  }));
  return {
    ally,
    name: info?.name ?? treeAlly?.name ?? '',
    primary: info?.base ?? '',
    secondary: info?.secondary ?? null,
    primaryProgress: info?.primary_progress ?? null,
    secondaryProgress: info?.secondary_progress ?? null,
    maxJp,
    jobs,
    skills: jobs.flatMap(job => job.skills),
    pathAction: pathActions.find(entry => entry.allyName === info?.name) ?? null,
    secondaryOptions: secondaryJobOptions(jobUi, ally),
  };
}

// "Selidik (Lina)" -> { action: 'Selidik', allyName: 'Lina' }; teks lain diabaikan.
export function parsePathLegends(texts) {
  if (!Array.isArray(texts)) return [];
  const parsed = [];
  for (const text of texts) {
    const match = /^(.*?)\s*\(([^)]+)\)\s*$/.exec(String(text ?? '').trim());
    if (match && match[1].trim()) parsed.push({ action: match[1].trim(), allyName: match[2].trim() });
  }
  return parsed;
}

// Daftar anggota dari data mesin (get_party_status lebih kaya, get_job_ui cadangan).
export function characterRoster({ partyStatus = null, jobUi = null } = {}) {
  const allies = Array.isArray(partyStatus?.allies)
    ? partyStatus.allies
    : Array.isArray(jobUi?.allies)
      ? jobUi.allies.map(entry => ({ name: entry?.name, base: entry?.base }))
      : [];
  return allies.map((ally, index) => ({
    index,
    name: ally?.name ?? `Anggota ${index + 1}`,
    role: ally?.role ?? ally?.base ?? '',
    hp: Number.isInteger(ally?.hp) ? ally.hp : null,
    maxHp: Number.isInteger(ally?.max_hp) ? ally.max_hp : null,
    downed: ally?.downed === true,
  }));
}

// ---------------------------------------------------------------------------
// Lapisan DOM
// ---------------------------------------------------------------------------

function placeholderController() {
  return { refresh() {}, selectAlly() {}, get ally() { return 0; } };
}

function createVectorFlowPages(menu, { getEngine = () => null, storage = null } = {}) {
  const doc = menu?.ownerDocument ?? globalThis.document ?? null;
  if (!menu || !doc) return placeholderController();

  const readEngine = () => {
    try {
      return getEngine?.() ?? null;
    } catch {
      return null; // mesin belum dibuat (mis. dipanggil sebelum `let engine` siap)
    }
  };
  const call = (method, ...args) => {
    const engine = readEngine();
    if (!engine || typeof engine[method] !== 'function') return undefined;
    try {
      return engine[method](...args);
    } catch {
      return undefined;
    }
  };
  const callJson = method => parseJson(call(method), null);

  const make = (tag, className = '', text = undefined) => {
    const node = doc.createElement(tag);
    if (className) node.className = className;
    if (text !== undefined) node.textContent = text;
    return node;
  };
  const place = (node, anchor, fallback) => {
    if (anchor?.parentNode?.insertBefore) {
      anchor.parentNode.insertBefore(node, anchor.nextSibling);
    } else if (anchor?.append) {
      anchor.append(node);
    } else {
      fallback?.append?.(node);
    }
  };

  const sections = [...(menu.querySelectorAll?.('[data-menu-page]') ?? [])];
  const findPage = name => sections.find(section => section?.dataset?.menuPage === name) ?? null;
  const inventoryPage = findPage('inventory');
  const jobsPage = findPage('jobs');
  const gearPages = sections.filter(section => section?.dataset?.menuPage === 'gear');
  const equipmentPage = gearPages.find(section => section.querySelector?.('.equipment-options'))
    ?? gearPages[0] ?? null;

  const useButton = menu.querySelector?.('#use-tonic') ?? null;
  const buyButton = menu.querySelector?.('#buy-tonic') ?? null;

  // Teks yang sudah ada di halaman dipakai ulang agar tidak menyalin data.
  const shopRow = inventoryPage?.querySelector?.('.shop-row') ?? null;
  const effectText = shopRow?.querySelector?.('.shop-info small')?.textContent?.trim() || DEFAULT_EFFECT;
  const priceText = shopRow?.querySelector?.('.shop-price')?.textContent ?? '';
  const priceMatch = /(\d+)/.exec(priceText);
  const tonicPrice = priceMatch ? Number(priceMatch[1]) : TONIC_PRICE;
  const meter = inventoryPage?.querySelector?.('#tonic-stock') ?? null;
  const meterMax = Number(meter?.getAttribute?.('max'));
  const tonicMax = Number.isInteger(meterMax) && meterMax > 0 ? meterMax : TONIC_MAX;

  const portraits = [...(menu.querySelectorAll?.('.party-card img') ?? [])]
    .map(img => img?.getAttribute?.('src') ?? img?.src ?? '')
    .filter(Boolean);

  const pathActions = parsePathLegends(
    [...(menu.querySelectorAll?.('.job-legend li') ?? [])].map(item => item?.textContent ?? ''),
  );

  let selectedAlly = 0;
  try {
    const saved = Number(storage?.getItem?.(ALLY_KEY));
    if (Number.isInteger(saved) && saved >= 0 && saved < 4) selectedAlly = saved;
  } catch {
    // Pilihan tetap berlaku untuk sesi ini.
  }

  let currentRoster = [];
  let rosterSignature = null;
  let gearCandidate = null;
  let jobCandidate;

  const selectors = [];
  const saveAlly = () => {
    try {
      storage?.setItem?.(ALLY_KEY, String(selectedAlly));
    } catch {
      // Penyimpanan diblokir: pilihan tetap berlaku selama menu terbuka.
    }
  };

  function roster() {
    const rows = characterRoster({
      partyStatus: callJson('get_party_status'),
      jobUi: callJson('get_job_ui'),
    });
    return rows.map((row, index) => ({
      ...row,
      portrait: portraits[index]
        || (row.name && /^[A-Za-z]+$/.test(row.name) ? `./portraits/${row.name.toLowerCase()}.svg` : ''),
    }));
  }

  function ensureRoster() {
    const rows = roster();
    currentRoster = rows;
    if (rows.length) selectedAlly = clampIndex(selectedAlly, rows.length);
    const signature = rows.map(row => `${row.name}|${row.role}|${row.portrait}`).join(';');
    if (signature === rosterSignature) return;
    rosterSignature = signature;
    for (const selector of selectors) selector.setRoster(rows);
  }

  function chooseAlly(index) {
    const limit = Math.max(currentRoster.length, 4);
    if (!Number.isInteger(index) || index < 0 || index >= limit) return;
    selectedAlly = index;
    gearCandidate = null;
    jobCandidate = undefined;
    saveAlly();
    for (const selector of selectors) selector.setSelected();
    paintGear();
    paintJobs();
  }

  function createSelector(label) {
    const root = make('div', 'vf-ally-selector');
    root.setAttribute('role', 'group');
    root.setAttribute('aria-label', label);
    const buttons = [];
    return {
      element: root,
      setRoster(rows) {
        root.replaceChildren(...rows.map((row, index) => {
          const button = make('button', 'vf-ally');
          button.type = 'button';
          button.dataset.ally = String(index);
          button.setAttribute('aria-label', `${row.name}${row.role ? ` · ${row.role}` : ''}`);
          const img = make('img');
          img.src = row.portrait || '';
          img.alt = '';
          img.width = 40;
          img.height = 40;
          const name = make('span', 'vf-ally-name', row.name);
          button.append(img, name);
          button.addEventListener('click', () => chooseAlly(index));
          buttons[index] = button;
          return button;
        }));
        buttons.length = rows.length;
        this.setSelected();
      },
      setSelected() {
        buttons.forEach((button, index) => {
          button.setAttribute('aria-pressed', String(index === selectedAlly));
        });
      },
    };
  }

  function talismanSummary() {
    const radios = [...(menu.querySelectorAll?.('input[name="talisman"]') ?? [])];
    const checked = radios.find(radio => radio.checked) ?? radios[0] ?? null;
    if (!checked) return '';
    const label = checked.parentElement?.querySelector?.('strong')?.textContent?.trim();
    return `Talisman: ${label || checked.value}`;
  }

  // --- Inventori ---------------------------------------------------------
  let inventory = null;

  function buildInventory() {
    if (!inventoryPage) return;
    const host = make('div', 'vf-page-panel vf-inventory-panel');
    host.dataset.vfPages = 'inventory';
    const list = make('ul', 'vf-item-list');
    const purse = make('p', 'vf-purse');
    const target = make('p', 'vf-tonic-target');
    const reason = make('p', 'vf-reason');
    reason.id = 'vf-reason';
    host.append(list, purse, target, reason);
    place(host, inventoryPage.querySelector?.('.shop-shelf') ?? null, inventoryPage);
    inventory = { host, list, purse, target, reason };
  }

  function paintInventory() {
    if (!inventory) return;
    const model = inventoryModel({
      supplies: callJson('get_supplies'),
      allies: callJson('get_party_status')?.allies ?? null,
      battle: call('is_battle') === true,
      price: tonicPrice,
      max: tonicMax,
      effect: effectText,
    });
    inventory.list.replaceChildren(...model.items.map(item => {
      const row = make('li', 'vf-item');
      const name = make('strong', '', item.name);
      const count = make('span', 'vf-item-count', `× ${item.count}`);
      const effect = make('small', '', item.effect);
      const price = make('span', 'vf-item-price', `${item.price} koin`);
      row.append(name, count, effect, price);
      return row;
    }));
    inventory.purse.textContent = model.known
      ? `Koin ${model.coins} · Tonik ${model.tonics}/${model.max}`
      : 'Koin dan tonik belum tersedia.';
    if (model.use.target >= 0) {
      inventory.target.textContent = `Penerima tonik: ${model.use.targetName} · HP ${model.use.hpBefore}/${model.use.hpMax} → ${model.use.hpAfter} (+${model.use.heal})`;
    } else if (!model.rosterKnown) {
      inventory.target.textContent = 'Penerima tonik: data regu belum tersedia.';
    } else {
      inventory.target.textContent = `Penerima tonik: tidak ada · ${model.use.reason || 'semua anggota ber-HP penuh.'}`;
    }
    if (model.use.note) inventory.target.textContent += ` ${model.use.note}`;
    inventory.reason.textContent = `Pakai: ${model.use.reason || 'siap'} · Beli: ${model.buy.reason || 'siap'}`;
    if (useButton) {
      useButton.title = model.use.reason;
      if (model.use.reason) useButton.setAttribute('aria-describedby', 'vf-reason');
    }
    if (buyButton) {
      buyButton.title = model.buy.reason;
      if (model.buy.reason) buyButton.setAttribute('aria-describedby', 'vf-reason');
    }
  }

  // --- Perlengkapan ------------------------------------------------------
  let gear = null;

  function equipmentSelect() {
    const group = equipmentPage?.querySelector?.('.equipment-options') ?? null;
    return group?.querySelector?.(`select[data-ally="${selectedAlly}"]`) ?? null;
  }

  function equipmentModel() {
    const state = callJson('get_equipment_ui') ?? {};
    const status = callJson('get_party_status') ?? {};
    const stats = Array.isArray(status.allies) ? status.allies[selectedAlly] ?? {} : {};
    return equipmentPreview({
      items: state.items ?? [],
      equipped: state.equipped ?? [],
      stats,
      ally: selectedAlly,
      candidate: gearCandidate,
    });
  }

  function buildGear() {
    if (!equipmentPage) return;
    const host = make('div', 'vf-page-panel vf-gear-panel');
    host.dataset.vfPages = 'gear';
    const selector = createSelector('Pilih anggota untuk perlengkapan');
    selectors.push(selector);

    const head = make('div', 'vf-panel-head');
    const art = make('img', 'vf-panel-art');
    art.alt = '';
    const copy = make('div', 'vf-panel-copy');
    const eyebrow = make('p', 'vf-eyebrow', 'Anggota aktif');
    const name = make('h4', 'vf-panel-name');
    const meta = make('p', 'vf-panel-meta');
    copy.append(eyebrow, name, meta);
    head.append(art, copy);

    const current = make('p', 'vf-gear-current');
    const label = make('p', 'vf-options-label', 'Pilih perlengkapan untuk pratinjau:');
    const options = make('div', 'vf-gear-options');
    const preview = make('p', 'vf-gear-preview');
    preview.setAttribute('role', 'status');
    const actions = make('div', 'vf-actions');
    const confirm = make('button', 'vf-confirm');
    confirm.type = 'button';
    const cancel = make('button', 'vf-cancel', 'Batal');
    cancel.type = 'button';
    actions.append(confirm, cancel);
    host.append(selector.element, head, current, label, options, preview, actions);
    place(host, equipmentPage.querySelector?.('.equipment-options') ?? null, equipmentPage);

    confirm.addEventListener('click', () => {
      const select = equipmentSelect();
      const model = equipmentModel();
      if (!select || !model.changed) return;
      select.value = String(gearCandidate);
      // Opsi bisa belum sinkron dengan mesin; jangan pernah menerapkan item lain.
      if (Number(select.value) !== gearCandidate) {
        refresh();
        return;
      }
      select.dispatchEvent(new Event('change', { bubbles: true }));
      gearCandidate = null;
      refresh(); // mesin bisa menolak; tampilkan keadaan sebenarnya
    });
    cancel.addEventListener('click', () => {
      gearCandidate = null;
      paintGear();
    });
    gear = { host, selector, art, name, meta, current, options, preview, confirm, cancel };
  }

  function paintGear() {
    if (!gear) return;
    const member = currentRoster[selectedAlly] ?? {};
    const model = equipmentModel();
    const select = equipmentSelect();
    const delta = value => (value ? ` (${value > 0 ? '+' : ''}${value})` : '');

    gear.selector.setSelected();
    gear.art.src = member.portrait || '';
    gear.art.alt = member.name ? `Potret ${member.name}` : '';
    gear.name.textContent = member.name || 'Anggota';
    const hp = member.hp !== null && member.maxHp !== null ? `HP ${member.hp}/${member.maxHp}` : '';
    gear.meta.textContent = [member.role, hp, talismanSummary()].filter(Boolean).join(' · ');

    gear.current.textContent = `Terpasang: ${model.item.name}`
      + (model.item.atk ? ` · +${model.item.atk} ATK` : '')
      + (model.item.def ? ` · +${model.item.def} DEF` : '');

    if (!model.options.length) {
      gear.options.replaceChildren(make('p', 'vf-empty', 'Perlengkapan belum tersedia.'));
      gear.preview.textContent = 'Statistik belum tersedia.';
    } else {
      gear.options.replaceChildren(...model.options.map(option => {
        const button = make('button', 'vf-option', `${option.name}`
          + (option.atk ? ` · +${option.atk} ATK` : '')
          + (option.def ? ` · +${option.def} DEF` : ''));
        button.type = 'button';
        button.dataset.item = String(option.index);
        button.setAttribute('aria-pressed', String(option.index === model.candidate));
        button.addEventListener('click', () => {
          gearCandidate = option.index;
          paintGear();
        });
        return button;
      }));
      const lead = model.changed ? `Pratinjau ${model.next.name}: ` : `Saat ini ${model.item.name}: `;
      gear.preview.textContent = `${lead}ATK ${model.now.atk} → ${model.preview.atk}${delta(model.delta.atk)}`
        + ` · DEF ${model.now.def} → ${model.preview.def}${delta(model.delta.def)}`;
    }

    gear.confirm.textContent = model.changed ? `Pasang ${model.next.name}` : 'Pasang';
    gear.confirm.disabled = !model.changed || !select || select.disabled === true;
    gear.confirm.title = !select || select.disabled ? 'Perlengkapan hanya bisa diatur saat bermain.' : '';
    gear.cancel.disabled = !model.changed;
  }

  // --- Skill & Job -------------------------------------------------------
  let jobs = null;

  function jobSelect() {
    const group = jobsPage?.querySelector?.('.job-options') ?? null;
    return group?.querySelector?.(`select[data-ally="${selectedAlly}"]`) ?? null;
  }

  function buildJobs() {
    if (!jobsPage) return;
    const host = make('div', 'vf-page-panel vf-jobs-panel');
    host.dataset.vfPages = 'jobs';
    const selector = createSelector('Pilih anggota untuk skill dan job');
    selectors.push(selector);

    const head = make('div', 'vf-panel-head');
    const art = make('img', 'vf-panel-art');
    art.alt = '';
    const copy = make('div', 'vf-panel-copy');
    const eyebrow = make('p', 'vf-eyebrow', 'Anggota aktif');
    const name = make('h4', 'vf-panel-name');
    const primary = make('p', 'vf-job-primary');
    const secondary = make('p', 'vf-job-secondary');
    const path = make('p', 'vf-job-path');
    copy.append(eyebrow, name, primary, secondary, path);
    head.append(art, copy);

    const label = make('p', 'vf-options-label', 'Job sekunder untuk pratinjau:');
    const options = make('div', 'vf-job-options');
    const actions = make('div', 'vf-actions');
    const confirm = make('button', 'vf-confirm');
    confirm.type = 'button';
    const cancel = make('button', 'vf-cancel', 'Batal');
    cancel.type = 'button';
    actions.append(confirm, cancel);

    const skillsLabel = make('p', 'vf-options-label', 'Daftar skill job terpasang:');
    const skills = make('ul', 'vf-skill-list');

    host.append(selector.element, head, label, options, actions, skillsLabel, skills);
    place(host, jobsPage.querySelector?.('.job-options') ?? null, jobsPage);

    confirm.addEventListener('click', () => {
      const select = jobSelect();
      if (!select || jobCandidate === undefined) return;
      select.value = String(jobCandidate);
      // Opsi bisa belum sinkron; batalkan alih-alih memasang job lain.
      if (Number(select.value) !== jobCandidate) {
        refresh();
        return;
      }
      select.dispatchEvent(new Event('change', { bubbles: true }));
      jobCandidate = undefined;
      refresh();
    });
    cancel.addEventListener('click', () => {
      jobCandidate = undefined;
      paintJobs();
    });
    jobs = { host, selector, art, name, primary, secondary, path, options, confirm, cancel, skills };
  }

  function paintJobs() {
    if (!jobs) return;
    const member = currentRoster[selectedAlly] ?? {};
    const jobUi = callJson('get_job_ui');
    const model = jobModel({
      jobUi,
      treeUi: callJson('get_skill_tree_ui'),
      ally: selectedAlly,
      pathActions,
    });
    const select = jobSelect();
    const progress = (label, jobName, entry) => (entry
      ? `${label}: ${jobName} · Lv ${integer(entry.level, 1)} · ${integer(entry.jp)}/${model.maxJp} JP`
      : `${label}: ${jobName || '—'}`);

    jobs.selector.setSelected();
    jobs.art.src = member.portrait || '';
    jobs.art.alt = member.name ? `Potret ${member.name}` : '';
    jobs.name.textContent = member.name || 'Anggota';
    jobs.primary.textContent = progress('Utama', model.primary, model.primaryProgress);
    jobs.secondary.textContent = model.secondary
      ? progress('Sekunder', model.secondary, model.secondaryProgress)
      : 'Sekunder: tidak ada';
    jobs.path.textContent = model.pathAction
      ? `Aksi jalur: ${model.pathAction.action} · tekan P di dekat NPC.`
      : 'Aksi jalur mengikuti job utama; tekan P di dekat NPC.';

    const options = model.secondaryOptions;
    const currentJob = options.find(option => option.current)?.index ?? NO_JOB;
    const candidate = jobCandidate === undefined ? currentJob : jobCandidate;
    if (!options.length) {
      jobs.options.replaceChildren(make('p', 'vf-empty', 'Job hanya bisa diatur saat bermain.'));
    } else {
      jobs.options.replaceChildren(...options.map(option => {
        const button = make('button', 'vf-option', option.name);
        button.type = 'button';
        button.dataset.job = String(option.index);
        button.disabled = option.disabled;
        button.title = option.reason;
        button.setAttribute('aria-pressed', String(option.index === candidate));
        button.addEventListener('click', () => {
          jobCandidate = option.index;
          paintJobs();
        });
        return button;
      }));
    }

    jobs.skills.replaceChildren(...(model.skills.length
      ? model.skills.map(skill => {
        const row = make('li', `vf-skill ${skill.learned ? 'is-learned' : skill.available ? 'is-available' : 'is-locked'}`);
        row.dataset.job = String(skill.job);
        row.dataset.index = String(skill.index);
        const name = make('strong', '', skill.name);
        const detail = make('small', '', `${skill.jobName} (${skill.role === 'primary' ? 'utama' : 'sekunder'}) · ${skill.reasonText}`);
        row.append(name, detail);
        return row;
      })
      : [make('li', 'vf-empty', 'Skill akan muncul setelah mesin siap.')]));

    const changed = candidate !== currentJob;
    jobs.confirm.textContent = changed
      ? `Pasang ${candidate === NO_JOB ? 'tanpa job sekunder' : options.find(option => option.index === candidate)?.name ?? ''}`
      : 'Pasang';
    jobs.confirm.disabled = !changed || !select || select.disabled === true;
    jobs.confirm.title = !select || select.disabled ? 'Job hanya bisa diatur saat bermain.' : '';
    jobs.cancel.disabled = !changed;
  }

  // --- siklus hidup ------------------------------------------------------
  buildInventory();
  buildGear();
  buildJobs();

  function refresh() {
    try {
      ensureRoster();
      paintInventory();
      paintGear();
      paintJobs();
    } catch {
      // Jangan sampai pengayaan merusak menu ekspedisi yang sudah bekerja.
    }
  }

  // Event dari kontrol asli (yang sudah diikat handler engine) memicu
  // pembaruan; tidak ada listener yang menduplikasi mutasi.
  menu.addEventListener?.('click', event => {
    if (event?.target?.closest?.('[data-menu-target]')) refresh();
  });
  menu.addEventListener?.('change', () => refresh());
  menu.addEventListener?.('toggle', () => refresh());
  menu.addEventListener?.('close', () => refresh());

  const controller = {
    refresh,
    selectAlly: chooseAlly,
    useStorage(nextStorage) {
      if (nextStorage && !storage) {
        storage = nextStorage;
        try {
          const saved = Number(storage.getItem?.(ALLY_KEY));
          if (Number.isInteger(saved) && saved >= 0 && saved < 4) chooseAlly(saved);
        } catch {
          // Abaikan penyimpanan yang diblokir.
        }
      }
    },
    get ally() {
      return selectedAlly;
    },
  };
  refresh();
  return controller;
}

export function bindVectorFlowPages(menu, options = {}) {
  if (!menu || typeof menu !== 'object') return placeholderController();
  const existing = boundMenus.get(menu);
  if (existing) {
    if (options.storage) existing.useStorage?.(options.storage);
    return existing;
  }
  const controller = createVectorFlowPages(menu, options);
  boundMenus.set(menu, controller);
  return controller;
}
