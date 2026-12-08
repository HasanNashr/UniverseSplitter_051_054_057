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

const PHASE_LABEL = Object.freeze({
  intro: 'Pertarungan dimulai', menu: 'Pilih aksi', strike: 'Timing serangan',
  player: 'Aksi regu', enemy: 'Serangan lawan', resolve: 'Hasil serangan',
  broken: 'Lawan terpatahkan', won: 'Menang', lost: 'Kalah',
});
const BOOST_LIMIT = 3;
const MASKS = new Map([
  ['attack', ['menu', 32]], ['guard', ['menu', 64]], ['confirm', ['menu', 16]],
  ['timing', ['strike', 16]], ['elak', ['enemy', 32]], ['parry', ['enemy', 64]],
]);

function parseBattleState(raw) {
  try {
    const state = JSON.parse(raw ?? 'null');
    return state && Object.hasOwn(PHASE_LABEL, state.phase) ? state : null;
  } catch {
    return null;
  }
}

export function readBattleState(engine) {
  return parseBattleState(engine?.get_battle_ui?.());
}

function canBoost(state, delta) {
  return delta > 0 ? state.boost < Math.min(state.bp, BOOST_LIMIT) : state.boost > 0;
}

function affordableSkill(state) {
  const skill = state.skills?.[state.selected];
  return Boolean(skill && skill.cost <= state.ap);
}

export function rewardLabel(reward) {
  const coins = Number(reward?.coins) || 0;
  const jp = Number(reward?.jp) || 0;
  if (coins <= 0 && jp <= 0) return '';
  const parts = [];
  if (coins > 0) parts.push(`${coins} koin`);
  if (jp > 0) parts.push(`${jp} JP`);
  return `Hadiah: ${parts.join(' · ')}`;
}

export function boostLabel(state) {
  return `Boost ${state.boost}/${Math.min(state.bp, BOOST_LIMIT)} · maks ${BOOST_LIMIT}`;
}

export function runBattleCommand(engine, gameInput, command, index) {
  const state = readBattleState(engine);
  if (!state) return;
  if (state.phase === 'menu') {
    if (command === 'select' && Number.isInteger(index) && state.skills?.[index]) {
      engine.select_battle_skill?.(index);
    }
    if (command === 'boost-up' && canBoost(state, 1)) engine.adjust_battle_boost?.(1);
    if (command === 'boost-down' && canBoost(state, -1)) engine.adjust_battle_boost?.(-1);
  }
  const action = MASKS.get(command);
  if (!action || action[0] !== state.phase || (command === 'confirm' && !affordableSkill(state))) return;
  const source = `battle:${command}`;
  gameInput.press(source, action[1]);
  gameInput.release(source);
}

// The log describes timing; the phase and available commands come from structured state.
function contextualPrompt(state, text) {
  if (state.phase !== 'menu') return text;
  const lines = text.split('\n');
  // Older combat logs include duplicate stats and skill rows before the actual prompt.
  if (lines[1]?.startsWith('Boost x') && lines[2]?.includes(' AP]')) {
    return lines.slice(3).join('\n').trim() || 'Pilih aksi.';
  }
  return text || 'Pilih aksi.';
}

// Ikon kelemahan musuh: "?" sampai serangan yang cocok mengenai, lalu "✓".
export function weaknessLabel(state) {
  const parts = [];
  if (state?.weak & 1) parts.push(`Serang ${state.revealed & 1 ? '✓' : '?'}`);
  if (state?.weak & 2) parts.push(`Berat ${state.revealed & 2 ? '✓' : '?'}`);
  if (state?.broken) parts.push('BREAK!');
  return parts.join(' · ');
}

export function skillCaption(state, names) {
  const preview = state.preview;
  const parts = [];
  if (!affordableSkill(state)) parts.push('AP tidak cukup.');
  if (preview?.kind === 'damage') parts.push(`Serangan: ${preview.normal} HP; timing tepat: ${preview.precise} HP.`);
  if (preview?.kind === 'heal') parts.push(preview.target == null ? 'Tidak ada rekan yang perlu dipulihkan.' : `${names[preview.target]} pulih ${preview.amount} HP.`);
  if (preview?.kind === 'guard') parts.push(`Jika diserang: ${preview.normal} HP → ${preview.guarded} HP saat menjaga.`);
  return parts.join(' ');
}

export function statusLabel(state) {
  const parts = [];
  if (state?.burn > 0) parts.push(`Bakar (${state.burn})`);
  if (state?.poison > 0) parts.push(`Racun (${state.poison})`);
  return parts.join(' · ');
}

export function createBattleUI(panel, { partyNames, getEngine, gameInput, focusGame }) {
  const get = id => panel.querySelector(`#${id}`);
  const info = get('battle-info');
  const menu = get('battle-commands');
  const reactions = get('battle-reactions');
  const fallback = get('battle-keys');
  const prompt = get('battle-text');
  const skillList = get('battle-skills');
  const timeline = get('battle-order');
  const doc = panel.ownerDocument;
  const phaseLabel = get('battle-phase');
  const foe = get('battle-foe');
  const foeHp = get('battle-foe-hp');
  const actor = get('battle-actor');
  const ap = get('battle-ap');
  const bp = get('battle-bp');
  const breakGauge = get('battle-break');
  const effects = get('battle-effects');
  const boost = get('battle-boost');
  const captions = get('battle-skill-caption');
  const rewardText = get('battle-reward');
  const buttons = Object.fromEntries([...panel.querySelectorAll('[data-command]')].map(btn => [btn.dataset.command, btn]));
  let previousRaw;
  let previousText;
  let previousEngine;
  let previousSkills;
  let previousOrder;
  let lastPhase = '';
  let skillButtons = [];

  panel.addEventListener('click', event => {
    const button = event.target.closest('button[data-command]');
    if (!button || button.disabled || button.closest('[hidden]')) return;
    runBattleCommand(getEngine(), gameInput, button.dataset.command, Number(button.dataset.skillIndex));
    if (event.detail > 0) focusGame();
  });

  return (engine, text) => {
    const raw = engine?.get_battle_ui?.();
    if (engine === previousEngine && raw === previousRaw && text === previousText) return;
    previousEngine = engine;
    previousRaw = raw;
    previousText = text;
    const state = parseBattleState(raw);
    const menuOpen = state?.phase === 'menu';
    const strike = state?.phase === 'strike';
    const enemy = state?.phase === 'enemy';
    const hadFocus = panel.contains(doc.activeElement);
    info.hidden = !state;
    menu.hidden = !menuOpen;
    reactions.hidden = !(strike || enemy);
    fallback.hidden = Boolean(state);
    const message = state ? contextualPrompt(state, text) : text;
    if (prompt.textContent !== message) prompt.textContent = message;
    panel.dataset.phase = state?.phase ?? '';
    if (!state) {
      if (hadFocus) focusGame();
      return;
    }

    phaseLabel.textContent = PHASE_LABEL[state.phase];
    const reward = rewardLabel(state.reward);
    rewardText.hidden = !reward;
    if (reward) rewardText.textContent = reward;
    foe.textContent = `${state.foe} · ${state.hp}/${state.max_hp} HP`;
    foeHp.max = state.max_hp;
    foeHp.value = state.hp;
    const actorName = partyNames[state.actor];
    actor.textContent = actorName && (enemy || state.phase === 'resolve') ? `Target: ${actorName}` : actorName || '';
    const weak = weaknessLabel(state);
    const status = statusLabel(state);
    ap.textContent = state.ap;
    bp.textContent = state.bp;
    breakGauge.textContent = `${state.break_gauge}/3`;
    effects.textContent = [weak && `Lemah: ${weak}`, status].filter(Boolean).join(' · ');

    const order = state.order ?? [];
    const orderKey = JSON.stringify([order, state.foe]);
    if (orderKey !== previousOrder) {
      previousOrder = orderKey;
      timeline.replaceChildren(...order.map((entry, ix) => {
        const item = doc.createElement('li');
        item.textContent = entry === -1 ? state.foe : partyNames[entry] ?? '—';
        if (entry === -1) item.classList.add('foe-turn');
        if (ix === 0) item.setAttribute('aria-current', 'step');
        return item;
      }));
    }
    if (menuOpen) {
      const skills = state.skills ?? [];
      const skillKey = JSON.stringify(skills);
      if (skillKey !== previousSkills) {
        previousSkills = skillKey;
        skillButtons = skills.map((skill, ix) => {
          const button = doc.createElement('button');
          const cost = doc.createElement('small');
          button.type = 'button';
          button.className = 'battle-skill';
          button.dataset.command = 'select';
          button.dataset.skillIndex = ix;
          cost.textContent = `${skill.cost} AP${skill.status ? ` · ${skill.status}` : ''}`;
          button.append(skill.name, cost);
          return button;
        });
        skillList.replaceChildren(...skillButtons);
      }
      skillButtons.forEach((button, ix) => button.setAttribute('aria-pressed', String(ix === state.selected)));
      boost.textContent = boostLabel(state);
      buttons['boost-up'].disabled = !canBoost(state, 1);
      buttons['boost-down'].disabled = !canBoost(state, -1);
      buttons.confirm.disabled = !affordableSkill(state);
      captions.textContent = skillCaption(state, partyNames);
    }

    buttons.timing.hidden = !strike;
    buttons.elak.hidden = !enemy;
    buttons.parry.hidden = !enemy;
    const cue = text.split('\n').at(-1);
    const now = cue.startsWith('SEKARANG');
    buttons.timing.classList.toggle('timing-now', strike && now);
    buttons.elak.classList.toggle('timing-now', enemy && (now || cue.startsWith('Z/B: Elak sekarang')));
    buttons.parry.classList.toggle('timing-now', enemy && now);
    buttons.timing.disabled = strike && (cue.startsWith('Timing tepat') || cue.startsWith('Timing meleset'));
    buttons.elak.disabled = buttons.parry.disabled = enemy && /^(Elak siap|Parry siap|Terlalu cepat)/.test(cue);
    if (hadFocus && (doc.activeElement === doc.body || doc.activeElement.closest('[hidden]') || doc.activeElement.disabled)) {
      focusGame();
    }

    // Saat fase berganti, pindahkan fokus ke aksi yang relevan tanpa merebut fokus dari luar panel.
    if (state && state.phase !== lastPhase) {
      lastPhase = state.phase;
      const active = doc.activeElement;
      const canTakeFocus = !active || active === doc.body || active.tagName === 'CANVAS' || panel.contains(active);
      if (canTakeFocus && ['menu', 'strike', 'enemy'].includes(state.phase)) {
        const preferred = state.phase === 'menu'
          ? (buttons.confirm ?? skillButtons[state.selected])
          : state.phase === 'strike'
            ? buttons.timing
            : (buttons.parry?.disabled ? buttons.elak : buttons.parry);
        const fallback = [...panel.querySelectorAll('button:not(:disabled)')].find(button => button.offsetParent);
        const target = preferred && !preferred.disabled && preferred.offsetParent ? preferred : fallback;
        target?.focus();
      }
    }
  };
}
