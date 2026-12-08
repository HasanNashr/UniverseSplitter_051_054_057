// Prototipe HD-2D terisolasi: frame WASM 480x320 (framebuffer fisik) lalu diberi
// bloom, depth-of-field tilt-shift, color grading, vignette, butir film, dan partikel.
// Halaman ini tidak menyentuh renderer atau UI game utama.
export const BASE_W = 480;
export const BASE_H = 320;
export const WORK_SCALE = 1;

// Urutan pipeline baku; tiap langkah bisa dimatikan dari panel kontrol.
export function postProcessSteps({ bloom = true, dof = true, grade = true, vignette = true, grain = true, particles = true } = {}, reducedMotion = false) {
  const steps = ['base'];
  if (dof) steps.push('dof');
  if (bloom) steps.push('bloom');
  if (grade) steps.push('grade');
  if (vignette) steps.push('vignette');
  if (grain) steps.push('grain');
  if (particles && !reducedMotion) steps.push('particles');
  return steps;
}

// Skala bilangan bulat terbesar yang muat, supaya piksel tetap tajam.
export function integerScale(width, target = 960) {
  if (!(width > 0) || !(target > 0)) return 1;
  return Math.max(1, Math.floor(target / width));
}

// Arah angin partikel dibekukan saat reduced motion.
export function particleStep(frame, reducedMotion) {
  return reducedMotion ? 0 : frame;
}

// ---- Bagian peramban (dilewati saat modul diimpor di Node) ----
if (typeof document !== 'undefined') {
  const view = document.getElementById('view');
  if (view) start(view).catch(error => console.error(error));
}

async function start(view) {
  const { default: init, GameEngine } = await import('./pkg/game_wasm.js');
  const wasm = await init();
  const engine = new GameEngine(0, 0);
  engine.set_map(0, 112, 96);

  const ctx = view.getContext('2d');
  const work = document.createElement('canvas');
  work.width = BASE_W * WORK_SCALE;
  work.height = BASE_H * WORK_SCALE;
  const wctx = work.getContext('2d');
  const base = document.createElement('canvas');
  base.width = BASE_W;
  base.height = BASE_H;
  const bctx = base.getContext('2d');
  const blur = document.createElement('canvas');
  blur.width = work.width;
  blur.height = work.height;
  const blurCtx = blur.getContext('2d');
  const small = document.createElement('canvas');
  small.width = BASE_W;
  small.height = BASE_H;
  const sctx = small.getContext('2d');

  const options = id => document.getElementById(id).checked;
  const motes = Array.from({ length: 26 }, (_, i) => ({ x: (i * 53) % 480, y: (i * 37) % 320, speed: .2 + (i % 5) * .1 }));
  let frame = 0;
  let fps = 0;
  let counted = 0;
  let since = performance.now();

  function render(now) {
    engine.update();
    const pixels = new Uint8ClampedArray(wasm.memory.buffer, engine.get_buffer_ptr(), BASE_W * BASE_H * 4);
    bctx.putImageData(new ImageData(pixels, BASE_W, BASE_H), 0, 0);
    wctx.imageSmoothingEnabled = false;
    wctx.clearRect(0, 0, work.width, work.height);
    wctx.drawImage(base, 0, 0, work.width, work.height);

    const reduced = options('fx-motion');
    if (options('fx-dof')) {
      blurCtx.clearRect(0, 0, blur.width, blur.height);
      blurCtx.filter = 'blur(2px)';
      blurCtx.drawImage(work, 0, 0);
      blurCtx.filter = 'none';
      const band = blurCtx.createLinearGradient(0, 0, 0, blur.height);
      band.addColorStop(0, 'rgba(0,0,0,1)');
      band.addColorStop(.38, 'rgba(0,0,0,.65)');
      band.addColorStop(.5, 'rgba(0,0,0,0)');
      band.addColorStop(.62, 'rgba(0,0,0,.65)');
      band.addColorStop(1, 'rgba(0,0,0,1)');
      blurCtx.globalCompositeOperation = 'destination-in';
      blurCtx.fillStyle = band;
      blurCtx.fillRect(0, 0, blur.width, blur.height);
      blurCtx.globalCompositeOperation = 'source-over';
      wctx.save();
      wctx.globalAlpha = .85;
      wctx.drawImage(blur, 0, 0);
      wctx.restore();
    }

    if (options('fx-bloom')) {
      sctx.clearRect(0, 0, small.width, small.height);
      sctx.filter = 'brightness(1.45) contrast(1.7) blur(2px)';
      sctx.drawImage(work, 0, 0, small.width, small.height);
      sctx.filter = 'none';
      wctx.save();
      wctx.globalCompositeOperation = 'screen';
      wctx.globalAlpha = .38;
      wctx.imageSmoothingEnabled = true;
      wctx.drawImage(small, 0, 0, work.width, work.height);
      wctx.restore();
    }

    if (options('fx-grade')) {
      const pulse = reduced ? 0 : Math.sin(frame / 90) * .015;
      wctx.save();
      wctx.globalCompositeOperation = 'soft-light';
      wctx.globalAlpha = .5 + pulse;
      wctx.fillStyle = '#e0a860';
      wctx.fillRect(0, 0, work.width, work.height);
      wctx.globalCompositeOperation = 'overlay';
      wctx.globalAlpha = .12;
      wctx.fillStyle = '#2b2a4d';
      wctx.fillRect(0, 0, work.width, work.height);
      wctx.restore();
    }

    if (options('fx-vignette')) {
      const gradient = wctx.createRadialGradient(work.width / 2, work.height / 2, work.height * .3, work.width / 2, work.height / 2, work.width * .72);
      gradient.addColorStop(0, 'rgba(5,6,11,0)');
      gradient.addColorStop(1, 'rgba(5,6,11,.8)');
      wctx.fillStyle = gradient;
      wctx.fillRect(0, 0, work.width, work.height);
    }

    if (options('fx-grain')) {
      wctx.save();
      wctx.globalAlpha = .05;
      wctx.fillStyle = '#fff';
      for (let i = 0; i < 260; i++) {
        const seed = reduced ? i * 97 : i * 97 + frame * 13;
        wctx.fillRect((seed * 31) % work.width, (seed * 57) % work.height, 1, 1);
      }
      wctx.restore();
    }

    if (options('fx-particles')) {
      const step = particleStep(frame, reduced);
      wctx.save();
      for (const mote of motes) {
        const y = (mote.y + step * mote.speed) % 320;
        wctx.globalAlpha = .18 + .2 * Math.sin((step + mote.x) / 40);
        wctx.fillStyle = '#ffe6a8';
        wctx.fillRect(Math.round(mote.x), Math.round(y), 2, 2);
      }
      wctx.restore();
    }

    ctx.imageSmoothingEnabled = false;
    ctx.drawImage(work, 0, 0);
    frame += 1;
    counted += 1;
    if (now - since > 1000) {
      fps = Math.round(counted * 1000 / (now - since));
      counted = 0;
      since = now;
      document.getElementById('fps').textContent = `${fps} fps`;
    }
    requestAnimationFrame(render);
  }
  requestAnimationFrame(render);
}
