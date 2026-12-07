const TIMING_ASSIST_KEY = 'vector-valley:timing-assist';

// Keep event sources separate and preserve quick taps until the next WASM tick.
export function createGameInput() {
  const held = new Map();
  const pending = new Map();
  return {
    press(source, bit) {
      if (held.has(source)) return;
      held.set(source, bit);
      pending.set(source, bit);
    },
    release(source, cancelled = false) {
      held.delete(source);
      if (cancelled) pending.delete(source);
    },
    takeStep() {
      let mask = 0;
      for (const bit of held.values()) mask |= bit;
      for (const bit of pending.values()) mask |= bit;
      pending.clear();
      return mask;
    },
    clear() {
      held.clear();
      pending.clear();
    },
  };
}

export function bindTimingAssist(control, storage) {
  let engine;
  try { control.checked = storage?.getItem(TIMING_ASSIST_KEY) === '1'; }
  catch { control.checked = false; }
  control.disabled = true;
  control.addEventListener('change', () => {
    if (control.disabled) return;
    engine.set_timing_assist(control.checked);
    try { storage?.setItem(TIMING_ASSIST_KEY, control.checked ? '1' : '0'); }
    catch { /* Keep the setting for this session when storage is blocked. */ }
  });
  return nextEngine => {
    engine = nextEngine;
    control.disabled = typeof engine?.set_timing_assist !== 'function';
    if (!control.disabled) engine.set_timing_assist(control.checked);
  };
}

export function createRoster(cards) {
  const views = [...cards].map(card => ({
    card, label: card.querySelector('.party-hp'), meter: card.querySelector('meter'),
    active: false, hp: undefined, max: undefined,
  }));
  return (engine, inBattle) => {
    const actor = inBattle ? engine.get_active_ally?.() : -1;
    views.forEach((view, index) => {
      const { card, label, meter } = view;
      const active = actor === index;
      if (active !== view.active) {
        view.active = active;
        if (active) card.setAttribute('aria-current', 'step');
        else card.removeAttribute('aria-current');
      }
      const rawHp = engine.get_ally_hp?.(index);
      const rawMax = engine.get_ally_max_hp?.(index);
      const known = Number.isInteger(rawHp) && rawHp >= 0 && Number.isInteger(rawMax) && rawMax > 0;
      const hp = known ? Math.min(rawHp, rawMax) : null;
      const max = known ? rawMax : null;
      if (hp === view.hp && max === view.max) return;
      view.hp = hp;
      view.max = max;
      label.textContent = !known ? '— HP' : hp === 0 ? 'KO' : `${hp}/${max} HP`;
      card.dataset.state = !known ? 'unknown' : hp === 0 ? 'down' : hp * 4 <= max ? 'low' : 'ready';
      meter.hidden = !known;
      if (known) {
        meter.max = max;
        meter.value = hp;
      }
    });
  };
}
