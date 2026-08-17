# icon-source

Drop a new app-icon image here, then run **one command** to apply it.

## How to change the app icon

1. Export your icon as a **square PNG or SVG** — ideally **1024×1024** for PNG (smaller works but the largest size will be upscaled / slightly soft). SVG is rasterized vector-crisp at 1024.
2. Drop it into this `icon-source/` folder. The filename doesn't matter.
3. From the project root, run:

   ```
   scripts/set_icon.sh
   ```

   (It uses the newest image in this folder. Or pass a path: `scripts/set_icon.sh icon-source/my_icon.png`.)

4. Build the app and re-copy `Meeter.app` to /Applications. If the Dock still shows the old icon, run `killall Dock`.

## What the script does for you

- **Rasterizes SVGs** to a 1024 PNG first (vector-crisp), then continues as below.
- **Removes the gray/solid background** automatically, leaving a clean transparent squircle (the Dock needs this — otherwise you'd get a gray square tile). It auto-detects whether your tile is **white** (white squircle + colored glyph) or **colored** (gradient/terracotta/etc.) and cleans it accordingly.
- **Generates all 10 macOS sizes** (16→1024) into `Meeter.xcodeproj`'s asset catalog.

## Notes / limits

- If your PNG **already has a transparent background** (no gray), the script detects that and uses it as-is.
- The auto-detect assumes the tile is either near-white or a saturated color **darker** than the background. A very pale colored tile could be misread — if a result ever looks off, say so and it can be tuned.
- Saved style masters live in `scripts/icon-*.png` (premium, terracotta, dark, minimal, gradient, white). `scripts/appicon-master.png` is whichever is currently active.
