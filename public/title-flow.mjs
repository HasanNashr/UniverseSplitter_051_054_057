// Alur layar judul: metadata slot lokal dan navigasi fokus menu.
const SLOT_KEY = 'vector-valley:slots:v1';
export const SLOT_COUNT = 3;

export function normalizeSlot(value) {
  const slot = Number(value);
  return Number.isInteger(slot) && slot >= 1 && slot <= SLOT_COUNT ? slot : 1;
}

// Satu sumber untuk slot di form login. Pilihan eksplisit (misalnya tombol
// Slot 2) selalu menang; slot terakhir hanya dipakai oleh mode "lanjut".
export function resolveSlotChoice({ mode = 'lanjut', explicit = null, current = 1, last = 1 } = {}) {
  if (explicit !== null && explicit !== undefined && explicit !== '') return normalizeSlot(explicit);
  return normalizeSlot(mode === 'lanjut' ? last : current);
}

export function loginModeText(mode, slot) {
  const value = normalizeSlot(slot);
  return mode === 'baru'
    ? `Game baru di Slot ${value}: masuk dulu, lalu mulai dari awal.`
    : `Lanjutkan Slot ${value}.`;
}

// "belum ada catatan" adalah riwayat perangkat ini, bukan status slot akun.
export function slotHistoryDetail(entry) {
  if (!entry?.savedAt) return 'riwayat perangkat: belum ada catatan';
  return `riwayat perangkat: ${slotLabel(entry).split(' · ').slice(1).join(' · ')}`;
}

function parseSaved(storage) {
  try {
    const saved = JSON.parse(storage?.getItem(SLOT_KEY) ?? 'null');
    return saved && typeof saved === 'object' ? saved : {};
  } catch {
    return {};
  }
}

// Metadata hanya berasal dari simpanan yang benar-benar terjadi di peramban ini.
export function readSlotMeta(storage) {
  const saved = parseSaved(storage);
  return [1, 2, 3].map(slot => {
    const entry = saved[slot];
    return entry && Number.isFinite(entry.savedAt) && typeof entry.region === 'string' && entry.savedAt > 0
      ? { slot, region: entry.region, savedAt: entry.savedAt }
      : { slot, region: '', savedAt: 0 };
  });
}

export function rememberSlot(storage, slot, region, now = Date.now()) {
  if (!Number.isInteger(slot) || slot < 1 || slot > 3) return readSlotMeta(storage);
  const slots = readSlotMeta(storage);
  slots[slot - 1] = { slot, region: String(region || ''), savedAt: now };
  try {
    storage?.setItem(SLOT_KEY, JSON.stringify(Object.fromEntries(slots.map(entry => [entry.slot, entry]))));
  } catch {
    // Tanpa penyimpanan, metadata tetap berlaku untuk sesi ini lewat nilai kembalian.
  }
  return slots;
}

export function slotLabel(entry, locale = 'id-ID') {
  const slot = entry?.slot ?? '?';
  if (!entry?.savedAt) return `Slot ${slot} · belum ada catatan`;
  const when = new Date(entry.savedAt).toLocaleString(locale, { dateStyle: 'medium', timeStyle: 'short' });
  return `Slot ${slot}${entry.region ? ` · ${entry.region}` : ''} · ${when}`;
}

// Tombol arah memutar fokus; Home/End melompat ke ujung daftar.
export function nextFocusIndex(index, length, key) {
  if (!length) return 0;
  if (key === 'Home') return 0;
  if (key === 'End') return length - 1;
  if (key === 'ArrowDown' || key === 'ArrowRight') return (index + 1) % length;
  if (key === 'ArrowUp' || key === 'ArrowLeft') return (index - 1 + length) % length;
  return index;
}
