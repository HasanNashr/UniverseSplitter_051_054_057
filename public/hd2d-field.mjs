// Efek HD-2D opsional untuk lapangan game utama. Dijalankan pada framebuffer kecil
// 240x160 agar biayanya ringan; bisa dimatikan dari menu Setelan.
const buffers = new Map();

function ensure(width, height) {
  const key = `${width}x${height}`;
  let set = buffers.get(key);
  if (!set) {
    const make = (w, h) => {
      const canvas = document.createElement('canvas');
      canvas.width = w;
      canvas.height = h;
      return canvas;
    };
    const work = make(width, height);
    const blur = make(width, height);
    const small = make(Math.ceil(width / 2), Math.ceil(height / 2));
    set = { work, wctx: work.getContext('2d'), blur, bctx: blur.getContext('2d'), small, sctx: small.getContext('2d') };
    buffers.set(key, set);
  }
  return set;
}

// Urutan efek baku; reduced motion mematikan butir beranimasi.
export function hd2dSteps({ dof = true, bloom = true, grade = true, vignette = true } = {}, reduced = false) {
  const steps = ['base'];
  if (dof) steps.push('dof');
  if (bloom) steps.push('bloom');
  if (grade) steps.push('grade');
  if (vignette) steps.push('vignette');
  if (!reduced) steps.push('grain');
  return steps;
}

// Terapkan rantai efek ke kanvas game. ctx adalah konteks 2D kanvas 240x160.
export function applyHd2d(ctx, width, height, options = {}) {
  const steps = hd2dSteps(options, options.reduced);
  if (steps.length <= 1) return;
  const { work, wctx, blur, bctx, small, sctx } = ensure(width, height);
  wctx.clearRect(0, 0, width, height);
  wctx.drawImage(ctx.canvas, 0, 0);

  if (steps.includes('dof')) {
    bctx.clearRect(0, 0, width, height);
    bctx.filter = 'blur(1px)';
    bctx.drawImage(work, 0, 0);
    bctx.filter = 'none';
    const band = bctx.createLinearGradient(0, 0, 0, height);
    band.addColorStop(0, 'rgba(0,0,0,.8)');
    band.addColorStop(.36, 'rgba(0,0,0,.35)');
    band.addColorStop(.5, 'rgba(0,0,0,0)');
    band.addColorStop(.64, 'rgba(0,0,0,.35)');
    band.addColorStop(1, 'rgba(0,0,0,.8)');
    bctx.globalCompositeOperation = 'destination-in';
    bctx.fillStyle = band;
    bctx.fillRect(0, 0, width, height);
    bctx.globalCompositeOperation = 'source-over';
    wctx.save();
    wctx.globalAlpha = .65;
    wctx.drawImage(blur, 0, 0);
    wctx.restore();
  }

  if (steps.includes('bloom')) {
    sctx.clearRect(0, 0, small.width, small.height);
    sctx.filter = 'brightness(1.4) contrast(1.6) blur(1px)';
    sctx.drawImage(work, 0, 0, small.width, small.height);
    sctx.filter = 'none';
    wctx.save();
    wctx.globalCompositeOperation = 'screen';
    wctx.globalAlpha = .3;
    wctx.imageSmoothingEnabled = true;
    wctx.drawImage(small, 0, 0, width, height);
    wctx.restore();
  }

  if (steps.includes('grade')) {
    wctx.save();
    wctx.globalCompositeOperation = 'soft-light';
    wctx.globalAlpha = .35;
    wctx.fillStyle = '#dfa963';
    wctx.fillRect(0, 0, width, height);
    wctx.restore();
  }

  if (steps.includes('vignette')) {
    const gradient = wctx.createRadialGradient(width / 2, height / 2, height * .32, width / 2, height / 2, width * .72);
    gradient.addColorStop(0, 'rgba(5,6,11,0)');
    gradient.addColorStop(1, 'rgba(5,6,11,.6)');
    wctx.fillStyle = gradient;
    wctx.fillRect(0, 0, width, height);
  }

  ctx.clearRect(0, 0, width, height);
  ctx.drawImage(work, 0, 0);
}
