// Scene menu ekspedisi "Vector Flow".
// Membungkus dialog #field-menu yang sudah ada menjadi satu scene penuh
// (header, rail navigasi, hub, panel halaman, footer) tanpa menggandakan ID
// atau form yang sudah diikat handler engine.
//
// Motion memakai Web Animations (bisa dibatalkan) dan hanya menganimasikan
// properti visual; state DOM berubah seketika sehingga input tetap responsif
// selama transisi. Cue audio tidak diputar di sini: listener luar menerima
// CustomEvent 'vf-cue' dengan detail 'open' | 'select' | 'back' | 'confirm'.

const LAST_PAGE_KEY = 'vector-valley:menu-last-page:v1';
const MOTION = { open: 220, page: 140, portrait: 120, close: 180, reduced: 80 };
const EASE_CRYSTAL = 'cubic-bezier(.2, .9, .2, 1)';
const EASE_IN = 'cubic-bezier(.5, 0, .8, .4)';

export function bindVectorFlowMenu(menu, {
  nav, pages, party, chapterText, regionText, slotSelect, suppliesCount, onRequestClose,
}) {
  const sections = [...pages.querySelectorAll('[data-menu-page]')];
  const buttons = [...nav.querySelectorAll('[data-menu-target]')];

  // --- kerangka scene -------------------------------------------------
  const header = document.createElement('header');
  header.className = 'vf-header';
  header.innerHTML = `
    <p class="vf-brand"><span class="vf-mark" aria-hidden="true">◆</span>
      <span>Vector Valley <small>Vector Flow</small></span></p>
    <div class="vf-meta" aria-label="Status ekspedisi">
      <span id="vf-location"></span>
      <span id="vf-slot"></span>
      <span id="vf-coins"></span>
    </div>`;

  const body = document.createElement('div');
  body.className = 'vf-body';
  const rail = document.createElement('div');
  rail.className = 'vf-rail';
  const main = document.createElement('div');
  main.className = 'vf-main';
  const hub = document.createElement('section');
  hub.className = 'vf-hub';
  hub.setAttribute('aria-labelledby', 'vf-hub-title');
  hub.innerHTML = `
    <div class="vf-hub-art" aria-hidden="true"><img id="vf-portrait" alt="" /></div>
    <div class="vf-hub-copy">
      <p class="vf-eyebrow">Catatan ekspedisi</p>
      <h3 id="vf-hub-title" tabindex="-1">Hub ekspedisi</h3>
      <p id="vf-objective" class="vf-objective" role="status"></p>
      <div id="vf-roster" class="vf-roster" aria-label="Status regu"></div>
    </div>`;

  const footer = document.createElement('footer');
  footer.className = 'vf-footer';
  footer.innerHTML = `
    <button type="button" class="vf-back" hidden>‹ Kembali ke hub</button>
    <p class="vf-hints"><kbd>↑↓</kbd> navigasi · <kbd>Enter</kbd> buka · <kbd>Esc</kbd> kembali</p>`;

  // Susun ulang memakai node yang sama (tanpa duplikasi ID).
  const layout = nav.closest('.ff-layout');
  const head = menu.querySelector('.field-menu-head');
  const closeForm = head?.querySelector('form') ?? null;
  if (head) head.classList.add('vf-sr-only');
  if (closeForm) header.append(closeForm);
  menu.insertBefore(header, layout);
  menu.insertBefore(body, layout);
  rail.append(nav);
  body.append(rail, main);
  party.remove();
  hub.querySelector('#vf-roster').append(party);
  main.append(hub, pages);
  menu.append(footer);
  menu.classList.add('vf-menu');

  const sheen = menu.querySelector('.vf-sheen') ?? document.createElement('div');
  if (!sheen.isConnected) {
    sheen.className = 'vf-sheen';
    sheen.setAttribute('aria-hidden', 'true');
    menu.append(sheen);
  }

  // --- state ----------------------------------------------------------
  let current = null;
  let selectedMember = 0;
  let portraitToken = 0;
  let portraitAnimToken = 0;
  let portraitAnims = [];
  let manifest = [];
  const back = footer.querySelector('.vf-back');
  const portrait = hub.querySelector('#vf-portrait');
  const manifestUrl = new URL('./vector-flow/manifest.json', import.meta.url);
  const assetCache = new Map();

  let ghost = hub.querySelector('.vf-portrait-ghost');
  if (!ghost) {
    ghost = document.createElement('img');
    ghost.className = 'vf-portrait-ghost';
    ghost.alt = '';
    ghost.hidden = true;
    portrait.after(ghost);
  }

  const remember = (name) => {
    try {
      if (name) sessionStorage.setItem(LAST_PAGE_KEY, name);
      else sessionStorage.removeItem(LAST_PAGE_KEY);
    } catch { /* sesi ini tetap berjalan */ }
  };

  const rememberPage = () => {
    try { return sessionStorage.getItem(LAST_PAGE_KEY) || ''; } catch { return ''; }
  };

  // --- preferensi gerak ----------------------------------------------
  const motionQuery = typeof matchMedia === 'function' ? matchMedia('(prefers-reduced-motion: reduce)') : null;
  const reducedMotion = () => Boolean(motionQuery?.matches);
  const durationFor = (ms) => (reducedMotion() ? Math.min(ms, MOTION.reduced) : ms);
  const running = new Set();

  function play(el, frames, options) {
    if (!el || typeof el.animate !== 'function') return null;
    let anim;
    try { anim = el.animate(frames, options); } catch { return null; }
    // Animasi yang sudah selesai tetap disimpan sampai cancelMotion(): animasi
    // dengan fill 'forwards' masih membekukan properti visual setelah selesai.
    running.add(anim);
    return anim;
  }

  function cancelMotion() {
    for (const anim of running) { try { anim.cancel(); } catch { /* sudah selesai */ } }
    running.clear();
  }

  function cue(name) {
    try {
      menu.dispatchEvent(new CustomEvent('vf-cue', { detail: name }));
    } catch { /* lingkungan tanpa CustomEvent: cue dilewati */ }
  }

  // --- buka / tutup ---------------------------------------------------
  function playOpen() {
    cue('open');
    cancelMotion();
    settlePortraitMotion();
    if (reducedMotion()) {
      play(menu, [{ opacity: 0 }, { opacity: 1 }], { duration: durationFor(MOTION.open), easing: 'ease-out' });
      return;
    }
    play(menu, [
      { clipPath: 'polygon(0 0, 0 0, 0 100%, 0 100%)', opacity: .55 },
      { clipPath: 'polygon(0 0, 100% 0, 100% 100%, 0 100%)', opacity: 1 },
    ], { duration: MOTION.open, easing: EASE_CRYSTAL });
    play(sheen, [
      { opacity: 0, transform: 'translateX(-70%)' },
      { opacity: .85, offset: .35 },
      { opacity: 0, transform: 'translateX(70%)' },
    ], { duration: MOTION.open, easing: 'ease-out' });
    [header, body, footer].forEach((part, index) => {
      play(part, [
        { opacity: 0, transform: 'translateY(10px)' },
        { opacity: 1, transform: 'translateY(0)' },
      ], { duration: MOTION.open, delay: index * 26, easing: EASE_CRYSTAL });
    });
  }

  let closing = false;
  let closeToken = 0;

  function finishClose() {
    closing = false;
    closeToken += 1;
    if (menu.open) nativeClose();
    cancelMotion();
    settlePortraitMotion();
  }

  function requestClose() {
    if (!menu.open) return;
    if (closing) { finishClose(); return; }
    cue('back');
    const token = ++closeToken;
    closing = true;
    if (reducedMotion()) {
      const anim = play(menu, [{ opacity: 1 }, { opacity: 0 }], {
        duration: durationFor(MOTION.close), easing: 'ease-in', fill: 'forwards',
      });
      const done = anim?.finished ?? Promise.resolve();
      done.catch(() => {}).then(() => { if (token === closeToken) finishClose(); });
      return;
    }
    const anim = play(menu, [
      { clipPath: 'polygon(0 0, 100% 0, 100% 100%, 0 100%)', opacity: 1 },
      { clipPath: 'polygon(100% 0, 100% 0, 100% 100%, 100% 100%)', opacity: .3 },
    ], { duration: MOTION.close, easing: EASE_IN, fill: 'forwards' });
    [footer, body, header].forEach((part, index) => {
      play(part, [{ opacity: 1 }, { opacity: 0 }], {
        duration: Math.max(60, MOTION.close - 60), delay: index * 12, easing: EASE_IN, fill: 'forwards',
      });
    });
    const done = anim?.finished ?? Promise.resolve();
    done.catch(() => {}).then(() => { if (token === closeToken) finishClose(); });
  }

  function cancelClose() {
    if (!closing) return;
    closing = false;
    closeToken += 1;
    cancelMotion();
  }

  const CLOSE_KEY = Symbol.for('vector-flow.menu.close');
  const nativeClose = menu[CLOSE_KEY] ?? menu.close.bind(menu);
  if (!menu[CLOSE_KEY]) {
    menu[CLOSE_KEY] = nativeClose;
    menu.close = () => requestClose();
  }

  // --- halaman --------------------------------------------------------
  function animatePage(el, direction) {
    if (!el) return;
    if (typeof el.getAnimations === 'function') {
      for (const anim of el.getAnimations()) { try { anim.cancel(); } catch { /* abaikan */ } }
    }
    const distance = reducedMotion() ? 0 : 16 * direction;
    play(el, [
      { opacity: 0, transform: `translateX(${distance}px)` },
      { opacity: 1, transform: 'translateX(0)' },
    ], { duration: durationFor(MOTION.page), easing: EASE_CRYSTAL });
  }

  function setMode(name, { focus = true, remember: keep = true, cue: useCue = false, motion = false, direction } = {}) {
    const previous = current;
    current = sections.some(section => section.dataset.menuPage === name) ? name : null;
    const isPage = current !== null;
    const changed = previous !== current;
    menu.classList.toggle('vf-page-open', isPage);
    for (const section of sections) section.hidden = !isPage || section.dataset.menuPage !== current;
    for (const button of buttons) {
      button.setAttribute('aria-pressed', String(button.dataset.menuTarget === current));
      button.setAttribute('aria-current', button.dataset.menuTarget === current ? 'page' : 'false');
    }
    back.hidden = !isPage;
    if (keep) remember(current);
    if (changed && useCue) cue(isPage ? 'select' : 'back');
    if (changed && motion) {
      let dir = direction;
      if (dir === undefined) {
        if (!isPage) dir = -1;
        else if (previous === null) dir = 1;
        else {
          const order = buttons.map(button => button.dataset.menuTarget);
          dir = order.indexOf(current) >= order.indexOf(previous) ? 1 : -1;
        }
      }
      animatePage(isPage ? pages : hub, dir);
    }
    if (!focus) return;
    if (isPage) {
      const section = sections.find(candidate => candidate.dataset.menuPage === current);
      const target = section?.querySelector('h2, h3, button, input, select, [tabindex]');
      if (target) {
        if (!target.hasAttribute('tabindex') && !/^(BUTTON|INPUT|SELECT|TEXTAREA)$/.test(target.tagName)) target.tabIndex = -1;
        target.focus({ preventScroll: false });
      }
    } else {
      hub.querySelector('#vf-hub-title')?.focus({ preventScroll: true });
    }
  }

  nav.addEventListener('click', (event) => {
    const button = event.target.closest('[data-menu-target]');
    if (!button) return;
    cancelClose();
    const target = button.dataset.menuTarget;
    if (target === current) { cue('confirm'); return; }
    setMode(target, { focus: false, cue: true, motion: true });
  });
  back.addEventListener('click', () => {
    cancelClose();
    setMode(null, { cue: true, motion: true });
  });
  // Esc dari halaman kembali ke hub; dari hub dialog ditutup dengan animasi.
  menu.addEventListener('cancel', (event) => {
    event.preventDefault();
    if (current) setMode(null, { cue: true, motion: true });
    else requestClose();
  });
  if (closeForm) {
    closeForm.addEventListener('submit', (event) => {
      if (!menu.open) return;
      event.preventDefault();
      requestClose();
    });
  }
  menu.addEventListener('close', () => {
    closing = false;
    closeToken += 1;
    cancelMotion();
  });
  for (const button of buttons) {
    button.addEventListener('click', () => {
      const section = sections.find(candidate => candidate.dataset.menuPage === button.dataset.menuTarget);
      if (section) section.scrollTop = 0;
      pages.scrollTop = 0;
    });
  }

  // --- potret anggota -------------------------------------------------
  function absoluteUrl(value) {
    if (!value) return '';
    try { return new URL(value, document.baseURI).href; } catch { return value; }
  }

  function fallbackPortrait() {
    const member = party.querySelector('img');
    return member?.getAttribute('src') || './portraits/vektor.svg';
  }

  function memberItems() { return [...party.children]; }

  function memberName(item) {
    return item?.querySelector?.('strong')?.textContent?.trim()
      || item?.querySelector?.('img')?.alt?.trim()
      || item?.textContent?.trim().split(/\s+/)[0]
      || '';
  }

  function manifestEntry(item) {
    const name = memberName(item).toLowerCase();
    if (!name) return null;
    return manifest.find(entry => String(entry?.name ?? '').toLowerCase() === name) ?? null;
  }

  function markMembers() {
    const items = memberItems();
    if (!items.length) return;
    selectedMember = Math.min(Math.max(0, selectedMember), items.length - 1);
    items.forEach((item, index) => {
      item.tabIndex = 0;
      item.classList.toggle('is-selected', index === selectedMember);
      if (index === selectedMember) item.setAttribute('aria-current', 'true');
      else item.removeAttribute('aria-current');
    });
  }

  function assetCandidates(path) {
    const value = String(path ?? '');
    if (!value) return [];
    if (/^(?:[a-z][a-z0-9+.-]*:|\/\/)/i.test(value) || value.startsWith('/')) return [value];
    const candidates = [new URL(value, manifestUrl).href];
    const documentUrl = typeof document !== 'undefined' ? new URL(value, document.baseURI).href : null;
    if (documentUrl && !candidates.includes(documentUrl)) candidates.push(documentUrl);
    return candidates;
  }

  // Path manifest bisa relatif ke folder manifest atau ke root public;
  // probe gambar memilih kandidat pertama yang benar-benar termuat.
  function resolveAsset(path) {
    const key = String(path ?? '');
    if (!key) return Promise.resolve(null);
    if (assetCache.has(key)) return assetCache.get(key);
    const candidates = assetCandidates(key);
    let result;
    if (!candidates.length) result = Promise.resolve(null);
    else if (candidates.length === 1 || typeof Image !== 'function') result = Promise.resolve(candidates[0]);
    else {
      result = new Promise((resolve) => {
        let index = 0;
        const tryNext = () => {
          if (index >= candidates.length) { resolve(null); return; }
          const probe = new Image();
          probe.onload = () => resolve(candidates[index]);
          probe.onerror = () => { index += 1; tryNext(); };
          probe.src = candidates[index];
        };
        tryNext();
      });
    }
    assetCache.set(key, result);
    return result;
  }

  // Hentikan crossfade yang tertahan (mis. tab latar) agar ghost tidak menutupi potret.
  function settlePortraitMotion() {
    for (const anim of portraitAnims) { try { anim.cancel(); } catch { /* abaikan */ } }
    portraitAnims = [];
    portraitAnimToken += 1;
    ghost.hidden = true;
    ghost.removeAttribute('src');
  }

  function setPortrait(source) {
    if (!source) return;
    const next = absoluteUrl(source);
    const current = absoluteUrl(portrait.currentSrc || portrait.getAttribute('src') || '');
    if (current && next === current) return;
    const previous = portrait.getAttribute('src');
    portrait.src = source;
    if (!previous || reducedMotion() || typeof portrait.animate !== 'function') return;
    for (const anim of portraitAnims) { try { anim.cancel(); } catch { /* abaikan */ } }
    portraitAnims = [];
    const token = ++portraitAnimToken;
    ghost.hidden = false;
    ghost.src = previous;
    const duration = durationFor(MOTION.portrait);
    const fadeOut = ghost.animate([{ opacity: 1 }, { opacity: 0 }], { duration, easing: 'ease-out', fill: 'both' });
    const fadeIn = portrait.animate([{ opacity: 0 }, { opacity: 1 }], { duration, easing: 'ease-out', fill: 'both' });
    portraitAnims = [fadeOut, fadeIn];
    Promise.allSettled([fadeOut.finished, fadeIn.finished]).then(() => {
      if (token !== portraitAnimToken) return;
      fadeOut.cancel();
      fadeIn.cancel();
      ghost.hidden = true;
      ghost.removeAttribute('src');
      portraitAnims = [];
    });
  }

  function selectMember(index, { cue: useCue = true } = {}) {
    const items = memberItems();
    if (!items.length) return;
    selectedMember = Math.min(Math.max(0, index), items.length - 1);
    markMembers();
    const entry = manifestEntry(items[selectedMember]);
    if (entry?.accent) menu.style.setProperty('--vf-accent', entry.accent);
    else menu.style.removeProperty('--vf-accent');
    const source = entry?.art || entry?.portrait;
    const token = ++portraitToken;
    if (!source) setPortrait(fallbackPortrait());
    else {
      resolveAsset(source).then(resolved => {
        if (token !== portraitToken) return;
        setPortrait(resolved || fallbackPortrait());
      });
    }
    if (useCue) cue('confirm');
  }

  party.addEventListener('click', (event) => {
    const item = event.target.closest('li');
    if (!item || !party.contains(item)) return;
    cancelClose();
    selectMember(memberItems().indexOf(item));
  });
  party.addEventListener('keydown', (event) => {
    if (event.key !== 'Enter' && event.key !== ' ') return;
    const item = event.target.closest('li');
    if (!item || !party.contains(item)) return;
    event.preventDefault();
    cancelClose();
    selectMember(memberItems().indexOf(item));
  });

  portrait.addEventListener('error', () => {
    if (portrait.dataset.fallback === '1') return;
    portrait.dataset.fallback = '1';
    portrait.src = fallbackPortrait();
  });
  portrait.addEventListener('load', () => { delete portrait.dataset.fallback; });

  // --- manifest artwork (agen B) --------------------------------------
  if (typeof fetch === 'function') {
    fetch(manifestUrl)
      .then(response => (response.ok ? response.json() : []))
      .then(list => {
        manifest = Array.isArray(list) ? list.filter(entry => entry && typeof entry === 'object') : [];
        // Panaskan resolusi path agar ganti karakter langsung memulai crossfade.
        for (const entry of manifest) {
          if (entry?.art) resolveAsset(entry.art);
          if (entry?.portrait) resolveAsset(entry.portrait);
        }
        if (menu.open) selectMember(selectedMember, { cue: false });
      })
      .catch(() => {});
  }

  // --- ikon navigasi (agen C) -----------------------------------------
  if (typeof Image === 'function') {
    for (const button of buttons) {
      const target = button.dataset.menuTarget;
      if (!target) continue;
      const url = new URL(`./vector-flow/icons/${target}.png`, import.meta.url).href;
      const probe = new Image();
      probe.decoding = 'async';
      probe.onload = () => {
        button.classList.add('vf-has-icon');
        button.style.setProperty('--vf-icon', `url("${url}")`);
      };
      probe.src = url;
    }
  }

  // --- render ---------------------------------------------------------
  function refresh({ open = false } = {}) {
    const location = regionText?.textContent?.trim();
    header.querySelector('#vf-location').textContent = location ? `Lokasi · ${location}` : 'Vector Valley';
    header.querySelector('#vf-slot').textContent = slotSelect?.value ? `Slot ${slotSelect.value}` : '';
    header.querySelector('#vf-coins').textContent = suppliesCount?.textContent?.split('·')[0]?.trim() || '';
    hub.querySelector('#vf-objective').textContent = chapterText?.textContent?.trim()
      || 'Jelajahi wilayah untuk menemukan tujuan berikutnya.';
    portrait.alt = '';
    markMembers();
    selectMember(selectedMember, { cue: false });
    // Saat dibuka: lanjutkan halaman terakhir, atau mulai dari hub.
    if (open) {
      setMode(rememberPage(), { focus: true, remember: false, motion: false });
      playOpen();
    }
  }

  return { refresh, setMode, get page() { return current; } };
}
