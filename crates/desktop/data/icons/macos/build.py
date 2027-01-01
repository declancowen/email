#!/usr/bin/env python3
"""Generate native macOS inbox-stack app icons, dev icons and menu-bar templates.

Icon Composer uses explicit light and dark artwork and the app's chrome/fg palette.
The catalog remains CFBundleIconName Hyperbox for both release and dev profiles.
Needs Xcode 26+ and rsvg-convert:
    python3 crates/desktop/data/icons/macos/build.py
"""
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from branding import BRAND, dev_badge, mark_svg, palette, render, write_brand


def srgb(colour):
    return 'srgb:' + ','.join(f'{int(colour[i:i+2], 16) / 255:.6f}' for i in (1, 3, 5)) + ',1.0'


def icon_document(out, dev):
    if out.exists():
        shutil.rmtree(out)
    assets = out / 'Assets'
    assets.mkdir(parents=True)
    for mode in ('light', 'dark'):
        art = mark_svg(palette(mode)['glyph'], 1024, 128)
        if dev:
            art = art.replace('</svg>', f'<g transform="scale(8)">{dev_badge(mode)}</g></svg>')
        (assets / f'inbox-stack-{mode}.svg').write_text(art)
    # Use only the specialization array. A fixed image-name can mask dark artwork in actool.
    layer = {'name': 'inbox-stack', 'glass': False, 'fill': 'none',
             'image-name-specializations': [
                 {'value': 'inbox-stack-light.svg'},
                 {'appearance': 'dark', 'value': 'inbox-stack-dark.svg'}]}
    doc = {
        'fill-specializations': [
            {'value': {'solid': srgb(palette('light')['tile'])}},
            {'appearance': 'dark', 'value': {'solid': srgb(palette('dark')['tile'])}}],
        'groups': [{'name': 'inbox-stack', 'layers': [layer],
                    'shadow': {'kind': 'none', 'opacity': 0},
                    'translucency': {'enabled': False, 'value': 0}}],
        'supported-platforms': {'squares': ['macOS']}}
    (out / 'icon.json').write_text(json.dumps(doc, indent=2) + '\n')


def compile_icon(document, car, icns):
    with tempfile.TemporaryDirectory() as scratch:
        source = pathlib.Path(scratch) / 'src/Hyperbox.icon'
        shutil.copytree(document, source)
        subprocess.run(['xcrun', 'actool', str(source), '--compile', scratch, '--platform', 'macosx',
                        '--minimum-deployment-target', '13.0', '--app-icon', 'Hyperbox',
                        '--output-partial-info-plist', f'{scratch}/partial.plist'],
                       check=True, stdout=subprocess.DEVNULL)
        shutil.copyfile(f'{scratch}/Assets.car', car)
        shutil.copyfile(f'{scratch}/Hyperbox.icns', icns)


def volume():
    """The mounted disk uses the same monochrome app tile as the installer."""
    with tempfile.TemporaryDirectory() as scratch:
        iconset = pathlib.Path(scratch) / 'volume.iconset'
        iconset.mkdir()
        for px in (16, 32, 128, 256, 512):
            render(BRAND / 'hyperbox.svg', px, iconset / f'icon_{px}x{px}.png')
            render(BRAND / 'hyperbox.svg', px * 2, iconset / f'icon_{px}x{px}@2x.png')
        subprocess.run(['iconutil', '-c', 'icns', str(iconset), '-o', str(HERE / 'hyperbox-volume.icns')], check=True)
    render(BRAND / 'hyperbox.svg', 512, HERE / 'hyperbox-volume-512.png')


def volume_albedo(w, h, bay):
    """Retain the optional Blender drive renderer's colour input with the new neutral tile."""
    import numpy as np
    rgb = np.array([int(palette('light')['tile'][i:i+2], 16) / 255 for i in (1, 3, 5)])
    face = np.broadcast_to(rgb, (h, w, 3)).copy()
    shade = np.linspace(.93, .80, h - bay)[:, None, None]
    body = face.copy()
    body[bay:] = shade
    return np.stack([face, body])


def glyphs():
    # Native template images are recoloured by macOS; keep this mark black and transparent.
    with tempfile.TemporaryDirectory() as scratch:
        svg = pathlib.Path(scratch) / 'glyph.svg'
        for name in ('waits', 'clear'):
            svg.write_text(mark_svg('#000000', 18, 1, waits=name == 'waits'))
            render(svg, 18, HERE / f'menubar-{name}.png')
            render(svg, 36, HERE / f'menubar-{name}@2x.png')


def main():
    write_brand()
    for dev, suffix in ((False, ''), (True, '-dev')):
        document = HERE / f'Hyperbox{suffix}.icon'
        icon_document(document, dev)
        compile_icon(document, HERE / f'Assets{suffix}.car', HERE / f'hyperbox{suffix}.icns')
    volume()
    glyphs()
    print('Generated native light/dark inbox-stack catalogs, app and menu-bar icons.')


if __name__ == '__main__':
    main()
