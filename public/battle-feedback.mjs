const anchors = [[19, 28], [33, 35], [13, 47], [27, 54], [77, 32]];

export function createBattleFeedback(layer, result) {
  let previous = null;
  let resultTimer;
  let victoryShown = false;

  function step(engine) {
    if (!engine.is_battle()) {
      if (previous) layer.replaceChildren();
      previous = null;
      return;
    }
    // Pertarungan baru: notifikasi kemenangan lama sudah tidak relevan.
    victoryShown = false;
    result.hidden = true;
    const battle = JSON.parse(engine.get_battle_ui());
    if (!battle) return null;
    const current = anchors.map((_, index) => index === 4
      ? battle.hp : engine.get_ally_hp(index));
    previous?.forEach((hp, index) => {
      const delta = current[index] - hp;
      if (!delta) return;
      const [x, y] = anchors[index];
      const number = document.createElement('span');
      number.className = delta > 0 ? 'battle-number healing' : 'battle-number';
      number.textContent = delta > 0 ? `+${delta}` : String(-delta);
      number.style.left = `${x}%`;
      number.style.top = `${y}%`;
      number.addEventListener('animationend', () => number.remove(), { once: true });
      layer.append(number);
    });
    previous = current;
    return battle;
  }

  return {
    step,
    victory() {
      // Satu kemenangan = satu notifikasi; panggilan berulang tidak menumpuk.
      if (victoryShown) return;
      victoryShown = true;
      clearTimeout(resultTimer);
      result.hidden = false;
      resultTimer = setTimeout(() => { result.hidden = true; }, 1600);
    },
  };
}
