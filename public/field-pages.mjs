export function bindFieldPages(buttons, sections, viewport) {
  function show(name) {
    for (const section of sections) section.hidden = section.dataset.menuPage !== name;
    if (viewport) viewport.scrollTop = 0;
    for (const button of buttons) button.setAttribute('aria-pressed', String(button.dataset.menuTarget === name));
  }
  for (const button of buttons) button.addEventListener('click', () => show(button.dataset.menuTarget));
  show('journal');
}

// Gameplay selalu satu viewport; pilihan tampilan hanya mengurangi HUD.
export function bindOneScreen(button, shell) {
  button.addEventListener('click', () => {
    const on = shell.classList.toggle('minimal-hud');
    button.setAttribute('aria-pressed', String(on));
  });
}

// Menu judul: hanya satu halaman (login, panduan, kredit) terlihat pada satu waktu.
export function bindTitleMenu(buttons, pages) {
  function show(name) {
    if (name === 'back') name = '';
    for (const page of pages) page.hidden = page.dataset.titlePage !== name;
    for (const button of buttons) {
      // Dua tombol berbagi target "login" (Lanjutkan / Game Baru); jangan
      // tampilkan keduanya aktif sekaligus. Halaman login tidak perlu
      // penanda pilihan permanen.
      const on = button.dataset.titleTarget === name && name !== 'login';
      button.setAttribute('aria-pressed', String(on));
    }
  }
  for (const button of buttons) button.addEventListener('click', () => show(button.dataset.titleTarget));
  return show;
}

// Tombol layar penuh mengikuti API browser; disembunyikan bila tidak didukung (misalnya iOS Safari lama).
export function bindFullscreen(button, doc = document) {
  const root = doc.documentElement;
  const label = button.querySelector?.('[data-fullscreen-label]');
  const supported = typeof root.requestFullscreen === 'function';
  button.hidden = !supported;
  const sync = () => {
    const on = Boolean(doc.fullscreenElement);
    button.setAttribute('aria-pressed', String(on));
    if (label) label.textContent = on ? 'Keluar layar penuh' : 'Layar penuh';
  };
  function toggle() {
    if (!supported) return;
    if (doc.fullscreenElement) doc.exitFullscreen?.();
    else root.requestFullscreen().catch(() => {});
  }
  button.addEventListener('click', toggle);
  doc.addEventListener('fullscreenchange', sync);
  sync();
  return toggle;
}
