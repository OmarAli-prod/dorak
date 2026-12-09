# Dorak icons

## Origin

"Solid rubber" style, chosen by the user over outline and duotone candidates. Icons read like molded rubber gym plates: filled silhouettes, rounded corners, details made as cut-outs. Round ends and generous radii come from the app's pill buttons and 20 dp cards; weight comes from Archivo semibold labels beside them.

## Rules

- Canvas: `viewBox="0 0 24 24"` for everything shown at 20–28 dp. Status glyphs shown at 14–16 dp have their own `0 0 16 16` drawings (`design/icons/16/`).
- Live area: 2–22 (24 canvas), 1.5–14.5 (16 canvas). Points and arrowheads may pass it by up to 1.
- Construction: one filled compound path per icon, `fill-rule="evenodd"`, color `currentColor` only, no strokes in the output, no masks or clip paths.
- Part thickness: minimum 2 (24 canvas); strokes that become parts are 2–3 wide (lines 2.5, check 3, thin cables 1.5).
- Corners: rectangles r = 1–2.5 depending on size; polygons rounded by shrink-then-grow offset of 0.75–2.25.
- Gaps and cut-outs: at least 1.5 on both canvases.
- Modifier badge: disc r 4.75 at (17.5, 17.5), cut from the base with r 6.25; plus/minus cut out of the disc as 5.5 × 1.5 bars.
- Slash ("off" states): base cut by a 5-wide band along (3,3)→(21,21), then a 2-wide bar along (3.5,3.5)→(20.5,20.5).
- Signature: plates are always solid rounded bars; equipment icons show the plate where the real object has one.
- No outline/solid twins: selection is shown by the Material indicator pill, not by swapping icons. Exception: `star` / `star-hollow` for the favourite toggle.

## Pipeline

`design/icons/build.mjs` holds every icon's source geometry and the boolean/offset pipeline (paper.js + paperjs-offset). Run it in a temp folder with those two packages installed: `node build.mjs out`, copy `out/24` and `out/16` into `design/icons/`, then run `python3 design/icons/gen_dart.py` to regenerate `lib/ui/glyphs.dart`. The Dart file is generated; never edit it by hand.

## Sizes

- Navigation bar and rail: 24. Buttons: 20–22. Machine cards: equipment at 28. Detail hero: 34 inside a 68 disc. Empty/error states: 30 inside a 72 disc.
- Status glyphs (`ring`, `ring-half`, `plate-stack`): 14–16 inside status pills and count discs, drawn on the 16 canvas.

## Decisions

- Equipment icon is chosen from the machine name first, then muscle group (`equipmentGlyph` in `lib/ui/kit.dart`); `plate` is the fallback for unknown machines. Leg Press has no own drawing and uses the squat rack.
- The design-taste skill's "never hand-roll icons" rule was overridden by the user's explicit request for a drawn set.
- `shoulder-press` was redrawn as a seat under an overhead bar; the first version (pad + lever) read as an exclamation mark at 24.
- `treadmill` has no handrail line; with it the console read as a double "7".

## Neighbors

Render new icons beside `grid`, `squat-rack` and `person-plus`.

## Launcher icon

"Loaded bar" (concept B, chosen by the user over a stamped-D plate and an Arabic dal plate; all three in `design/app-icon/`). The queue meter itself: a bar sleeve on matte rubber black (#141613) loaded heaviest-first with the four status plates, green, yellow, red, blue. Adaptive icon on Android 8+ (`mipmap-anydpi-v26/ic_launcher.xml`): foreground and monochrome vectors in `res/drawable/` mirror `design/app-icon/b-bar.svg` shape for shape, background is `@color/ic_launcher_background`. Legacy PNGs (Android 7) are the visible 72-unit area on a rounded tile, rendered from the same SVG. Change the SVG first, then regenerate both. The in-app wordmark stays the green D plate; the status-bar mark (`ic_stat_dorak`) is a plain plate face.
