// UI navigation only. Rust remains authoritative for selection, costs and targets.
export const BATTLE_COMMANDS = Object.freeze(['attack', 'skills', 'guard', 'items']);
export const TONIC_BATTLE_REASON = 'Tonik hanya dapat digunakan di luar pertarungan.';
export const TARGET_BACK_HINT = 'Esc: kembali ke daftar skill.';

export function skillUnavailable(state) {
  const skill = state?.skills?.[state.selected];
  if (!skill) return 'Tidak ada skill tersedia.';
  if (skill.cost > state.ap) return `AP tidak cukup: perlu ${skill.cost} AP, tersedia ${state.ap}.`;
  if (state.preview?.kind === 'heal' && state.preview.target == null) return 'Tidak ada rekan yang perlu dipulihkan.';
  if (!['damage', 'heal', 'guard'].includes(state.preview?.kind)) return 'Pratinjau belum tersedia.';
  return '';
}

export function battleTargetLabel(state, names = []) {
  const preview = state?.preview;
  if (preview?.kind === 'damage') return `Target: ${state.foe} · ${preview.normal} HP / timing tepat ${preview.precise} HP`;
  if (preview?.kind === 'heal') return preview.target == null
    ? 'Tidak ada rekan yang perlu dipulihkan.'
    : `Target otomatis: ${names[preview.target] ?? 'Rekan'} · pulih ${preview.amount} HP`;
  if (preview?.kind === 'guard') return `Diri sendiri: ${names[state.actor] ?? 'Anggota aktif'} · dampak ${preview.normal} → ${preview.guarded} HP`;
  return 'Pratinjau belum tersedia.';
}

// Judul halaman target: aksi yang dipilih dan biayanya, langsung dari state engine.
export function battleActionLabel(state) {
  const skill = state?.skills?.[state.selected];
  if (!skill) return '';
  return `${skill.name} · ${skill.cost} AP`;
}

// Satu aktivasi tombol menghasilkan paling banyak satu rencana aksi. Klik dan
// tombol Enter/Spasi sama-sama memakai jalur ini supaya tidak ada aksi ganda.
export function activationFor(button, state) {
  if (!button || button.disabled) return null;
  const command = button.nav ?? button.command;
  if (!command) return null;
  if (command === 'select') {
    if (!Number.isInteger(button.index)) return null;
    // Tekan pertama memilih skill; tekan berikutnya pada skill yang sama
    // membuka halaman target. Klik dan keyboard mengikuti aturan yang sama.
    return state?.selected === button.index
      ? { type: 'navigate', action: 'confirm' }
      : { type: 'navigate', action: 'select', index: button.index };
  }
  if (['skills', 'items', 'cancel', 'confirm', 'attack', 'guard'].includes(command)) {
    return { type: 'navigate', action: command, index: button.index };
  }
  return { type: 'command', command };
}

// Ke mana fokus kembali setelah Esc/Kembali dari halaman navigasi.
export function focusAfterCancel(page) {
  if (page === 'target') return 'skill';
  if (page === 'skills' || page === 'items') return 'main';
  return null;
}

export function createBattleNavigation() {
  let page = 'main';
  let cursor = 0;
  let context;
  return {
    get view() { return { page, cursor }; },
    reset() { page = 'main'; cursor = 0; context = undefined; },
    sync(state) {
      const next = state?.phase === 'menu'
        ? JSON.stringify([state.actor, state.skills]) : undefined;
      if (next !== context || next === undefined) { page = 'main'; cursor = 0; }
      context = next;
    },
    send(action, state, index) {
      this.sync(state);
      if (state?.phase !== 'menu') return null;
      if (action === 'skills') { page = 'skills'; cursor = 1; }
      if (action === 'items') { page = 'items'; cursor = 3; }
      if (action === 'cancel') page = page === 'target' ? 'skills' : 'main';
      if (action === 'attack' || action === 'guard') return { command: action };
      if (action === 'select' && Number.isInteger(index) && state.skills?.[index]) {
        page = 'skills';
        return { command: 'select', index };
      }
      if (action === 'next' || action === 'previous') {
        const delta = action === 'next' ? 1 : -1;
        if (page === 'main') cursor = (cursor + delta + BATTLE_COMMANDS.length) % BATTLE_COMMANDS.length;
        if (page === 'skills' && state.skills?.length) {
          return { command: 'select', index: (state.selected + delta + state.skills.length) % state.skills.length };
        }
      }
      if (action === 'confirm') {
        if (page === 'main') return this.send(BATTLE_COMMANDS[cursor], state);
        if (page === 'skills' && !skillUnavailable(state)) page = 'target';
        else if (page === 'target' && !skillUnavailable(state)) return { command: 'confirm' };
      }
      return null;
    },
  };
}