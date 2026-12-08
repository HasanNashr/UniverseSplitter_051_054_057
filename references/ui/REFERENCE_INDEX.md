# Vector Valley | Visual reference index

Use these images as layout evidence, not production assets. Old QA captures are historical and may differ from the current build. The original diagrams specify composition; placeholder shapes, text and numbers must be replaced with verified game data and original art.

## Local images

| Screen | Historical capture | Original layout target | Focus of analysis |
|---|---|---|---|
| Title | before/pt_01_title.png | mockups/title.png | Separate account flow; full-screen atmospheric title and command focus. |
| Exploration | before/pt_02_game_start.png | mockups/explore.png | Full viewport; restrained HUD; preserve world visibility. |
| Battle | before/pt_08_battle.png | mockups/battle.png | Arena, actual turn order, command hierarchy, resource feedback. |
| Dialogue | before/pt_15_npc_dialogue.png | mockups/dialogue.png | Speaker, portrait, text, advance state, world context. |
| Field menu | before/pt_11_field_menu.png | mockups/menu.png | Navigation, character emphasis, focus persistence. |
| Inventory | capture current implementation | mockups/inventory.png | Item list, contextual detail, real quantities and actions. |
| Buttons | capture current implementation | mockups/buttons.png | Distinct focus, selected, pressed, disabled and unavailable states. |
| Mobile | before/pt_16_mobile.png | derive responsive variant from desktop targets | Touch targets, game viewport, safe areas, no unintended page scroll. |

## Official external reference pages

These are research starting points, not a claim that every desired UI screen is present in the gallery. Inspect actual images or official footage before describing them. Commercial game screenshots are not embedded in this package; use the official sources for observation, respecting their terms. Do not import their art into Vector Valley.

- **Octopath Traveler II** — https://press.uk.square-enix.com/Octopath-Traveller-II/Focus/Octopath-Traveller-II-screenshots — primary fantasy art direction, battle readability, menus, lighting and atmosphere. Also https://www.square-enix-games.com/en_US/games/octopath-traveler-ii
- **Persona 5 Royal** — https://atlus.com/atlus-titles/p5r/?ItemID=90 — command selection and motion; do not copy its visual identity.
- **Metaphor: ReFantazio** — https://metaphor.atlus.com/index.html?lang=en — layered composition and character focus.
- **Final Fantasy VII Rebirth** — https://www.square-enix.com/ffvii/en-us/games/rebirth/ — equipment comparison and information hierarchy.
- **Sea of Stars** — https://sabotagestudio.com/presskits/sea-of-stars/ — consistency between game artwork and interface.
- **Honkai: Star Rail** — https://hsr.hoyoverse.com/en-us/home?worldindex=1 — character presentation, item detail and interaction feedback.

## Vision workflow

Hermes documentation: https://hermes-agent.nousresearch.com/docs/user-guide/features/vision

Use vision_analyze or a compatible image route. Inspect actual pixels for each task; use one or two relevant reference images, a current screenshot and an after screenshot. Record the tool used and whether it returned actual visual evidence. If vision fails, mark visual QA pending and do not guess. Keep external source links and verified observations in docs/UI_VISUAL_GUIDELINES.md.
