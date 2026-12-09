// Original Vector Valley score, synthesized live. A rising fifth folds back a tone:
// a distant field call, a clipped battle answer, then an open fifth under the victory bell.
const field = { beat: .32, roots: [50, 53, 48, 55], call: [74, 0, 81, 79, 0, 0, 76, 0, 72, 0, 0, 77, 76, 0, 0, 0] };
const battle = { beat: .17, roots: [50, 46, 55, 57], call: [62, 69, 0, 67, 0, 65, 70, 0, 67, 74, 72, 0, 69, 0, 76, 73] };
const regionDrones = [50, 45, 48, 53, 43, 46, 55, 41];
const hz = midi => 440 * 2 ** ((midi - 69) / 12);

export function musicPreference(storage) {
  const key = 'vv.music.v1';
  let enabled = false;
  try { enabled = storage?.getItem(key) === 'on'; } catch { /* session only */ }
  return { get: () => enabled, set(value) {
    enabled = !!value;
    try { storage?.setItem(key, enabled ? 'on' : 'off'); } catch { /* session only */ }
  } };
}

// Volume utama 0..1; nilai rusak atau penyimpanan diblokir kembali ke bawaan.
export function volumePreference(storage, key = 'vv.volume.v1', fallback = 0.8) {
  const clamp = value => Math.min(1, Math.max(0, value));
  let value = fallback;
  try {
    const saved = Number(storage?.getItem(key));
    if (storage?.getItem(key) !== null && storage?.getItem(key) !== undefined && Number.isFinite(saved)) value = clamp(saved);
  } catch { /* session only */ }
  return { get: () => value, set(next) {
    value = clamp(Number(next) || 0);
    try { storage?.setItem(key, String(value)); } catch { /* session only */ }
  } };
}

// Driven by the game's frame loop and AudioContext clock; no idle timers or catch-up bursts.
export function createScore(tone) {
  let enabled = false, scene = '', step = 0, next = 0, fadeStarted = -1, victoryLatch = false;
  let voices = [];
  function stop() {
    for (const voice of voices) voice.cancel?.();
    voices = []; scene = ''; step = 0; next = 0; fadeStarted = -1;
  }
  function tick(now, mode, victory = false, region = 0) {
    if (!enabled) return;
    // Flag kemenangan bisa menyala beberapa frame; jawab sekali per tepi naik.
    const startVictory = victory && !victoryLatch;
    victoryLatch = victory;
    if (startVictory) {
      stop();
      scene = mode;
    } else if (mode !== scene) {
      if (scene) {
        for (const voice of voices) voice.cancel?.(.25);
        voices = []; // sudah dibatalkan; jangan dibatalkan lagi saat transisi berikutnya
        fadeStarted = now;
      }
      scene = mode;
      step = 0;
      next = now;
    }
    if (now + .035 < next) return;
    voices = voices.filter(v => v.until > now);
    // Schedule on the audio clock just ahead of the frame; reset after a long stall.
    const start = Math.max(now, next);
    function play(note, length, wave, gain, offset = 0) {
      const level = fadeStarted < 0 ? 1 : Math.min(1, .15 + (start - fadeStarted) / .3);
      const cancel = tone(hz(note), length, wave, gain * level, start - now + offset);
      voices.push({ until: start + offset + length + .02, cancel });
    }
    if (startVictory) {
      // The existing win SFX ends first; this quieter answer belongs to the score.
      play(62, .68, 'triangle', .026, .40); play(69, .24, 'sine', .034, .40);
      play(76, .15, 'sine', .032, .67); play(74, .62, 'sine', .035, .86);
      play(57, .66, 'triangle', .019, .86); next = start + 1.65; return;
    }
    const fight = mode === 'battle', track = fight ? battle : field;
    const root = track.roots[step >> 2];
    if (!fight && step % 8 === 0) play(regionDrones[region] ?? regionDrones[0], 2.4, 'sine', .017);
    if (step % 4 === 0) play(root, fight ? .23 : .81, 'triangle', .025);
    if (fight && step % 4 === 2) play(root + 7, .11, 'triangle', .020);
    if (track.call[step]) play(track.call[step], fight ? .14 : .46, fight ? 'triangle' : 'sine', fight ? .027 : .023);
    next = start + track.beat; step = (step + 1) % track.call.length;
  }
  return { tick, stop, enable(value) { enabled = !!value; if (!enabled) stop(); } };
}
