// Navigasi menu terpusat untuk UI game: satu daftar, satu fokus, satu aksi.

// Indeks berikutnya dalam daftar melingkar; aman untuk daftar kosong.
export function rovingIndex(index, length, key) {
  if (!length) return -1;
  if (key === 'Home') return 0;
  if (key === 'End') return length - 1;
  const forward = key === 'ArrowDown' || key === 'ArrowRight';
  const backward = key === 'ArrowUp' || key === 'ArrowLeft';
  if (!forward && !backward) return index;
  // Belum ada fokus: panah maju mulai dari awal, panah mundur dari akhir.
  if (index < 0) return forward ? 0 : length - 1;
  return (index + (forward ? 1 : -1) + length) % length;
}

const NAV_KEYS = new Set(['ArrowDown', 'ArrowUp', 'ArrowLeft', 'ArrowRight', 'Home', 'End']);

/**
 * Pasang navigasi panah pada satu wadah daftar (mis. nav menu atau daftar skill).
 * Hanya tombol yang terlihat dan tidak disabled yang ikut serta. Enter/Spasi
 * dibiarkan ke perilaku native tombol supaya satu input tetap satu aksi.
 */
export function bindMenuNav(container, { doc = globalThis.document } = {}) {
  if (!container) return () => {};
  const items = () => [...container.querySelectorAll('button:not(:disabled), [href]')]
    .filter(el => el.getClientRects().length > 0);
  const onKey = event => {
    if (!NAV_KEYS.has(event.key)) return;
    const list = items();
    if (!list.length) return;
    event.preventDefault();
    const index = list.indexOf(doc.activeElement);
    const next = list[rovingIndex(index, list.length, event.key)];
    next?.focus();
  };
  container.addEventListener('keydown', onKey);
  return () => container.removeEventListener('keydown', onKey);
}
