// Animasi teks dialog: tampilkan bertahap, berhenti tepat di akhir kalimat.
export function typingStep(full, shown, step = 2) {
  const length = typeof full === 'string' ? full.length : 0;
  const next = Math.min(length, Math.max(0, shown) + Math.max(1, step));
  return { shown: next, visible: (full ?? '').slice(0, next), done: next >= length };
}
