import { bindVectorFlowPages } from './ui/vector-flow-pages.mjs';

export function bindSupplies(menu, getEngine, storage) {
  const field = id => menu.querySelector('#' + id);
  const buy = field('buy-tonic');
  const use = field('use-tonic');
  const chart = field('harbor-chart');
  const report = field('harbor-report');
  const message = field('supplies-message');
  const harborMessage = field('harbor-message');

  // Panel pengayaan Vector Flow (Inventori, Perlengkapan, Skill & Job) memakai
  // menu dan mesin yang sama. Idempoten: pemanggilan langsung dari index.html
  // tidak akan menggandakan panel atau ID.
  try {
    bindVectorFlowPages(menu, { getEngine, storage });
  } catch {
    // Menu inti tetap bekerja tanpa panel tambahan.
  }

  function refresh() {
    const state = JSON.parse(getEngine()?.get_supplies?.() ?? 'null');
    if (!state) return;
    field('supplies-count').textContent = `${state.coins} koin · ${state.tonics}/9 tonik`;
    const stock = field('tonic-stock');
    if (stock) stock.value = state.tonics;
    buy.hidden = !state.merchant;
    buy.disabled = state.coins < 5 || state.tonics >= 9;
    use.disabled = state.tonics === 0;
    const reason = field('buy-reason');
    if (reason) {
      reason.textContent = !state.merchant ? 'Temui Pedagang Titik untuk membeli.'
        : state.tonics >= 9 ? 'Persediaan tonik penuh (9).'
        : state.coins < 5 ? `Koin kurang: butuh 5, punya ${state.coins}.`
        : '';
    }
    chart.hidden = !state.captain || state.chart;
    report.hidden = !state.captain || !state.cleared || state.reported;
    field('harbor-progress').textContent = state.reported ? 'Selesai. Kapten membayar 30 koin.'
      : state.cleared ? 'Arus Penjaga sudah dikalahkan. Lapor ke Kapten Perahu.'
      : state.chart ? 'Peta arus cocok. Hadapi Arus Penjaga di ujung dermaga.'
      : 'Dekati Kapten Perahu di Pelabuhan Titik, lalu buka Jurnal.';
  }

  buy.addEventListener('click', () => {
    message.textContent = getEngine()?.buy_tonic() ? 'Tonik ditambahkan.' : 'Pembelian gagal.';
    refresh();
  });
  use.addEventListener('click', () => {
    message.textContent = getEngine()?.use_tonic() ? 'Tonik memulihkan anggota yang paling terluka.' : 'Tidak ada anggota yang membutuhkan tonik.';
    refresh();
  });
  chart.addEventListener('submit', event => {
    event.preventDefault();
    const answer = field('harbor-answer').valueAsNumber;
    if (!Number.isInteger(answer) || Math.abs(answer) > 2147483647) return;
    harborMessage.textContent = getEngine()?.solve_harbor_chart(answer)
      ? 'Peta arus cocok.' : 'Hitung 3 × 2 + (−1 × 4), lalu coba lagi.';
    refresh();
  });
  report.addEventListener('click', () => {
    if (getEngine()?.report_harbor_quest()) harborMessage.textContent = 'Hadiah 30 koin diterima.';
    refresh();
  });
  menu.addEventListener('close', () => {
    message.textContent = '';
    harborMessage.textContent = '';
  });
  return refresh;
}
