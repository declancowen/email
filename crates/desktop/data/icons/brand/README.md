# Hyperbox inbox-stack artwork

The mark is the unmodified Heroicons 24px outline `inbox-stack` path, pinned to
Tailwind Labs commit `616b7a4dbbf3d011760af8066262cd5c6b3868f3`:
https://github.com/tailwindlabs/heroicons/blob/616b7a4dbbf3d011760af8066262cd5c6b3868f3/optimized/24/outline/inbox-stack.svg

Its MIT notice is `HEROICONS-LICENSE`. Keep that notice with distributed artwork.

`../branding.py` derives the tile from `chrome` and the glyph from `fg` in the
app's generated Theme.qml light/dark palettes. Run `../build.py` after changing
those tokens or the source glyph, then the macOS and Windows generators.

The macOS Icon Composer source has explicit light and dark SVG image and tile
fill specializations, with one shared mark. The system recolours menu-bar
templates; the in-app empty-state mark follows the selected theme.
