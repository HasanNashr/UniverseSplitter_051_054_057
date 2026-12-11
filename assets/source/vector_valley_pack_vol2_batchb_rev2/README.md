# Sari portrait — Revision 2

This batch replaces only the rejected portrait candidate, not the existing production portrait. Based on the latest Hermes report: cream dress, navy/gold capelet, pink hair, cream beret and infinity mark.

Use `chr_sari_portrait_card_96.png` at native 96x96 for the party card, not the 512x640 portrait squeezed into a square. Use `chr_sari_portrait_neutral.png` for larger dialogue portrait slots if appropriate. Preserve aspect ratio and use nearest filtering. Original and native pixel base included. Both processed PNGs have binary alpha.

Test in actual Regu and dialogue screens; compare with accepted portraits and original SVG. Check readability and outfit consistency, then keep or reject each candidate independently. No Godot test performed here. If rejected, retain SVG and move on to environment expansion rather than blocking gameplay. Do not overwrite user changes or commit without approval.
