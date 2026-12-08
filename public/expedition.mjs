const TALISMAN_NAMES = ['Tanpa talisman', 'Pelita', 'Tameng', 'Kompas'];
const valid = value => typeof value === 'string' && /^[0-3]$/.test(value);

const JOBS_STORAGE = userId => `vector-valley:jobs:v1:${userId}`;

/// Job sekunder per anggota, disimpan per akun di peramban.
export function bindJobs(selects, status, storage) {
  let engine = null;
  let userId = null;
  let bases = [];

  const save = () => {
    try {
      storage?.setItem(JOBS_STORAGE(userId), selects.map(select => select.value).join(','));
    } catch {
      // Pilihan tetap berlaku selama sesi ini.
    }
  };

  for (const select of selects) {
    select.addEventListener('change', () => {
      const ally = Number(select.dataset.ally);
      const job = Number(select.value);
      if (!engine) {
        status.textContent = 'Job hanya bisa diatur saat bermain.';
        return;
      }
      if (job === 255) {
        if (!engine.clear_secondary_job(ally)) {
          status.textContent = 'Job tidak dapat diganti sekarang.';
          return;
        }
      } else if (!engine.set_secondary_job(ally, job)) {
        status.textContent = 'Job tidak dapat diganti sekarang.';
        return;
      }
      status.textContent = `${select.dataset.name}: ${job === 255 ? 'tanpa job sekunder' : select.options[select.selectedIndex].textContent}`;
      save();
    });
  }

  return (nextEngine, nextUserId) => {
    engine = nextEngine;
    userId = nextUserId;
    bases = [];
    let saved = [];
    if (engine) {
      try {
        bases = JSON.parse(engine.get_job_ui()).allies.map(ally => ally.base);
      } catch {
        bases = [];
      }
      try {
        saved = (storage?.getItem(JOBS_STORAGE(userId)) ?? '').split(',');
      } catch {
        saved = [];
      }
    }
    for (const select of selects) {
      const ally = Number(select.dataset.ally);
      for (const option of select.options) option.disabled = option.textContent === bases[ally];
      const raw = saved[ally];
      const wanted = raw === undefined || raw === '' ? NaN : Number(raw);
      select.value = engine && Number.isInteger(wanted) && wanted !== 255 && engine.set_secondary_job(ally, wanted)
        ? String(wanted)
        : '255';
      select.disabled = !engine;
    }
    status.textContent = engine ? '' : 'Job hanya bisa diatur saat bermain.';
  };
}

export function bindEquipment(selects, status, storage) {
  let engine, key, items = [], equipped = [];

  for (const select of selects) {
    const ally = Number(select.dataset.ally);
    select.addEventListener('change', () => {
      const item = Number(select.value);
      if (!select.value || !items[item] || engine?.set_equipment(ally, item) !== true) {
        select.value = String(equipped[ally] ?? 0);
        status.textContent = 'Perlengkapan tidak dapat diganti sekarang.';
        return;
      }
      equipped[ally] = item;
      status.textContent = `${select.dataset.name}: ${items[item].name}.`;
      try {
        if (!storage) throw new Error('Penyimpanan tidak tersedia');
        storage.setItem(key, JSON.stringify(equipped));
      } catch {
        status.textContent += ' Pilihan berlaku untuk sesi ini saja.';
      }
    });
  }

  return (nextEngine, userId) => {
    engine = nextEngine;
    key = `vector-valley:equipment:v1:${userId}`;
    const state = JSON.parse(engine?.get_equipment_ui?.() ?? 'null');
    items = state?.items ?? [];
    equipped = state?.equipped ?? [];
    let saved;
    try {
      if (state) saved = JSON.parse(storage?.getItem(key) ?? 'null');
    } catch {
      // Data rusak atau penyimpanan diblokir: pakai pilihan awal.
    }
    for (const select of selects) {
      const ally = Number(select.dataset.ally);
      if (state) {
        const item = Array.isArray(saved) && Number.isInteger(saved[ally]) && items[saved[ally]] ? saved[ally] : 0;
        if (engine.set_equipment(ally, item)) equipped[ally] = item;
      }
      const options = items.length ? items : [{ name: 'Tanpa perlengkapan' }];
      let stats = { atk: 0, def: 0 };
      try {
        stats = JSON.parse(engine.get_party_status()).allies[ally] ?? stats;
      } catch {
        // Tanpa data statistik, label tetap menampilkan bonus dasar.
      }
      const worn = items[equipped[ally]] ?? { atk: 0, def: 0 };
      select.replaceChildren(...options.map((item, index) => {
        const option = select.ownerDocument.createElement('option');
        option.value = String(index);
        const bonus = item.atk ? ` · +${item.atk} ATK` : item.def ? ` · +${item.def} DEF` : '';
        const preview = item.atk
          ? ` (ATK ${stats.atk} → ${stats.atk - (worn.atk ?? 0) + item.atk})`
          : item.def ? ` (DEF ${stats.def} → ${stats.def - (worn.def ?? 0) + item.def})` : '';
        option.textContent = `${item.name}${bonus}${preview}`;
        return option;
      }));
      select.value = String(equipped[ally] ?? 0);
      select.disabled = !state;
    }
    status.textContent = engine && !state ? 'Perlengkapan belum tersedia.' : '';
  };
}

export function restoreJobProgress(engine, storage, userId) {
  if (typeof engine.restore_job_progress !== 'function' || typeof engine.get_job_progress !== 'function') return () => {};
  const key = `vector-valley:job-progress:v1:${userId}`;
  let saved = '';
  try {
    saved = storage?.getItem(key) ?? '';
  } catch {
    // JP tetap berfungsi tanpa penyimpanan peramban.
  }
  if (!engine.restore_job_progress(saved)) engine.restore_job_progress('');
  let last = engine.get_job_progress();
  return () => {
    const progress = engine.get_job_progress();
    if (progress === last) return;
    last = progress;
    try {
      storage?.setItem(key, progress);
    } catch {
      // JP tetap berlaku selama sesi ini.
    }
  };
}

export function renderJobProgress(list, engine) {
  const { allies = [], max_jp } = JSON.parse(engine?.get_job_ui?.() ?? '{}');
  const doc = list.ownerDocument;
  const level = (name, progress) => `${name} · Lv ${progress.level} · ${progress.jp}/${max_jp} JP`;
  list.replaceChildren(...allies.filter(ally => ally.primary_progress).map(ally => {
    const item = doc.createElement('li');
    const name = doc.createElement('strong');
    name.textContent = ally.name;
    item.append(name);
    const addJob = (role, job, progress) => {
      const detail = doc.createElement('small');
      detail.textContent = `${role}: ${level(job, progress)}`;
      item.append(detail);
    };
    addJob('Utama', ally.base, ally.primary_progress);
    if (ally.secondary_progress) addJob('Sekunder', ally.secondary, ally.secondary_progress);
    return item;
  }));
}

// Baris pohon skill dari JSON terstruktur WASM: satu baris per skill per job
// yang terpasang. Rust tetap pemilik aturan biaya, prasyarat, dan ketersediaan.
export function jobTreeRows(engine) {
  let data;
  try {
    data = JSON.parse(engine?.get_skill_tree_ui?.() ?? '{}');
  } catch {
    return [];
  }
  if (!Array.isArray(data.allies)) return [];
  const rows = [];
  for (const ally of data.allies) {
    for (const job of ally.jobs ?? []) {
      for (const skill of job.skills ?? []) {
        rows.push({
          ally: ally.ally,
          allyName: ally.name,
          job: job.job,
          jobName: job.name,
          role: job.role,
          availableJp: job.available_jp,
          index: skill.index,
          name: skill.name,
          cost: skill.cost,
          requires: skill.requires,
          learned: skill.learned,
          available: skill.available,
          reason: skill.reason,
        });
      }
    }
  }
  return rows;
}

function treeReason(row) {
  if (row.learned) return 'Sudah dipelajari';
  if (row.reason === 'requires') return `Butuh ${row.requires}`;
  if (row.reason === 'jp') return `JP kurang · butuh ${row.cost} JP`;
  return `${row.cost} JP`;
}

export function learnJobSkill(engine, ally, job, index) {
  if (typeof engine?.learn_job_skill !== 'function') {
    return { ok: false, message: 'Pohon skill belum tersedia.' };
  }
  if (engine.learn_job_skill(ally, job, index) !== true) {
    return { ok: false, message: 'Skill belum bisa dipelajari.' };
  }
  return { ok: true, message: 'Skill dipelajari.' };
}

// Daftar tombol pohon skill; tombol asli sehingga bisa diakses papan ketik.
export function renderJobTree(list, engine, status, onChange) {
  const doc = list.ownerDocument;
  list.replaceChildren(...jobTreeRows(engine).map(row => {
    const item = doc.createElement('li');
    const name = doc.createElement('strong');
    name.textContent = `${row.allyName} · ${row.name}`;
    const detail = doc.createElement('small');
    detail.textContent = `${row.jobName} (${row.role === 'primary' ? 'utama' : 'sekunder'}) · ${treeReason(row)}`;
    const button = doc.createElement('button');
    button.type = 'button';
    button.textContent = row.learned ? 'Dipelajari' : `Pelajari · ${row.cost} JP`;
    button.disabled = !row.available;
    button.setAttribute('aria-label', `Pelajari ${row.name} untuk ${row.allyName} dari job ${row.jobName}`);
    button.addEventListener('click', () => {
      const result = learnJobSkill(engine, row.ally, row.job, row.index);
      if (status) status.textContent = result.message;
      if (result.ok) onChange?.();
      renderJobTree(list, engine, status, onChange);
    });
    item.append(name, detail, button);
    return item;
  }));
}

// Baris status regu untuk menu jeda bergaya JRPG klasik: nama, level, HP, JP.
export function menuPartyRows(engine) {
  let allies;
  try {
    allies = JSON.parse(engine?.get_job_ui?.() ?? '{}').allies;
  } catch {
    allies = undefined;
  }
  if (!Array.isArray(allies)) return [];
  return allies.map(ally => ({
    name: ally.name,
    level: ally.primary_progress?.level ?? 1,
    jp: ally.primary_progress?.jp ?? 0,
    hp: engine.get_ally_hp?.(ally.ally) ?? 0,
    maxHp: engine.get_ally_max_hp?.(ally.ally) ?? 0,
  }));
}

export function renderMenuParty(list, engine) {
  const doc = list.ownerDocument;
  list.replaceChildren(...menuPartyRows(engine).map(row => {
    const item = doc.createElement('li');
    const name = doc.createElement('strong');
    name.textContent = row.name;
    const hp = doc.createElement('meter');
    hp.max = Math.max(1, row.maxHp);
    hp.value = Math.min(row.hp, row.maxHp);
    hp.setAttribute('aria-label', `HP ${row.name}`);
    const stats = doc.createElement('small');
    stats.textContent = `Lv ${row.level} · HP ${row.hp}/${row.maxHp} · JP ${row.jp}`;
    item.append(name, hp, stats);
    return item;
  }));
}

export function restoreStoryProgress(engine, storage, userId) {
  if (typeof engine.set_story_flags !== 'function' || typeof engine.get_story_flags !== 'function') return () => {};
  const key = `vector-valley:story:v1:${userId}`;
  let lastFlags = 0;
  try {
    const value = storage?.getItem(key);
    if (typeof value === 'string' && /^(0|[1-9]\d{0,2})$/.test(value) && Number(value) <= 255) lastFlags = Number(value);
  } catch {
    // A blocked browser store must not prevent the engine from starting.
  }
  engine.set_story_flags(lastFlags);
  function sync() {
    const flags = engine.get_story_flags();
    if (flags === lastFlags) return;
    lastFlags = flags;
    try {
      storage?.setItem(key, String(flags));
    } catch {
      // The engine retains the chapter progress for this session.
    }
  }
  sync(); // The engine may infer story flags when opening an older save on a chapter map.
  return sync;
}

export function bindChapterNote(...labels) {
  let last;
  return engine => {
    const text = engine?.get_quest_text?.() ?? '';
    if (text === last) return;
    last = text;
    for (const label of labels) label.textContent = text;
  };
}

export function bindSideQuest(label) {
  let last;
  return engine => {
    const raw = engine?.get_side_quest_ui?.();
    if (typeof raw !== 'string') return;
    let quest;
    try {
      quest = JSON.parse(raw);
    } catch {
      return;
    }
    const text = quest ? `${quest.title} · ${quest.objective}` : '';
    if (text === last) return;
    last = text;
    label.textContent = text;
  };
}

export function bindTalisman(options, status, storage) {
  let engine = null;
  let key;
  let equipped = 0;
  let available = false;
  let saved = false;

  function render(message) {
    for (const option of options) {
      option.checked = Number(option.value) === equipped;
      option.disabled = !available;
    }
    status.textContent = message ?? `${equipped ? `Terpasang: ${TALISMAN_NAMES[equipped]}.` : 'Tidak ada talisman terpasang.'}${saved ? '' : ' Pilihan tidak disimpan di peramban.'}`;
  }

  for (const option of options) {
    option.addEventListener('change', () => {
      if (!option.checked) return;
      const value = option.value;
      if (!available || !valid(value) || engine.set_talisman(Number(value)) !== true) {
        render('Talisman tidak dapat diganti sekarang.');
        return;
      }
      equipped = Number(value);
      try {
        storage?.setItem(key, value);
        saved = Boolean(storage);
      } catch {
        saved = false;
      }
      render();
    });
  }

  return (nextEngine, userId) => {
    engine = nextEngine;
    key = `vector-valley:talisman:v1:${userId}`;
    equipped = 0;
    available = false;
    saved = Boolean(storage);
    if (!engine) {
      render('');
      return;
    }
    try {
      const value = storage?.getItem(key);
      if (valid(value)) equipped = Number(value);
    } catch {
      saved = false;
    }
    available = engine.set_talisman?.(equipped) === true;
    if (!available) equipped = 0;
    render(available ? undefined : 'Talisman belum tersedia.');
  };
}

// Halaman Status: statistik efektif per anggota, sudah termasuk perlengkapan.
export function partyStatusRows(engine) {
  let allies;
  try {
    allies = JSON.parse(engine?.get_party_status?.() ?? '{}').allies;
  } catch {
    allies = undefined;
  }
  if (!Array.isArray(allies)) return [];
  return allies.map(ally => ({
    name: ally.name,
    role: ally.role,
    hp: `${ally.hp}/${ally.max_hp}`,
    atk: ally.atk,
    def: ally.def,
    speed: ally.speed,
    equipment: ally.equipment,
  }));
}

export function renderPartyStatus(list, engine) {
  const doc = list.ownerDocument;
  list.replaceChildren(...partyStatusRows(engine).map(row => {
    const item = doc.createElement('li');
    const name = doc.createElement('strong');
    name.textContent = `${row.name} · ${row.role}`;
    const stats = doc.createElement('small');
    stats.textContent = `HP ${row.hp} · ATK ${row.atk} · DEF ${row.def} · SPD ${row.speed}`;
    const gear = doc.createElement('small');
    gear.textContent = `Perlengkapan: ${row.equipment}`;
    item.append(name, stats, gear);
    return item;
  }));
}
