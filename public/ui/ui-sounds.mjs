// Bahasa suara UI yang konsisten untuk seluruh antarmuka.

// Setiap cue adalah daftar nada: [frekuensi, durasi, bentuk gelombang, volume, jeda].
export const UI_CUES = Object.freeze({
  move: [[520, 0.05, 'triangle', 0.025, 0]],
  select: [[520, 0.05, 'triangle', 0.025, 0]],
  confirm: [[660, 0.07, 'triangle', 0.035, 0], [880, 0.09, 'triangle', 0.03, 0.06]],
  back: [[330, 0.08, 'triangle', 0.03, 0]],
  invalid: [[160, 0.12, 'sawtooth', 0.03, 0]],
  open: [[420, 0.07, 'triangle', 0.03, 0], [630, 0.09, 'triangle', 0.025, 0.05]],
  close: [[420, 0.07, 'triangle', 0.03, 0], [300, 0.09, 'triangle', 0.025, 0.05]],
  acquire: [[784, 0.08, 'sine', 0.04, 0], [1046, 0.12, 'sine', 0.035, 0.07]],
  quest: [[523, 0.09, 'sine', 0.035, 0], [659, 0.09, 'sine', 0.03, 0.08], [784, 0.14, 'sine', 0.03, 0.16]],
});

// Mainkan cue lewat fungsi tone milik audio game (mute/volume tetap dihormati).
export function playCue(cue, tone, ensure = () => {}) {
  const notes = UI_CUES[cue];
  if (!notes || typeof tone !== 'function') return false;
  ensure();
  for (const [freq, dur, type, vol, delay] of notes) tone(freq, dur, type, vol, delay);
  return true;
}
