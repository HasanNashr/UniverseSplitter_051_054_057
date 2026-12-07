const TALISMAN_NAMES = ['Tanpa talisman', 'Pelita', 'Tameng', 'Kompas'];
const valid = value => typeof value === 'string' && /^[0-3]$/.test(value);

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
