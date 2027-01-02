#!/usr/bin/env python3
"""The Email DMG background (background.png, background@2x.png): the app's neutral light
chrome, two light-theme islands for the app and Applications icons, a dark arrow and the Email wordmark.
Finder draws the actual icons and labels. Its picture-background labels stay black in dark mode,
so this static artwork uses the light theme; the app icon still has native light/dark variants.

Drawn at 4x and reduced with a box filter: no ringing, so every stroke keeps its brand colour.
The icon positions must match settings.py. Run after a brand change (Pillow with raqm):

    python3 packaging/macos/dmg/background.py

Space Grotesk is under the SIL Open Font License 1.1 (SpaceGrotesk-Bold.ttf, OFL.txt)."""
import pathlib
import sys

from PIL import Image, ImageChops, ImageCms, ImageColor, ImageDraw, ImageFilter, ImageFont

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[2] / 'crates' / 'desktop' / 'data' / 'icons'))
from branding import palette

COLOURS = palette('light')
CHROME, INK = (ImageColor.getrgb(COLOURS[key]) for key in ('tile', 'glyph'))

# The window's content (settings.py: the window is 32 pt taller for its title bar) and the icon
# centres, in points.
WINDOW = (640, 400)
APP_AT, APPLICATIONS_AT = (176, 200), (464, 200)
# A well: width, height, corner radius, and how far its centre sits below the icon centre, so the
# icon and its label are centred in it.
WELL = (184, 196, 20, 18)
# Theme islands on the app's light chrome, with a subtle foreground-coloured edge.
WELL_FILL, WELL_EDGE = ImageColor.getrgb(COLOURS['island']) + (255,), INK + (24,)


def draw(scale):
    K = 4 * scale
    w, h = WINDOW[0] * K, WINDOW[1] * K
    image = Image.new('RGBA', (w, h), CHROME + (255,))
    # The wells: a theme island fill and a 1 pt edge.
    ww, wh, wr, dy = WELL
    for cx, cy in (APP_AT, APPLICATIONS_AT):
        box = ((cx - ww / 2) * K, (cy + dy - wh / 2) * K, (cx + ww / 2) * K, (cy + dy + wh / 2) * K)
        fill = Image.new('RGBA', (w, h), (0, 0, 0, 0))
        ImageDraw.Draw(fill).rounded_rectangle(box, wr * K, fill=WELL_FILL)
        image = Image.alpha_composite(image, fill)
        edge = Image.new('RGBA', (w, h), (0, 0, 0, 0))
        ImageDraw.Draw(edge).rounded_rectangle(box, wr * K, outline=WELL_EDGE, width=K)
        image = Image.alpha_composite(image, edge)
    d = ImageDraw.Draw(image)
    # The arrow: a 2 pt shaft (x 286-354) on whole pixels at the icons' centre line, a head
    # of two 10 pt arms at 45 degrees, round ends.
    y, x0, x1, width = APP_AT[1] * K, 286 * K, 354 * K, 2 * K
    arm = 10 * K / 2 ** 0.5
    d.rectangle((x0, y - K, x1, y + K - 1), fill=INK + (255,))
    for a, b in (((x1 - arm, y - arm), (x1, y)), ((x1 - arm, y + arm), (x1, y))):
        d.line((a, b), fill=INK + (255,), width=width)
        for p in (a, b):
            d.ellipse((p[0] - width / 2, p[1] - width / 2, p[0] + width / 2, p[1] + width / 2), fill=INK + (255,))
    # The wordmark (Space Grotesk 700, 18 pt, -4.5 % tracking, kerned by raqm): the first stem's edge
    # exactly on the wells' left edge (x 84), the baseline on a whole point (y 58).
    font = ImageFont.truetype(str(HERE / 'SpaceGrotesk-Bold.ttf'), 18 * K, layout_engine=ImageFont.Layout.RAQM)
    image = Image.alpha_composite(image, wordmark(font, K))
    return image.reduce(4).convert('RGB')


def ink_left(glyph):
    """The first column where an L image's ink is at least half covered: the stem's edge."""
    return glyph.point(lambda v: 255 if v >= 128 else 0).getbbox()[0]


def output(layer):
    """The ink an L layer leaves in the output: reduced by 4, every touched pixel."""
    return layer.reduce(4).point(lambda v: 255 if v > 10 else 0)


def wordmark(font, K, word='Email', stem_x=84, baseline=58):
    """The word as one layer at 4x the output. The first stem's edge lands on `stem_x`, and every
    glyph starts at the same sub-pixel phase, so the stems stay crisp at 1x; where letters close their gap, the next
    one moves right by whole pixels until one clear column is left between them."""
    w, h = WINDOW[0] * K, WINDOW[1] * K
    box = (0, 0, 200 * K, (baseline + 16) * K)  # the word's area: work there, then place it
    bw, bh = box[2], box[3]
    track = -0.045 * 18 * K
    step = 4  # one output pixel (the image is reduced by 4)

    def glyph_at(ch, x):
        g = Image.new('L', (bw, bh), 0)
        ImageDraw.Draw(g).text((x, baseline * K), ch, font=font, fill=255, anchor='ls')
        return g

    x = stem_x * K - ink_left(glyph_at(word[0], 0))
    phase = x % step  # every glyph keeps the stem's sub-pixel phase, so all stems stay crisp
    layer = Image.new('L', (bw, bh), 0)
    for i, ch in enumerate(word):
        glyph = glyph_at(ch, x)
        if i:
            # In output pixels: the word so far, one pixel wider, must not touch the new glyph.
            near = output(layer).filter(ImageFilter.MaxFilter(3))
            while ImageChops.multiply(near, output(glyph)).getbbox():
                x += step
                glyph = glyph_at(ch, x)
            # One step back if the word still keeps its clear column (rounding can leave two).
            back = glyph_at(ch, x - step)
            if not ImageChops.multiply(near, output(back)).getbbox():
                x, glyph = x - step, back
        layer = ImageChops.lighter(layer, glyph)
        if i + 1 < len(word):
            pair = word[i:i + 2]
            advance = font.getlength(pair, features=['kern']) - font.getlength(word[i + 1], features=['kern']) + track
            x = round((x + advance - phase) / step) * step + phase
    full = Image.new('L', (w, h), 0)
    full.paste(layer, (0, 0))
    layer = full
    ink = Image.new('RGBA', (w, h), INK + (0,))
    ink.putalpha(layer)
    return ink


def main():
    srgb = ImageCms.ImageCmsProfile(ImageCms.createProfile('sRGB')).tobytes()
    draw(1).save(HERE / 'background.png', icc_profile=srgb)
    draw(2).save(HERE / 'background@2x.png', icc_profile=srgb)
    print('ok')


if __name__ == '__main__':
    main()
