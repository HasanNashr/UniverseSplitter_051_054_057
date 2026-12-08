// Sisipan anime "Kristal di Timur" untuk adegan pembuka Kakek Vektor.
//
// Kode Rust hanya mengatur kamera dan fase adegan; panel anime dianimasikan
// di peramban memakai keyframe SVG, pan/zoom pelan, perubahan cahaya kristal,
// dan SFX WebAudio. Tidak butuh backend video.

export const SHOT_MARKS = Object.freeze([0, 3000, 7000]);
export const DURATION = 12000;
export const SHOT_FILES = Object.freeze(['shot1_village.svg', 'shot2_vektor.svg', 'shot3_crystal.svg']);
export const SHOT_TITLES = Object.freeze(['Kampung Vektor', 'Vektor menoleh', 'Kristal di timur']);
export const SUBTITLE_MARKS = Object.freeze([
  [0, 'Kampung Vektor, pagi itu. Cahaya kristal di timur mulai redup.'],
  [3000, 'Vektor berhenti. Angin membawa bisikan dari timur.'],
  [7000, 'Kristal penjaga berkedip di kejauhan...'],
  [10200, '...lalu cahayanya meredup.'],
]);

// Indeks shot untuk waktu tertentu (0..2).
export function shotIndexAt(ms) {
  let index = 0;
  for (let i = 0; i < SHOT_MARKS.length; i += 1) {
    if (ms >= SHOT_MARKS[i]) index = i;
  }
  return index;
}

// Teks subtitle untuk waktu tertentu; selalu ada satu sejak 0 ms.
export function subtitleAt(ms) {
  let text = SUBTITLE_MARKS[0][1];
  for (const [at, value] of SUBTITLE_MARKS) {
    if (ms >= at) text = value;
  }
  return text;
}

/**
 * Buat pengendali sisipan anime.
 *
 * root           elemen tempat overlay ditempel (biasanya .screen-inner)
 * getEngine      () => engine WASM aktif
 * assetBase      folder aset SVG relatif terhadap halaman
 * reducedMotion  hormati prefers-reduced-motion
 * playTone       (freq, dur, type, vol, delay, endFreq) => void
 * playNoise      (dur, vol, delay, cutoff) => void
 */
export function createEastCrystalCutscene({
  root,
  getEngine = () => null,
  assetBase = './cutscenes/east/',
  reducedMotion = false,
  playTone = () => {},
  playNoise = () => {},
} = {}) {
  let overlay = null;
  let stage = null;
  let subtitleEl = null;
  let skipBtn = null;
  let figures = [];
  let timers = [];
  let active = false;
  let finished = false;
  let phase = 0;
  let assetsRequested = false;
  let reduce = reducedMotion;

  const hasDom = typeof document !== 'undefined';

  function schedule(ms, fn) {
    timers.push(setTimeout(fn, ms));
  }

  function clearTimers() {
    for (const id of timers) clearTimeout(id);
    timers = [];
  }

  function build() {
    if (overlay || !hasDom || !root) return;
    overlay = document.createElement('div');
    overlay.className = 'ce-overlay';
    overlay.hidden = true;
    overlay.setAttribute('role', 'region');
    overlay.setAttribute('aria-label', 'Adegan: Kristal di Timur');
    overlay.innerHTML = `
      <div class="ce-stage">
        ${SHOT_FILES.map((_, i) => `<figure class="ce-shot ce-shot-${i + 1}" data-shot="${i}"></figure>`).join('')}
        <div class="ce-vignette" aria-hidden="true"></div>
      </div>
      <p class="ce-subtitle" aria-live="polite"></p>
      <button class="ce-skip" type="button">Lewati <span aria-hidden="true">&#10230;</span> <kbd>Esc</kbd></button>
      <div class="ce-bar ce-bar-top" aria-hidden="true"></div>
      <div class="ce-bar ce-bar-bottom" aria-hidden="true"></div>`;
    root.append(overlay);
    stage = overlay.querySelector('.ce-stage');
    subtitleEl = overlay.querySelector('.ce-subtitle');
    skipBtn = overlay.querySelector('.ce-skip');
    figures = [...overlay.querySelectorAll('.ce-shot')];
    skipBtn.addEventListener('click', () => skip());
  }

  async function loadAssets() {
    if (assetsRequested || !hasDom) return;
    assetsRequested = true;
    await Promise.all(figures.map(async (figure, i) => {
      try {
        const response = await fetch(new URL(`${assetBase}${SHOT_FILES[i]}`, document.baseURI));
        if (!response.ok) throw new Error(String(response.status));
        const svg = await response.text();
        if (!svg.trimStart().startsWith('<svg')) throw new Error('bukan svg');
        figure.innerHTML = svg;
      } catch {
        // Aset gagal dimuat bukan alasan membatalkan adegan: tampilkan
        // panel pengganti singkat agar cerita tetap berjalan.
        figure.classList.add('ce-fallback');
        figure.textContent = SHOT_TITLES[i];
      }
    }));
  }

  function setShot(index) {
    figures.forEach((figure, i) => figure.classList.toggle('is-active', i === index));
  }

  function setSubtitle(ms) {
    if (subtitleEl) subtitleEl.textContent = subtitleAt(ms);
  }

  function play() {
    if (active || finished) return;
    build();
    active = true;
    if (overlay) {
      overlay.hidden = false;
      overlay.classList.toggle('is-reduced', reduce);
      setShot(0);
      setSubtitle(0);
    }
    void loadAssets();

    for (let i = 1; i < SHOT_MARKS.length; i += 1) {
      schedule(SHOT_MARKS[i], () => setShot(i));
    }
    for (const [at] of SUBTITLE_MARKS.slice(1)) {
      schedule(at, () => setSubtitle(at));
    }

    // Ambience dan SFX mengikuti bus audio game, jadi mute/volume tetap dihormati.
    playNoise(3.2, 0.035, 0, 700);
    schedule(3000, () => playNoise(4, 0.025, 0, 900));
    schedule(7000, () => {
      playTone(1046.5, 1.2, 'sine', 0.045);
      playTone(1568, 1.4, 'sine', 0.03, 0.15);
    });
    schedule(9800, () => playTone(880, 1.0, 'sine', 0.035));
    schedule(10600, () => playTone(392, 0.9, 'triangle', 0.04, 0, 196));
    schedule(11400, () => playTone(523, 1.2, 'sine', 0.03, 0, 784));

    schedule(DURATION, () => finish({ skipped: false }));
  }

  function hide() {
    active = false;
    if (overlay) {
      overlay.hidden = true;
      figures.forEach(figure => figure.classList.remove('is-active'));
    }
  }

  function finish({ skipped }) {
    if (finished) return;
    finished = true;
    clearTimers();
    hide();
    const engine = getEngine();
    if (skipped) engine?.skip_cutscene?.();
    else engine?.cutscene_insert_done?.();
  }

  function skip() {
    if (!busy()) return;
    if (active) {
      finish({ skipped: true });
      return;
    }
    // Fase pan belum menampilkan overlay; langsung minta mesin melewati adegan.
    finished = true;
    clearTimers();
    hide();
    getEngine()?.skip_cutscene?.();
  }

  function sync(nextPhase) {
    phase = nextPhase;
    if (phase === 2) {
      play();
    } else if (active) {
      hide();
    }
  }

  function busy() {
    return phase >= 1 && phase <= 3;
  }

  function onKey(event) {
    if (!busy()) return;
    if (event.code === 'Escape') {
      event.preventDefault();
      event.stopImmediatePropagation();
      if (!event.repeat && phase !== 3) skip();
      return;
    }
    // Selama panel tampil, input game ditahan supaya satu tombol tidak
    // memicu dua aksi. Tombol Lewati sendiri tetap bisa diaktifkan.
    if (active && !skipBtn?.contains(event.target)) {
      event.stopImmediatePropagation();
    }
  }

  function setReducedMotion(value) {
    reduce = Boolean(value);
    overlay?.classList.toggle('is-reduced', reduce);
  }

  function destroy() {
    clearTimers();
    if (hasDom) window.removeEventListener('keydown', onKey, true);
    overlay?.remove();
    overlay = stage = subtitleEl = skipBtn = null;
    figures = [];
  }

  if (hasDom) window.addEventListener('keydown', onKey, true);

  return { sync, busy, play, skip, setReducedMotion, destroy, phase: () => phase };
}
