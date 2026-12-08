// Alur layar judul: metadata slot lokal dan navigasi fokus menu.
const SLOT_KEY = 'vector-valley:slots:v1';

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
