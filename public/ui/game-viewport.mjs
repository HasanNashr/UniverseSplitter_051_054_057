// Viewport policy: one device-independent scale for both pixel axes.
// Field expands its camera; battle crops only the unused top/bottom stage bands.
export function viewportPlan(width, height, { battle = false, cinematic = false } = {}) {
  const w = Math.max(1, Math.round(width));
  const h = Math.max(1, Math.round(height));
  if (cinematic) {
    const scale = Math.min(w / 480, h / 320);
    return { width: 480, height: 320, scale, crop: { x: 0, y: 0, width: 480, height: 320 } };
  }
  if (battle) {
    // The original arena actors and effects live between logical y=34..128.
    // Landscape frames can trim scenery but never this safe band or either side.
    const cropHeight = Math.max(240, Math.min(320, Math.round(480 * h / w)));
    const scale = Math.min(w / 480, h / cropHeight);
    return { width: 480, height: cropHeight, scale, crop: { x: 0, y: Math.floor((320 - cropHeight) / 2), width: 480, height: cropHeight } };
  }
  // Choose world coverage from viewport shape, not an anisotropic CSS stretch.
  // A typical desktop sees ~285x160 logical px, portrait ~180x390.
  const zoom = w / h < 0.8 ? w / 360 : h / 320;
  const fieldWidth = Math.max(120, Math.min(512, Math.ceil(w / zoom / 2)));
  const fieldHeight = Math.max(120, Math.min(512, Math.ceil(h / zoom / 2)));
  return { width: fieldWidth * 2, height: fieldHeight * 2, scale: Math.min(w / (fieldWidth * 2), h / (fieldHeight * 2)), crop: null };
}

export function createGameViewport({ canvas, shell, stage }) {
  const ctx = canvas.getContext('2d', { alpha: false });
  const source = document.createElement('canvas');
  const raw = source.getContext('2d', { alpha: false });
  let bounds = { width: shell.clientWidth, height: shell.clientHeight };
  let request = '';
  let plan;
  const observer = new ResizeObserver(entries => {
    const box = entries[0]?.contentRect;
    if (box) bounds = box;
  });
  observer.observe(shell);
  return {
    draw(engine, memory, { battle = false, cinematic = false } = {}) {
      plan = viewportPlan(bounds.width, bounds.height, { battle, cinematic });
      const responsive = !battle && !cinematic && typeof engine.get_field_buffer_ptr === 'function';
      if (responsive) {
        const next = `${plan.width}:${plan.height}`;
        if (next !== request) {
          engine.set_field_view_size(plan.width / 2, plan.height / 2);
          request = next;
        }
      }
      const sw = responsive ? engine.get_field_width() : 480;
      const sh = responsive ? engine.get_field_height() : 320;
      const ptr = responsive ? engine.get_field_buffer_ptr() : engine.get_buffer_ptr();
      const crop = responsive ? { x: 0, y: 0, width: sw, height: sh } : plan.crop ?? { x: 0, y: 0, width: sw, height: sh };
      if (source.width !== sw || source.height !== sh) { source.width = sw; source.height = sh; }
      // Obtain the view AFTER a resize: WASM may have grown memory.
      raw.putImageData(new ImageData(new Uint8ClampedArray(memory.buffer, ptr, sw * sh * 4), sw, sh), 0, 0);
      if (canvas.width !== crop.width || canvas.height !== crop.height) { canvas.width = crop.width; canvas.height = crop.height; }
      ctx.imageSmoothingEnabled = false;
      ctx.drawImage(source, crop.x, crop.y, crop.width, crop.height, 0, 0, canvas.width, canvas.height);
      const scale = Math.min(bounds.width / canvas.width, bounds.height / canvas.height);
      canvas.style.width = `${canvas.width * scale}px`;
      canvas.style.height = `${canvas.height * scale}px`;
      stage.style.setProperty('--world-width', `${canvas.width * scale}px`);
      stage.style.setProperty('--world-height', `${canvas.height * scale}px`);
      return { ctx, scale, width: canvas.width, height: canvas.height };
    },
    project(engine, x, y) {
      if (!plan) return { x: bounds.width / 2, y: bounds.height / 2 };
      const scale = Math.min(bounds.width / canvas.width, bounds.height / canvas.height);
      const left = (bounds.width - canvas.width * scale) / 2;
      const top = (bounds.height - canvas.height * scale) / 2;
      return { x: left + (x - engine.get_field_camera_x()) * 2 * scale, y: top + (y - engine.get_field_camera_y()) * 2 * scale };
    },
    destroy() { observer.disconnect(); },
  };
}
