export function bindFieldPages(buttons, sections) {
  function show(name) {
    for (const section of sections) section.hidden = section.dataset.menuPage !== name;
    for (const button of buttons) button.setAttribute('aria-pressed', String(button.dataset.menuTarget === name));
  }
  for (const button of buttons) button.addEventListener('click', () => show(button.dataset.menuTarget));
  show('journal');
}
