---
version: 1
slug: "lib"
primary_target: "lib"
related_targets: []
---

# Dorak app shell (all tabs, machine detail, scan sheet)

Scope: the whole Android app. Mode: Operate. Audience: members on any gym floor, one hand, quick glances. Task: find a free or short-wait machine, scan its sticker, join or start, leave or finish. Constraints: Material 3 navigation and controls, green #7CB701 anchor, no invented data.

## Direction contract

THESIS: Every machine reads like a loaded bar: state by competition-plate color, line length by plates on a sleeve. Refuses the category default of gray cards, a status pill and a generic dumbbell icon on every row.

OWN-WORLD: Plate palette with jobs: green #7CB701 = free and the only actionable color; yellow = in use; red = line forming (heaviest plate, longest wait); blue = you. Matte rubber-black ground in dark, chalk ground in light. Flat color, no gradients, glows or drop shadows; one hairline weight. Condensed stamped numerals for waits and counts, like "20 KG" on a plate rim. Pill buttons and chips, 20dp cards. Custom drawn icon set, equipment-specific.

STORY: The member sees how many machines are free, spots a short wait, scans the sticker, gets a sheet with status, wait and one Join/Start button, joins, and later sees their blue plate move up the sleeve until it is their turn.

FIRST VIEWPORT: Machines tab. Wordmark row, then a three-up stamp strip (Free / In use / Line counts on plate-color discs). Filter chips. Two-column grid: equipment icon, name, code stamp, state glyph, and the wait "~12 MIN" in condensed numerals over a mini sleeve with one plate per person. Material nav bar, Scan in center.

FORM: Plate Code, position 3 of 7 on the ordered list, seed key f7844e80. Signature move: the plate sleeve queue meter (mini on cards, full on detail, animated plate load/unload on join/leave).

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
