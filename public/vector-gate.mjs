// Jurnal · teka-teki Gerbang Vektor Menara.
// Mesin WASM tetap yang memutuskan jawaban; modul ini hanya menyajikan
// keadaan JSON terstruktur dan meneruskan resultan yang diketik pemain.

export function formatTerms(terms) {
  if (!Array.isArray(terms)) return '';
  return terms
    .filter(term => Array.isArray(term)
      && term.length === 2
      && term.every(value => Number.isFinite(value)))
    .map(([x, y]) => `(${x}, ${y})`)
    .join(' + ');
}

export function bindVectorGate(menu, getEngine) {
  const field = id => menu.querySelector('#' + id);
  const form = field('vector-gate');
  const xInput = field('vector-x');
  const yInput = field('vector-y');
  const terms = field('vector-terms');
  const progress = field('vector-gate-progress');
  const message = field('vector-message');

  function refresh() {
    let state = null;
    try {
      state = JSON.parse(getEngine()?.get_vector_gate?.() ?? 'null');
    } catch {
      state = null;
    }
    if (!state) return;
    terms.textContent = formatTerms(state.terms);
    form.hidden = !state.near || state.solved;
    progress.textContent = state.solved
      ? 'Gerbang vektor Menara Prisma sudah terbuka.'
      : state.near
        ? 'Jumlahkan arus di papan, lalu isi resultannya.'
        : 'Baca papan juru ukur di Menara Prisma, lalu buka Jurnal di dekatnya.';
  }

  form.addEventListener('submit', event => {
    event.preventDefault();
    const x = xInput.valueAsNumber;
    const y = yInput.valueAsNumber;
    if (!Number.isInteger(x) || !Number.isInteger(y)) return;
    message.textContent = getEngine()?.solve_vector_gate(x, y)
      ? 'Gerbang vektor terbuka.'
      : 'Resultan belum cocok. Jumlahkan ulang ketiga arus.';
    refresh();
  });

  menu.addEventListener('close', () => {
    message.textContent = '';
  });

  return refresh;
}
