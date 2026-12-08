# VECTOR VALLEY — PREMIUM MODERN JRPG UI/UX OVERHAUL

Full implementation specification • Visual-reference edition

## 1. ROLE
Act as a senior AAA game UI/UX director, game interface designer, motion designer, technical artist, interaction designer, frontend game engineer, and QA engineer.

Your objective is to completely elevate the presentation and usability of Vector Valley's existing game interface. Do not act like a conventional website designer. Approach this project as a professional video game interface designer.

## 2. PRIMARY OBJECTIVE
Transform Vector Valley's interface into a premium, immersive, visually cohesive modern JRPG interface.

The game must no longer feel like a browser application, educational website, administrative dashboard, or collection of HTML components. Although the game runs in a browser, the player experience should resemble a professionally developed standalone RPG. The interface must feel intentionally designed for a video game.

Do not settle for superficial CSS changes, rounded cards, gradients, generic buttons, or decorative borders. Perform a comprehensive UI/UX overhaul while preserving existing game functionality.

## 3. DESIGN REFERENCES
Use the following games as design-quality references:

**Primary reference: Octopath Traveler II.** Study:
- Elegant fantasy typography.
- Atmospheric menu backgrounds.
- Decorative interface elements.
- Character presentation.
- Battle command layout.
- Equipment and skill menus.
- Menu selection indicators.
- Restrained color palettes.
- Cinematic presentation.

**Secondary reference: Persona 5 Royal.** Study:
- Expressive menu transitions.
- Strong visual identity.
- Dynamic composition.
- Responsive interaction feedback.
- Motion design.

**Secondary reference: Metaphor: ReFantazio.** Study:
- Artistic menu composition.
- Decorative typography.
- Layered interface presentation.
- Character-focused layouts.
- Animated navigation.

**Secondary reference: Final Fantasy VII Rebirth.** Study:
- Information hierarchy.
- Equipment comparison.
- Character statistics.
- Menu organization.
- Professional navigation patterns.

**Secondary reference: Sea of Stars.** Study:
- Pixel-art interface consistency.
- Inventory presentation.
- Readability.
- Integration between UI and gameplay.

**Secondary reference: Honkai: Star Rail.** Study:
- Character selection.
- Interface transitions.
- Item presentation.
- Microinteractions.
- Responsive menu feedback.

Use these games as quality references, not as assets to copy. Maintain a unified original Vector Valley identity. Do not combine incompatible visual styles randomly. Do not extract or reproduce proprietary interface artwork, logos, icons, or other copyrighted assets.

## 4. EXISTING PROJECT AUDIT
Inspect the current Vector Valley repository. Audit every existing interface, including:
- Title screen; authentication interface; main menu; pause menu.
- Exploration HUD; battle HUD; battle command menu.
- Character selection; character statistics; inventory; equipment; skills.
- Quest journal; world map; minimap; dialogue boxes; shops.
- Save and load menus; settings; notifications; tooltips; loading screens.
- Educational puzzle interfaces; mobile controls.

Identify:
- Generic browser-like components.
- Inconsistent typography and spacing.
- Weak visual hierarchy; excessive empty space; unnecessary borders.
- Poor information organization; unclear interaction states; excessive scrolling.
- Inconsistent animations; navigation difficulties; accessibility problems; responsive layout issues.

Capture baseline screenshots using Playwright when available. Do not repeat previous audits unnecessarily. Reuse verified project knowledge.

## 5. ESTABLISH A PROFESSIONAL GAME DESIGN SYSTEM
Create a reusable design system specifically for Vector Valley. Define:
- Primary and secondary colors; regional accent colors; background colors; text colors; semantic gameplay colors.
- Typography hierarchy; heading styles; body text styles; numerical statistic styles.
- Iconography; spacing scales; panel geometry; decorative borders; selection indicators; texture styles.
- Animation durations; easing curves; sound feedback rules; interface layering; focus indicators; responsive breakpoints.

Use centralized design tokens and reusable UI components. Prefer a premium dark fantasy direction with charcoal and deep navy surfaces, muted antique gold accents, warm ivory text, subtle textured backgrounds, refined ornaments, atmospheric lighting, and restrained highlights.

Adapt these colors to the established Vector Valley art direction. Use a restrained fantasy serif or decorative typeface for major headings and a highly readable typeface for ordinary interface text. Use properly licensed fonts and assets. Avoid excessive gold borders around every component. Use decoration selectively to establish hierarchy and importance.

## 6. ELIMINATE THE GENERIC WEBSITE APPEARANCE
Avoid:
- Bootstrap-like buttons; generic browser form controls; dashboard-style cards everywhere; corporate dashboard layouts; standard website navigation bars.
- Generic rounded rectangles; excessive glassmorphism; excessive gradients; overused neon effects.
- Browser-default scrollbars; generic modal dialogs; generic HTML dropdown appearance; default checkboxes and radio buttons.
- Emoji used as final game icons; unnecessary panels and boxes; excessive text labels; large unused areas; unstyled tables; browser-like notifications.

Do not simply hide these problems behind decorative CSS. Replace their presentation with reusable game-oriented interface components while preserving semantic accessibility and functionality. The player should not feel like they are browsing a website.

## 7. PROFESSIONAL GAME BUTTON SYSTEM
Implement a reusable GameButton component or equivalent compatible with the existing technology stack.

Support these variants:
- Primary action; secondary action; menu command; battle command; icon button; inventory slot; tab selector; confirmation action; cancel action; destructive action; disabled action.

Every interactive component must support appropriate states:
- Idle; hover; keyboard or controller focus; selected; pressed; disabled; locked; loading; confirmed; unavailable.

Add appropriate feedback:
- Animated selection cursor; subtle highlight movement; directional accent lines; press animation.
- Selection sound; confirmation sound; cancel sound; disabled feedback; context-sensitive tooltips.

Prefer artistic menu selection indicators over generic rectangular button backgrounds. Do not animate every button excessively. Make frequently used actions immediate and responsive. Distinguish selected items from hovered items. Disabled actions must clearly communicate why they are unavailable.

## 8. GAME MENU NAVIGATION
Implement or improve a centralized game menu navigation system. Support:
- Opening and closing menus; menu stack management; nested menus; back navigation; focus restoration.
- Consistent confirmation; consistent cancellation; context-sensitive actions; selection persistence.
- Keyboard navigation; mouse navigation; touch navigation; controller navigation where supported.

Use existing key bindings when possible. Provide consistent directional navigation and confirm/cancel actions. Display appropriate input hints based on the active input method. Prevent keyboard shortcuts from interfering with gameplay or text input. Do not allow normal player movement while a blocking menu is active. Safely restore gameplay input after menus close.

## 9. TITLE SCREEN AND MAIN MENU
Redesign the title screen to resemble a premium fantasy JRPG. Include:
- Cinematic environmental background; original Vector Valley logo treatment; atmospheric lighting; subtle environmental animation; layered foreground and background elements; optional parallax.
- Elegant command menu; clear selected command indicator; smooth transitions; appropriate background music; polished menu interaction sounds.

Support existing or applicable commands: New Game, Continue, Load Game, Settings, Credits.

Separate authentication from the primary cinematic title presentation if authentication remains required. Do not allow a login form to dominate the main title screen. Preserve existing account and save functionality. Do not remove authentication or academic requirements.

## 10. PAUSE AND MAIN GAME MENU
Create an immersive full-screen or layered game menu.

Suggested structure:
- Left side: main navigation categories.
- Center: selected content or character presentation.
- Right side: contextual information.
- Bottom: currency, playtime, location, and input hints where relevant.

Possible categories: Party, Equipment, Skills, Inventory, Quests, World Map, Bestiary, Settings, Save.

Adapt the layout to existing implemented systems. Do not create fake or nonfunctional menu entries merely for visual appearance. Use a dimmed gameplay background, original artwork, or atmospheric regional backgrounds where appropriate. Add meaningful transitions between menu categories. Preserve navigation focus when returning from submenus.

## 11. EXPLORATION HUD
Keep the game world as the primary visual focus. Replace dashboard-like exploration layouts with immersive HUD overlays where compatible with the existing renderer.

Include appropriate elements:
- Current location; current quest; minimap; party status; interaction prompts.
- Contextual notifications; discovery notifications; environmental information; temporary gameplay messages.

Avoid permanently displaying unnecessary character statistics. Use contextual visibility. Hide or fade nonessential HUD elements when they are not needed. Prevent interface panels from obstructing important gameplay areas. The exploration screen should feel expansive and cinematic. Do not reduce the game world to a small canvas surrounded by website panels.

## 12. CHARACTER AND PARTY INTERFACE
Create a premium character presentation system. Display:
- Character portraits or sprites; character names; character roles; level; experience; HP and AP; relevant attributes; equipment; skills; status effects; character descriptions where available.

Use character-focused compositions rather than generic statistical cards. Add:
- Animated character switching; selected character indicators; character-specific visual accents; clear statistical hierarchy; experience progression bars; contextual explanations.

Make numerical values easy to compare. Do not sacrifice readability for decoration.

## 13. INVENTORY AND EQUIPMENT
Create a professional RPG inventory interface. Support existing or applicable functionality:
- Item categories; item icons; item quantities; item descriptions; rarity indicators; equipped indicators; item usage; sorting; filtering; contextual actions; equipment slots; equipment comparison.

Use clear visual hierarchy. Show the currently selected item prominently. Display useful information without requiring unnecessary clicks.

For equipment comparison:
- Clearly display current and prospective attributes.
- Distinguish improvements and reductions.
- Show relevant requirements.
- Explain unavailable equipment.
- Preserve existing gameplay restrictions.

Use color together with icons, signs, or labels so important information does not rely on color alone. Do not make inventory management resemble an e-commerce website or spreadsheet.

## 14. SKILL AND PROGRESSION INTERFACE
Redesign existing skill menus and character progression interfaces. Present:
- Skill icons; skill names; skill descriptions; resource costs; unlock requirements; effect information; character-specific skills; locked and unlocked states; upgrade availability where implemented.

Use visually expressive but readable layouts. If a skill tree exists, make its structure, connections, requirements, and progression understandable. Do not introduce unsupported progression systems solely to populate the redesigned interface. Preserve existing mathematical and educational mechanics.

## 15. BATTLE UI OVERHAUL
Treat battle UI as one of the highest-priority interfaces. Use Octopath Traveler II as the primary presentation reference.

Improve:
- Turn order timeline; battle command menu; enemy targeting; character selection; HP and AP bars; Break indicators; Boost indicators; enemy weaknesses; skill descriptions; resource costs; status effects; damage numbers; action notifications; enemy action indicators where implemented; victory presentation; experience and rewards.

Use a visually cohesive battle layout. The battlefield and character animations must remain the primary focus. Position interface elements so they do not cover important combatants. Use animated selection indicators and responsive command transitions.

Provide clear feedback when:
- A character begins a turn; a command is selected; a target is selected; a skill is unavailable; a weakness is discovered; Break is triggered; Boost is activated; damage is applied; healing occurs; a battle is won.

Avoid large collections of generic HTML buttons. Make battle commands feel like commands in a modern JRPG. Preserve combat rules, balance, and existing educational mechanics unless explicitly authorized to change them.

## 16. DIALOGUE AND STORY UI
Create cinematic dialogue presentation. Support:
- Character portraits; speaker names; readable dialogue; character expressions where available; typewriter animation; continue indicator; dialogue choices; dialogue history where applicable; voice integration where available; cinematic framing; smooth entrance and exit transitions.

Use elegant game dialogue panels rather than generic website modal dialogs. Allow players to reveal text immediately without waiting for animation. Maintain readable text contrast over complex backgrounds. Ensure dialogue controls work with keyboard, mouse, and touch.

## 17. WORLD MAP AND JOURNAL
Redesign world navigation to match a large interconnected JRPG. Improve existing or applicable features:
- Regional map; location markers; discovered locations; undiscovered areas; fast travel markers; quest markers; area names; recommended levels; selected location details; quest objectives; quest progress; completed quests; regional discoveries.

Use original artistic map presentation. Avoid making the world map resemble a standard web mapping application. Keep map symbols consistent with the global game iconography. Do not implement fake map locations or unsupported fast travel destinations.

## 18. EDUCATIONAL PUZZLE INTERFACES
Preserve Vector Valley's academic and mathematical objectives. Redesign existing educational interfaces so they feel like native game mechanics rather than online examination forms.

Integrate mathematical information through:
- Fantasy-themed mechanisms; crystal interfaces; interactive coordinate displays; vector visualizations; rune-like decorative elements; contextual explanations; clear success and failure feedback.

Keep formulas, values, axes, and mathematical labels accurate and readable. Never hide essential educational information behind excessive decoration. Do not modify mathematical rules or academic requirements without approval.

## 19. CUSTOM GAME ICONOGRAPHY AND UI ART
Create a consistent original icon library. Include icons for existing systems such as:
- HP; AP; experience; currency; attack; defense; skills; equipment; inventory; quests; world map; settings; status effects; item rarity; Break; Boost.

Use available tools when appropriate: Aseprite, Aseprite MCP, Aseprite Lua scripting, ComfyUI, SVG creation tools, Python image processing.

Use SVG or raster assets according to visual and technical requirements. Use reusable ornamental assets such as panel corners, decorative separators, selection cursors, section dividers, background textures, and menu frames.

Maintain consistent line weight, proportions, visual style, and pixel density. Do not use unrelated icon packs that conflict with the game identity. Create appropriately sized icon variants and sprite atlases when useful. Do not overwrite existing assets without backup.

## 20. PROFESSIONAL MOTION DESIGN
Create a unified UI animation system. Support:
- Menu entrance and exit; selection movement; tab transitions; panel transitions; character switching; item selection; tooltip appearance; notification entrance; confirmation feedback; battle command transitions; dialogue transitions; loading transitions.

Use the existing animation framework or GSAP when technically appropriate. Prefer animation techniques such as fade, directional slide, subtle scale, staggered entrance, mask reveal, selection highlight movement, smooth panel expansion, and coordinated transitions.

Suggested initial timing ranges:
- Button feedback: 80–150 ms.
- Selection transitions: 100–200 ms.
- Tooltip transitions: 120–200 ms.
- Panel transitions: 180–300 ms.
- Major menu transitions: 250–450 ms.
- Cinematic title transitions: 500–1000 ms.

Treat these values as adjustable design guidelines. Never delay routine gameplay interactions unnecessarily. Avoid excessive bounce, distracting motion, and long unskippable animations. Allow animations to be interrupted or safely completed when players navigate quickly. Respect reduced-motion accessibility settings.

## 21. UI SOUND DESIGN
Create a consistent audio feedback language. Use existing licensed audio assets or suitable local generation tools. Include distinct sounds for:
- Menu opening; menu closing; navigation; selection; confirmation; cancellation; invalid action; item acquisition; equipment change; quest updates; skill selection; important discoveries.

Sounds should be subtle, satisfying, and consistent with the fantasy RPG theme. Do not play repetitive hover sounds excessively when the mouse moves rapidly. Prevent overlapping sound spam. Integrate with existing audio volume settings. Do not copy copyrighted game sound effects.

## 22. RESPONSIVE GAME INTERFACE
Optimize for:
- 1920x1080 desktop; 1366x768 laptop; ultrawide displays where practical; tablets; mobile landscape; mobile portrait where supported.

Use responsive game-oriented layout rules. Do not simply shrink desktop menus until text becomes unreadable. Use alternate arrangements for smaller screens when necessary.

Ensure:
- Correct viewport scaling; appropriate safe areas; readable typography; sufficient touch target sizes; stable game canvas proportions; correct menu layering; accessible controls; no unintended browser scrolling during gameplay; no clipped critical information; no overlapping interactive elements.

Preserve existing mobile gameplay functionality.

## 23. TECHNICAL ARCHITECTURE
Inspect the current frontend and rendering architecture before implementation. Reuse existing frameworks and systems where practical.

Create reusable components or equivalent abstractions such as GameButton, GamePanel, GameMenu, GameTab, GameTooltip, GameModal, GameIcon, SelectionCursor, CharacterPanel, InventorySlot, StatBar, ResourceIndicator, DialoguePanel, InputHint, Notification, and TransitionOverlay.

Centralize design tokens, typography, animation settings, UI state, focus management, input handling, sound feedback, and layer management.

Avoid duplicated styles and inconsistent components. Do not rebuild the entire game engine to redesign the interface. Do not introduce unnecessary dependencies. Maintain separation between gameplay logic and UI presentation. Preserve existing save data and game state behavior.

## 24. EFFICIENT DEVELOPMENT
Use Hermes parallel delegation when available. Suggested independent workstreams:
- Agent 1: Design system and reusable UI components.
- Agent 2: Main menu, pause menu, character and inventory interfaces.
- Agent 3: Exploration HUD, battle UI and dialogue presentation.
- Agent 4: Iconography, motion design, sound feedback and QA.

The lead agent must establish the design system and shared interfaces before independent implementation. Use isolated file ownership or Git worktrees where appropriate. Prevent conflicting modifications. Reuse existing skills, assets, and verified project knowledge.

Use low reasoning for repetitive styling, asset conversion, and established test execution where supported. Use medium or high reasoning for complex interface architecture, navigation systems, accessibility, and final integration. Minimize unnecessary token consumption. Do not spend excessive time writing design documents instead of implementing the interface.

## 25. VISUAL QUALITY ASSURANCE
Use Playwright to test the existing local development server. Expected URL: http://localhost:3000/.

Capture before-and-after screenshots. Test every redesigned interface at representative desktop and mobile resolutions.

Verify:
- Correct menu navigation; keyboard focus; mouse interaction; touch interaction; controller support where implemented.
- Menu opening and closing; focus restoration; animation completion; rapid input handling; correct game input restoration.
- Readable text; correct scaling; no unintended scrolling; no clipped interface elements; no inaccessible actions.
- No browser console errors; no broken gameplay functionality.

Perform actual visual inspection of screenshots when vision tools are available. Evaluate whether the result genuinely resembles a premium RPG interface rather than a redesigned website. Do not claim visual quality has been verified if screenshots cannot be inspected. Compare relevant visual design principles against the reference games. Do not use superficial screenshot similarity percentages as the sole quality metric.

## 26. IMPLEMENTATION PRIORITIES
Execute in the following order:

**Phase A:** Rapid audit; design direction; design tokens; typography; icon standards; reusable components; navigation architecture.

**Phase B:** Title screen; main menu; pause menu; game buttons; selection indicators; menu transitions.

**Phase C:** Exploration HUD; battle UI; dialogue interface; notifications.

**Phase D:** Party menu; character statistics; inventory; equipment; skills; journal; world map.

**Phase E:** UI artwork; sound design; motion refinement; educational puzzle interface integration.

**Phase F:** Responsive layouts; accessibility; performance optimization; regression testing; final visual inspection.

Complete and validate shared foundations before redesigning every screen.

## 27. ACCEPTANCE CRITERIA
The redesigned interface must:
- Feel like a professional modern JRPG.
- Have a consistent original visual identity.
- Avoid generic browser and dashboard aesthetics.
- Present information with clear hierarchy.
- Provide responsive and satisfying interactions.
- Have consistent typography and iconography.
- Support smooth menu navigation.
- Preserve gameplay functionality.
- Preserve mathematical learning requirements.
- Remain readable and accessible.
- Work across supported screen sizes.
- Integrate naturally with the HD-2D game world.

A redesign is not complete merely because colors, borders, and fonts have changed. A redesign is complete only when its visual composition, navigation, interaction feedback, usability, and technical behavior have been meaningfully improved and tested.

## 28. EXECUTION RULES
Preserve all existing working game systems. Do not remove features merely because they complicate the interface. Do not create nonfunctional placeholder controls. Do not reset previous world expansion or cinematic development progress.

Create safe Git checkpoints before major changes. Do not overwrite existing user changes. Ask before installing large dependencies or performing major architecture migrations. Proceed independently with routine reversible design decisions. If a tool is unavailable, document the limitation and continue independent tasks. Never fabricate screenshots, visual inspections, test results, or completed features. Maintain concise project progress documentation.

## 29. START EXECUTION NOW
Inspect the current project and relevant existing Hermes memory. Reuse the previous Vector Valley HD-2D world expansion specifications. Establish a unified premium JRPG design system. Create a polished representative main menu and battle interface as visual benchmarks. Validate these interfaces before applying the design system throughout the entire game.

Begin actual implementation immediately after understanding the necessary technical interfaces. Do not stop after providing recommendations or a design plan. Continue through the highest-priority tasks within available execution limits.

The final goal is for Vector Valley to feel like a premium standalone JRPG that happens to run in a browser, rather than a browser website that happens to contain a game.

## 30. MANDATORY VISUAL REFERENCE-DRIVEN WORKFLOW
All preceding requirements remain valid. Do not rely solely on textual descriptions or your general knowledge of modern JRPG interfaces.

**Read the visual files.** Inspect relevant PNG files under `references/ui/before/` and `references/ui/mockups/` with an actual vision-capable tool. The before images are user-provided QA captures from an earlier build, not proof of the current build. The mockups are original layout schematics, not production artwork or screenshots from commercial games. Replace schematic artwork with original, consistent in-game assets. Do not treat sample text, items, statistics, input bindings, or location names as verified gameplay data.

**Collect references.** Read `references/ui/REFERENCE_INDEX.md` for official game pages and screen-specific study targets. If browsing is available, open relevant screenshots or authorized reference footage. Store reference observations and source URLs in `docs/UI_VISUAL_GUIDELINES.md`. For motion and sound, inspect permitted video/audio references; still images alone do not establish timing or sound behavior. Do not copy or redistribute third-party assets as game assets.

**Visual analysis.** For each major interface analyze actual visible screen composition, layout proportions, hierarchy, negative space, typography, font sizes, button geometry and placement, selection indicators, panel shapes, decorative ornaments, iconography, background textures, character presentation, palette, contrast, information density, alignment, spacing, layering, and integration with the world. Translate observations into specific implementation choices. Separate observed evidence from proposed design decisions.

**Feedback loop.** Inspect the relevant reference; capture the current interface; identify concrete differences; implement targeted changes; launch the local game; capture after screenshots with Playwright; inspect actual screenshots using vision; compare against the intended principles; refine remaining browser-like characteristics. Limit ordinary visual iterations to three unless correctness or severe usability issues require more.

If a vision tool fails, state whether you received actual pixels, an auxiliary description, or an error. Do not infer image content from filenames. Do not claim visual verification when unavailable. Continue safe functional tasks, label visual review pending, and request user review when a visual decision is blocked.

## 31. CONCRETE VISUAL AND INTERACTION CONTRACT
Use `docs/UI_VISUAL_SPECIFICATION.pdf` as an illustrated companion to this master prompt. For routine work, open only the relevant images and sections to save context. The following design numbers are starting proposals, not facts about the current renderer or any reference game.

- Composition: full-viewport game scene with a stable camera; use UI overlays rather than a web page with navigation chrome. For 16:9 desktop, try a 3–4% outer safe margin and an approximately 24–30% title/pause command column. Keep the remaining area available for character or landscape presentation. Adjust to actual assets and readable text.
- Typography: major headings use a restrained licensed serif, while numerical and body text use a readable sans-serif; align numerical columns; keep labels at a legible size at 1366x768. Avoid all-caps for long instructions. Verify Indonesian text and glyph coverage.
- Color: initial palette Obsidian #10141B, Midnight #202A38, Antique Gold #C6A76A, Ivory #F2E5C9, Jade #557D73. Treat these as design tokens, not a requirement to paint every surface gold or dark. Use semantic status colors with independent shapes or labels.
- Commands: use a slim, distinctive selection cursor, fine separators, original geometry, visible focus and immediate feedback. Selection, hover, and focus must remain independently understandable. Support disabled reason, loading and rapid-input behavior. Do not use rounded web cards for every command.
- Layering: gameplay < HUD < menu overlay < contextual tooltip/dialog < critical confirmation/transition. Define the actual layer system in code. Only the top interactive layer owns focus and blocking input. Restore previous focus and movement state when it closes.
- Battle: preserve a broad central arena, readable turn sequence, active character command group, party status and clear target indicator. Keep all indicators connected to real state; do not introduce decorative fake weakness, resource or turn information.
- Dialogue: place a low-screen panel with clear speaker, portrait where present, readable line length and continue indicator. First confirm reveals text, subsequent confirm advances; choices must never be accidentally selected by reveal input.
- Responsive: provide a compact layout, not a scaled-down screenshot. Keep touch controls separated from destructive or confirm actions. Test portrait and landscape only where supported. Use accessible labels and semantic controls even when their visual appearance is custom.
- Assets: keep original editable sources and optimized exports separately; document palette and source/license; prefer reusable ornaments and sprite sheets over duplicated decorative images. Queue GPU-heavy work on the RTX 4050 rather than running several heavy generation jobs together.

## 32. MILESTONE REVIEW AND REGRESSION CONTRACT
First deliver a working representative title/pause screen and battle command screen using the same design tokens. Capture the current build and the result at the same resolution and game state wherever possible. Report each screen as implemented, functional-tested, visual-reviewed, or blocked; these are separate statuses.

For every milestone, record changed files, actual commands and results, screenshot paths, remaining issues, and next action in existing progress documentation. Run targeted tests for each batch and full regressions before declaring the milestone complete. Confirm authentication, save/load, math puzzle correctness, combat actions, world transitions, focus restoration, and mobile controls where applicable. Do not invent game features to populate mockups.

Use the visual QA worksheet in the companion PDF. Stop for major migration, destructive operations, paid services, large installations, or incompatible save changes. Continue independent reversible work when another task is blocked. Keep the user's current world expansion and cinematic work intact.
