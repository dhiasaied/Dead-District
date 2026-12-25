"""Draws the DEAD DISTRICT logo: worn capitals over a black brush stroke.

python tool/bake_logo.py
Writes docs/logo/dead-district-logo.png (2400 x 1920, transparent) and the
smaller copy used by the game, assets/images/logo.png.
"""
import pathlib

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter

ROOT = pathlib.Path(__file__).resolve().parent.parent
W, H = 2400, 1920
BONE, BLOOD = (0xF4, 0xF1, 0xEE), (0xC8, 0x0F, 0x0A)
rng = np.random.default_rng(7)
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)


def noise(cx, cy):
    """Smooth noise in -1..1 with cells of cx by cy pixels."""
    small = rng.standard_normal((int(H / cy) + 4, int(W / cx) + 4)).astype(np.float32)
    big = Image.fromarray(small).resize((W, H), Image.BICUBIC, box=(1, 1, 1 + W / cx, 1 + H / cy))
    return np.clip(np.asarray(big) / 2, -1, 1)


def fractal(cell, octaves=4):
    return sum(noise(cell / 2**i, cell / 2**i) * .55**i for i in range(octaves))


def soft(v, edge=.02):
    return np.clip(v / edge + .5, 0, 1)


def draw_mask(paint):
    im = Image.new('L', (W, H), 0)
    paint(ImageDraw.Draw(im))
    return np.asarray(im, np.float32) / 255


# ---- Brush ------------------------------------------------------------------
def stroke(cy, half, left, right, tilt, dry):
    y = yy - cy - (xx - W / 2) * tilt - noise(900, 4000) * 22
    edge = half * (1 + .10 * noise(70, 5000) + .07 * noise(16, 5000))
    body = 1 - np.abs(y) / edge
    hair = noise(1500, 7) * .6 + noise(700, 18) * .5  # bristles
    ends = np.minimum(xx - left, right - xx) / 260 + hair * .62
    ends = np.minimum(ends, np.minimum(xx, W - xx) / 40 - 1)
    return np.minimum(soft(body + .10 * hair, .03), soft(ends, .12)) * soft(1.25 - dry + hair + noise(260, 90) * .5, .12)


brush = np.zeros((H, W), np.float32)
for s in [(335, 215, 250, 2150, -.022, .2), (700, 270, 120, 2300, -.03, 0), (1130, 290, 190, 2240, -.014, 0), (1510, 235, 130, 2190, -.034, .1), (930, 420, 230, 2180, -.02, 0)]:
    brush = np.maximum(brush, stroke(*s))


def splatter(d):
    for _ in range(420):
        side = rng.random()
        if side < .7:  # thrown off the two ends
            x = 200 - rng.exponential(75) if rng.random() < .5 else W - 200 + rng.exponential(75)
            y = rng.uniform(180, H - 170)
        else:
            x, y = rng.uniform(150, W - 150), (110 - rng.normal(0, 36) if rng.random() < .5 else H - 120 + rng.normal(0, 40))
        r = min(2 + rng.pareto(1.7) * 3.2, 25)
        k = rng.uniform(1, 1.35)
        if r * k < min(x, y, W - x, H - y):
            d.ellipse([x - r * k, y - r, x + r * k, y + r], fill=255)


drops = gaussian_filter(draw_mask(splatter), 4)
brush = np.maximum(brush, soft(drops - .45 + fractal(40, 2) * .12, .15))
brush *= soft(.93 - np.abs(noise(1100, 5) + .12), .06) * .6 + .4 * (brush > .5)


# ---- Letters ----------------------------------------------------------------
def word(text, box):
    font = ImageFont.truetype(str(ROOT / 'assets/fonts/SofiaSansExtraCondensed.ttf'), 1200)
    font.set_variation_by_axes([900])
    l, t, r, b = font.getbbox(text)
    im = Image.new('L', (r - l, b - t), 0)
    ImageDraw.Draw(im).text((-l, -t), text, font=font, fill=255)
    x0, y0, x1, y1 = box
    out = Image.new('L', (W, H), 0)
    out.paste(im.resize((x1 - x0, y1 - y0), Image.LANCZOS), (x0, y0))
    return np.asarray(out, np.float32) / 255


def cracks(d):
    def walk(x, y, a, width, left):
        while left > 0 and width > 1.2:
            step = rng.uniform(14, 40)
            nx, ny = x + np.cos(a) * step, y + np.sin(a) * step
            d.line([x, y, nx, ny], fill=255, width=int(round(width)))
            if rng.random() < .13:
                walk(nx, ny, a + rng.choice([-1, 1]) * rng.uniform(.5, 1.1), width * .65, left * .5)
            x, y, a, width, left = nx, ny, a + rng.normal(0, .42), width * .965, left - step

    for x, y, a in [(330, 200, 1.2), (760, 960, -1.1), (1130, 190, 1.7), (1500, 960, -1.9), (2090, 250, 1.9), (420, 1690, -1.4), (930, 1060, 1.3), (1290, 1700, -1.2), (1720, 1060, 1.8), (2130, 1690, -1.7)]:
        walk(x, y, a, rng.uniform(8, 13), rng.uniform(330, 620))


def scratches(d):
    for _ in range(120):
        x, y, n = rng.uniform(100, W - 100), rng.uniform(120, H - 120), rng.uniform(60, 520)
        a = rng.normal(-.16, .10) if rng.random() < .75 else rng.uniform(1.1, 1.9)
        d.line([x, y, x + np.cos(a) * n, y + np.sin(a) * n], fill=255, width=int(rng.choice([2, 2, 3, 4, 6])))


crack = draw_mask(cracks)
scratch = draw_mask(scratches) * soft(noise(120, 120) + .25, .2)
rough = (fractal(60, 5) * .24 + fractal(7, 2) * .16) * np.clip(.55 + noise(170, 170) * 1.3, .15, 1.5)
chips = fractal(150, 6)
grit = fractal(14, 3)
wear = np.maximum.reduce([soft(chips - 1.14 + grit * .22, .06), soft(grit - 1.22 + chips * .30, .08), crack, scratch * .9])


def worn(mask):
    near = gaussian_filter(mask, 7)
    return soft(near - .5 + rough, .10) * (near > .03) * (1 - wear)


dead = worn(word('DEAD', (215, 170, 2185, 960)))
district = worn(word('DISTRICT', (215, 1030, 2185, 1720)))

# ---- Colours ----------------------------------------------------------------
rgb = np.zeros((H, W, 3), np.float32)
# Dry bristles leave charcoal streaks, so the stroke is still felt on black.
streak = np.clip(noise(1300, 6) * .7 + noise(500, 14) * .5 - .22, 0, 1) * 62 + 6
rgb += streak[..., None]
grime = np.clip(fractal(210, 5) * .55 + grit * .16 - .10, 0, 1)
for mask, colour, dirt in ((dead, BONE, .34), (district, BLOOD, .52)):
    c = np.array(colour, np.float32) * (1 - dirt * grime[..., None])
    rgb = rgb * (1 - mask[..., None]) + c * mask[..., None]
alpha = np.maximum.reduce([brush, dead, district])

out = Image.fromarray(np.dstack([np.clip(rgb, 0, 255), alpha * 255]).round().astype(np.uint8), 'RGBA')
(ROOT / 'docs/logo').mkdir(parents=True, exist_ok=True)
(ROOT / 'assets/images').mkdir(parents=True, exist_ok=True)
out.save(ROOT / 'docs/logo/dead-district-logo.png', optimize=True)
out.resize((1080, 864), Image.LANCZOS).save(ROOT / 'assets/images/logo.png', optimize=True)
