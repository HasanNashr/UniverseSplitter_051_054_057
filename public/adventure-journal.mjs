const routes = [[1], [0, 2], [1, 3, 6], [2, 4], [3, 5], [4], [2, 7], [6]];

export function renderWorldRoutes(list, entries, current) {
  const known = new Map(entries.map(({ map, name }) => [map, name]));
  const doc = list.ownerDocument;
  list.replaceChildren(...routes.map((neighbors, id) => {
    const row = doc.createElement('li');
    const name = doc.createElement('strong');
    const links = doc.createElement('span');
    row.dataset.region = id;
    name.textContent = known.get(id) ?? '?';
    if (!known.has(id)) {
      row.dataset.unknown = '';
      row.setAttribute('aria-label', 'Wilayah belum dijelajahi');
      row.title = 'Wilayah belum dijelajahi';
    } else {
      const destinations = neighbors.map(next => known.get(next) ?? 'wilayah belum dijelajahi');
      links.className = 'sr-only';
      links.textContent = ` Terhubung ke ${destinations.join(', ')}.`;
    }
    if (id === current) row.setAttribute('aria-current', 'location');
    row.append(name, links);
    return row;
  }));
}

export function createBestiary(list, storage, profile) {
  const key = `vector-valley:bestiary:v1:${profile}`;
  const foes = new Map();
  try {
    const saved = JSON.parse(storage?.getItem(key) ?? '[]');
    for (const [name, hp, revealed] of saved) {
      if (typeof name === 'string' && Number.isInteger(hp) && Number.isInteger(revealed)) {
        foes.set(name, [hp, revealed]);
      }
    }
  } catch {
    // A new journal is available when loading is unavailable.
  }

  function render() {
    const doc = list.ownerDocument;
    const rows = Array.from(foes, ([name, [hp, revealed]]) => {
      const row = doc.createElement('li');
      const heading = doc.createElement('strong');
      heading.textContent = name;
      const weak = [revealed & 1 && 'Serang', revealed & 2 && 'Berat'].filter(Boolean);
      row.append(heading, ` · ${hp} HP · Kelemahan: ${weak.join(', ') || 'belum terungkap'}`);
      return row;
    });
    if (!rows.length) {
      const empty = doc.createElement('li');
      empty.textContent = 'Lawan yang ditemui akan tercatat di sini.';
      rows.push(empty);
    }
    list.replaceChildren(...rows);
  }

  render();
  return state => {
    if (!state?.foe) return;
    const old = foes.get(state.foe);
    const hp = Math.max(old?.[0] ?? 0, state.max_hp);
    const revealed = (old?.[1] ?? 0) | state.revealed;
    if (old?.[0] === hp && old[1] === revealed) return;
    foes.set(state.foe, [hp, revealed]);
    try {
      storage?.setItem(key, JSON.stringify(Array.from(foes, ([name, data]) => [name, ...data])));
    } catch {
      // Discoveries remain visible during this session.
    }
    render();
  };
}
