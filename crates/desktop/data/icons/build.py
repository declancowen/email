#!/usr/bin/env python3
"""Generate the inbox-stack app, in-app, tray and dev icons.

Uses the exact Heroicons source and the app's Theme.qml palette through branding.py.
Needs rsvg-convert; run after a glyph or light/dark theme token change:
    python3 crates/desktop/data/icons/build.py
The macOS Icon Composer assets come from macos/build.py; Windows ICOs from windows/build.py.
"""
import pathlib
import shutil

from branding import BRAND, render, tile_svg, write_brand

HERE = pathlib.Path(__file__).resolve().parent
IMAGES = HERE.parents[2] / 'ui' / 'images'
APP_ID = 'email.hyperbox.Hyperbox'
HICOLOR = (16, 22, 24, 32, 48, 64, 96, 128, 256, 512)
TRAY = (16, 20, 22, 24, 32, 40, 44, 48, 64)
DEV = (16, 24, 32, 48, 64, 128, 256)


def copy(svg, out):
    out.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(BRAND / svg, out)


def main():
    write_brand()
    copy('hyperbox.svg', HERE / 'hicolor/scalable/apps' / f'{APP_ID}.svg')
    copy('hyperbox-symbolic.svg', HERE / 'hicolor/symbolic/apps' / f'{APP_ID}-symbolic.svg')
    copy('hyperbox-clear-symbolic.svg', HERE / 'hicolor/symbolic/apps' / f'{APP_ID}-clear-symbolic.svg')
    for px in HICOLOR:
        render(BRAND / 'hyperbox.svg', px, HERE / f'hicolor/{px}x{px}/apps/{APP_ID}.png')
    render(BRAND / 'hyperbox.svg', 48, IMAGES / 'hyperbox-icon.png')
    render(BRAND / 'hyperbox.svg', 96, IMAGES / 'hyperbox-icon@2x.png')
    for mode in ('light', 'dark'):
        suffix = '' if mode == 'light' else '-dark'
        render(BRAND / f'hyperbox-empty{suffix}.svg', 128, IMAGES / f'hyperbox-empty{suffix}.png')
        render(BRAND / f'hyperbox-empty{suffix}.svg', 256, IMAGES / f'hyperbox-empty{suffix}@2x.png')
    for px in TRAY:
        render(BRAND / 'mono-hyperbox-depth-white.svg', px, IMAGES / f'tray/{APP_ID}-tray-waits-{px}.png')
        render(BRAND / 'mono-hyperbox-depth-clear-white.svg', px, IMAGES / f'tray/{APP_ID}-tray-clear-{px}.png')
    dev = HERE / 'dev/scalable.svg'
    dev.parent.mkdir(parents=True, exist_ok=True)
    dev.write_text(tile_svg(dev=True))
    for px in DEV:
        render(dev, px, HERE / f'dev/{px}.png')
    print('Generated inbox-stack icons and light/dark in-app artwork.')


if __name__ == '__main__':
    main()
