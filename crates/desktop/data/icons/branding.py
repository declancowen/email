"""The inbox-stack mark and the app's light/dark palette, shared by icon generators.

The unmodified glyph is Heroicons outline inbox-stack, MIT, source commit
616b7a4dbbf3d011760af8066262cd5c6b3868f3 (brand/HEROICONS-LICENSE). Colours come
from the generated Theme.qml so app artwork follows the fork's own theme tokens.
"""
import pathlib
import re
import subprocess

HERE = pathlib.Path(__file__).resolve().parent
BRAND = HERE / 'brand'
THEME = HERE.parents[3] / 'crates/ui/qml/foundation/Theme.qml'


def palette(mode):
    block = THEME.read_text().split(f'"{mode}": {{', 1)[1].split('        },', 1)[0]
    def colour(name):
        return re.search(r'^\s*' + name + r': "(#[0-9a-fA-F]+)"', block, re.M)[1]
    return {'tile': colour('chrome'), 'glyph': colour('fg'), 'island': colour('island')}


def glyph(colour):
    svg = (BRAND / 'inbox-stack.svg').read_text()
    return svg.split('>', 1)[1].rsplit('</svg>', 1)[0].replace('currentColor', colour)


def mark_svg(colour, size=128, inset=0, waits=False):
    # The original glyph's paths and 1.5-unit stroke remain unchanged.
    scale = (size - 2 * inset) / 24
    paper = '<path d="M9 6.75h6" stroke-linecap="round"/>' if waits else ''
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {size} {size}" width="{size}" height="{size}">'
            f'<g transform="translate({inset} {inset}) scale({scale})" fill="none" stroke="{colour}" stroke-width="1.5">'
            f'{glyph(colour)}{paper}</g></svg>\n')


def dev_badge(mode):
    colours = palette(mode)
    return (f'<rect x="34" y="91" width="60" height="25" rx="8" fill="{colours["glyph"]}"/>'
                 f'<path transform="translate(30 52) scale(.52)" d="M27 86 V112 H35 Q47 112 47 99 Q47 86 35 86 Z '
                 'M74 86 H54 V112 H74 M54 99 H70 M81 86 L91 112 L101 86" '
                 f'fill="none" stroke="{colours["tile"]}" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>')


def tile_svg(mode='light', dev=False):
    colours = palette(mode)
    badge = dev_badge(mode) if dev else ''
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128" width="128" height="128">'
            f'<rect x="4" y="4" width="120" height="120" rx="27" fill="{colours["tile"]}"/>'
            f'<g transform="translate(16 16) scale(4)" fill="none" stroke="{colours["glyph"]}" stroke-width="1.5">'
            f'{glyph(colours["glyph"])}</g>{badge}</svg>\n')


def render(svg, px, out):
    out = pathlib.Path(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(['rsvg-convert', '-w', str(px), '-h', str(px), str(svg), '-o', str(out)], check=True)


def write_brand():
    for mode in ('light', 'dark'):
        suffix = '' if mode == 'light' else '-dark'
        (BRAND / f'hyperbox{suffix}.svg').write_text(tile_svg(mode))
        (BRAND / f'hyperbox-empty{suffix}.svg').write_text(mark_svg(palette(mode)['glyph']))
    (BRAND / 'hyperbox-tile.svg').write_text(tile_svg())
    for name in ('hyperbox-symbolic.svg', 'hyperbox-clear-symbolic.svg'):
        (BRAND / name).write_text(mark_svg('currentColor', 24, waits='clear' not in name))
    for name in ('mono-hyperbox-white.svg', 'mono-hyperbox-clear-white.svg',
                 'mono-hyperbox-depth-white.svg', 'mono-hyperbox-depth-clear-white.svg'):
        (BRAND / name).write_text(mark_svg('#ffffff', 24, waits='depth' in name and 'clear' not in name))
