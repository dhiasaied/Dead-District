"""Paints the tileable PBR textures, sprites and signs of DEAD DISTRICT.

Everything is generated from noise, so the images are original and free of
third-party rights. Usage: python tool/bake_textures.py [names]
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "textures")
FONT = os.path.join(HERE, "..", "assets", "fonts", "SofiaSansExtraCondensed.ttf")
N = 512


def tile_noise(freq, seed, n=None, fy=None):
    """Value noise that repeats over the tile."""
    n = n or N
    fy = fy or freq
    g = np.random.default_rng(seed).random((fy, freq))
    x, y = np.arange(n) / n * freq, np.arange(n) / n * fy
    ix, iy = x.astype(int), y.astype(int)
    u, w = x - ix, y - iy
    u, w = u * u * (3 - 2 * u), w * w * (3 - 2 * w)
    a, b = g[iy][:, ix], g[iy][:, (ix + 1) % freq]
    c, d = g[(iy + 1) % fy][:, ix], g[(iy + 1) % fy][:, (ix + 1) % freq]
    return (a * (1 - u) + b * u) * (1 - w[:, None]) + (c * (1 - u) + d * u) * w[:, None]


def fbm(freq, seed, octaves=5):
    out, amp = 0, .5
    for o in range(octaves):
        out = out + amp * tile_noise(min(freq * 2 ** o, N // 2), seed + o)
        amp /= 2
    return out / (1 - .5 ** octaves)


def cracks(cells, seed, width=.035):
    """Distance to the border between random cells, tileable, warped by noise."""
    rng = np.random.default_rng(seed)
    pts = (np.stack(np.meshgrid(np.arange(cells), np.arange(cells)), -1).reshape(-1, 2) + rng.random((cells * cells, 2))) / cells
    yy, xx = np.mgrid[0:N, 0:N] / N
    xx = xx + (fbm(8, seed + 50) - .5) * .09
    yy = yy + (fbm(8, seed + 60) - .5) * .09
    d1, d2 = np.full((N, N), 9.), np.full((N, N), 9.)
    for px, py in pts:
        dx, dy = np.abs(xx - px) % 1, np.abs(yy - py) % 1
        d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy)) * cells
        d2 = np.where(d < d1, d1, np.minimum(d2, d))
        d1 = np.minimum(d1, d)
    mask = np.clip((fbm(4, seed + 70) - .42) * 5, 0, 1)
    return np.clip(1 - (d2 - d1) / width, 0, 1) * mask


def bubbles(count, seed, least=.0012, most=.0045, power=5):
    """Round spots of many sizes, tileable."""
    rng, out = np.random.default_rng(seed), np.zeros((N, N))
    for x, y, s in rng.random((count, 3)):
        r = (least + most * s ** power) * N
        k = int(r) + 2
        yy, xx = np.mgrid[-k:k + 1, -k:k + 1]
        cx, cy = int(x * N), int(y * N)
        at = np.ix_((cy + np.arange(-k, k + 1)) % N, (cx + np.arange(-k, k + 1)) % N)
        out[at] = np.maximum(out[at], np.clip(r - np.hypot(xx, yy) + .5, 0, 1))
    return out


def hexa(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255


def mix(a, b, t):
    return a * (1 - t[..., None]) + b * t[..., None]


def save(name, arr):
    Image.fromarray((np.clip(arr, 0, 1) * 255 + .5).astype("u1")).save(os.path.join(OUT, name + ".png"), optimize=True)


def surface(name, color, height, rough, metal=None, strength=3.0):
    """Colour, normal and occlusion/roughness/metal maps from a height field."""
    strength = strength * N / 512  # the same slopes at any resolution
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.stack([-dx, dy, np.ones_like(dx) * .25], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    save(name + "_color", color)
    save(name + "_normal", n * .5 + .5)
    save(name + "_orm", np.stack([np.ones_like(rough), rough, np.zeros_like(rough) if metal is None else metal], -1))


def asphalt():
    grain, big, crack = tile_noise(256, 1), fbm(3, 2), cracks(4, 3, .026)
    # Pale chips of gravel in dark tar, worn along the wheel tracks.
    stone = bubbles(9000, 5, .0011, .0028, 3) * (.25 + .75 * tile_noise(12, 6)) * (.4 + .6 * tile_noise(128, 7))
    puddle = np.clip((fbm(2, 9, 5) - .64) * 14, 0, 1)
    damp = np.clip((fbm(2, 9, 5) - .50) * 6, 0, 1)
    c = mix(hexa("#303236"), hexa("#4d4d4b"), np.clip(big * .9 + grain * .4 - .3, 0, 1))
    c = mix(c, hexa("#85827a"), stone * .55)
    c = mix(c, hexa("#0e0e10"), crack * .95) * (1 - .42 * damp[..., None])
    h = (grain * .05 + stone * .09 + big * .2 - crack * .35) * (1 - puddle) + .1 * puddle
    surface("asphalt", c, h, np.clip(.90 - .16 * damp - .56 * puddle + crack * .1, .05, 1))


def concrete():
    big, fine, crack = fbm(3, 11), fbm(48, 12, 3), cracks(3, 13, .022)
    streak = tile_noise(48, 14, fy=2) * tile_noise(6, 15)
    c = mix(hexa("#8b8a86"), hexa("#55575a"), np.clip(big * 1.5 - .35, 0, 1))
    c = mix(c, hexa("#3a332c"), np.clip(streak * 1.5 - .35, 0, 1) * .75) * (.86 + .28 * fine[..., None])
    c = mix(c, hexa("#222222"), crack * .85)
    pits = bubbles(260, 16)
    # Joints of the formwork: two boards up, two across, and their bolt holes.
    yy, xx = np.mgrid[0:N, 0:N] / N
    joint = np.clip(1 - np.minimum(np.abs(xx * 2 % 1 - .5), np.abs(yy * 2 % 1 - .5)) / .008, 0, 1)
    bolt = np.clip(1.6 - np.hypot(xx * 4 % 1 - .5, yy * 4 % 1 - .5) / .022, 0, 1)
    seam = np.maximum(joint * .7, bolt)
    c = c * (1 - .4 * pits[..., None]) * (1 - .5 * seam[..., None])
    surface("concrete", c, big * .2 + fine * .12 - crack * .4 - pits * .3 - seam * .28, .86 - .12 * big)


def brick():
    yy, xx = np.mgrid[0:N, 0:N] / N
    rows, cols = 16, 8
    r = np.floor(yy * rows)
    sx = xx * cols + (r % 2) * .5
    fx, fy = sx % 1, yy * rows % 1
    edge = np.minimum(np.minimum(fx, 1 - fx) * 2, np.minimum(fy, 1 - fy))
    body = np.clip((edge - .06 - .05 * fbm(32, 21, 3)) * 14, 0, 1)
    tone = np.random.default_rng(5).random((rows, cols))[r.astype(int), np.floor(sx).astype(int) % cols]
    c = mix(hexa("#6e4436"), hexa("#8c6350"), tone) * (.70 + .6 * fbm(24, 22, 4)[..., None])
    c = mix(hexa("#6b675f"), c, body)
    c = mix(c, hexa("#2a2725"), np.clip(fbm(3, 23) * 2.2 - 1.05, 0, 1) * .8)
    surface("brick", c, body * .4 + fbm(40, 24, 3) * .15, .9 - .08 * body)


def metal():
    rust = np.clip((fbm(4, 31) - .47) * 6, 0, 1)
    grain = fbm(64, 32, 3)
    c = mix(np.ones(3) * .80, np.ones(3) * .62, grain)  # neutral: tinted per object
    rc = mix(hexa("#3d2013"), hexa("#8a4a22"), np.clip(fbm(24, 33) * 1.6 - .3, 0, 1))
    c = c * (1 - rust[..., None]) + rc * rust[..., None]
    surface("metal", c, rust * .15 + grain * .08 * rust, .42 + .48 * rust, .80 * (1 - rust))


def windows():
    """A façade bay: 4 x 4 windows, dark glass, some broken, some boarded up."""
    rng = np.random.default_rng(8)
    col, emi = np.zeros((N, N, 3)), np.zeros((N, N, 3))
    alpha, rough = np.zeros((N, N)), np.full((N, N), .85)
    s = N // 4
    yy, xx = np.mgrid[0:s, 0:s] / s
    for i in range(4):
        for j in range(4):
            c = np.repeat(np.repeat((hexa("#141a22") * (.6 + .9 * (1 - yy))[..., None]), 1, 1), 1, 1)
            ro = np.full((s, s), .12)
            e = np.zeros((s, s, 3))
            k = rng.random()
            if k < .40:  # broken pane: jagged hole
                a = np.arctan2(yy - .5, xx - .5)
                rad = .26 + .10 * np.sin(a * 5 + rng.random() * 6) + .06 * np.sin(a * 13 + rng.random() * 6)
                hole = np.hypot(xx - .5, yy - .5) < rad
                c[hole], ro[hole] = hexa("#050506"), .95
                rim = np.abs(np.hypot(xx - .5, yy - .5) - rad) < .012
                c[rim] = hexa("#7d8c96")
            elif k < .60:  # planks
                for q in range(3):
                    cy = .22 + q * .28 + rng.uniform(-.03, .03)
                    m = np.abs(yy - cy - (xx - .5) * rng.uniform(-.15, .15)) < .085
                    c[m] = (hexa("#6a4f36") * (.7 + .5 * tile_noise(4, 80 + q, s, 60))[..., None])[m]
                    ro[m] = .9
            elif k < .70:  # somebody left a light on
                c[:] = hexa("#3a2a14")
                e[:] = hexa("#ffb45c") * (np.clip(1.1 - np.hypot(xx - .5, yy - .3), 0, 1) ** 2)[..., None]
            frame = (np.minimum(np.minimum(xx, 1 - xx), np.minimum(yy, 1 - yy)) < .07) | (np.abs(xx - .5) < .018) & (k >= .4)
            c[frame], ro[frame], e[frame] = hexa("#2c2d2e"), .7, 0
            ys, xs = slice(i * s, (i + 1) * s), slice(j * s, (j + 1) * s)
            col[ys, xs], rough[ys, xs], emi[ys, xs] = c, ro, e
    save("windows_color", col)
    save("windows_emissive", emi)
    save("windows_orm", np.stack([np.ones_like(rough), rough, alpha], -1))


def tiles():
    """Glazed wall tiles, 8 x 8 per repeat: yellowed, chipped, a few missing."""
    rng = np.random.default_rng(41)
    yy, xx = np.mgrid[0:N, 0:N] / N * 8
    fx, fy = xx % 1, yy % 1
    ix, iy = xx.astype(int), yy.astype(int)
    edge = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy))
    body = np.clip((edge - .025) * 40, 0, 1)
    gone = (rng.random((8, 8)) < .07)[iy, ix]
    body = np.where(gone, 0, body)
    tone = rng.random((8, 8))[iy, ix]
    grime = np.clip(fbm(3, 42) * 2.0 - .75, 0, 1)
    c = mix(hexa("#c9cdc6"), hexa("#aeb5ae"), tone)
    c = mix(c, hexa("#8b7f63"), grime * .55)
    c = mix(hexa("#4b4a45"), c, body) * (.88 + .2 * fbm(32, 43, 3)[..., None])
    crack = cracks(3, 44, .02)
    c = mix(c, hexa("#2b2a27"), crack * .7)
    surface("tile", c, body * .35 + tone * .04 * body - crack * .2, np.clip(.24 + .5 * (1 - body) + grime * .35, .1, 1))


def rib():
    """Trapezoidal sheet metal, 8 ribs per repeat, streaked with rust."""
    yy, xx = np.mgrid[0:N, 0:N] / N
    wave = np.abs((xx * 8) % 1 - .5) * 2
    h = np.clip((wave - .28) * 4, 0, 1)
    run = tile_noise(64, 51, fy=2) * tile_noise(8, 52)
    rust = np.clip((fbm(4, 53) - .52) * 6 + run * .8 - .25, 0, 1)
    c = np.ones((N, N, 3)) * (.66 + .16 * h)[..., None] * (.9 + .2 * fbm(48, 54, 3)[..., None])
    rc = mix(hexa("#3d2013"), hexa("#7a4422"), fbm(24, 55))
    surface("rib", c * (1 - rust[..., None]) + rc * rust[..., None], h * .55 + rust * .04, .46 + .44 * rust, .55 * (1 - rust), strength=4)


def water():
    """Ripples for flooded floors and the sea: a normal map only."""
    h = fbm(5, 56, 4) * .6 + fbm(13, 57, 3) * .25
    dx, dy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 5, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 5
    n = np.stack([-dx, dy, np.ones_like(dx) * .25], -1)
    save("water_normal", n / np.linalg.norm(n, axis=-1, keepdims=True) * .5 + .5)


def board():
    """Every sign of levels 2 to 6 in one picture, 4 columns by 8 rows."""
    w, h = 256, 128
    img = Image.new("RGB", (w * 4, h * 8), "#000000")
    d = ImageDraw.Draw(img)
    cells = [
        ("NORTH HOSPITAL", "#f2efe6", "#27506b"), ("EMERGENCY  >", "#f2efe6", "#9c2a20"), ("EXIT", "#eaf5ea", "#1d6b3e"), ("WARD A", "#27506b", "#dcdccf"),
        ("WARD B", "#27506b", "#dcdccf"), ("GENERATOR", "#17120c", "#d8a21c"), ("SURGERY", "#27506b", "#dcdccf"), ("<  EXIT", "#eaf5ea", "#1d6b3e"),
        ("CANAL", "#f2efe6", "#1c2f55"), ("ARSENAL", "#f2efe6", "#1c2f55"), ("LINE 3", "#17120c", "#e0a52a"), ("DO NOT CROSS", "#17120c", "#d8a21c"),
        ("COVERED MARKET", "#f7eed8", "#6d2b22"), ("FRUIT", "#f7eed8", "#3e6330"), ("FISH", "#f7eed8", "#2a5670"), ("BREAD", "#4a2a12", "#e2bf7c"),
        ("EVACUATION", "#17120c", "#d8a21c"), ("TOXIC  KEEP OUT", "#17120c", "#b9cc3a"), ("VALVE 1", "#f2efe6", "#a32a1c"), ("VALVE 2", "#f2efe6", "#a32a1c"),
        ("VALVE 3", "#f2efe6", "#a32a1c"), ("VALVE 4", "#f2efe6", "#a32a1c"), ("NORTH GATE", "#f2efe6", "#1d3b2c"), ("TANK 12", "#2a2c2e", "#c9cac4"),
        ("DOCK 6", "#f2efe6", "#1c2f55"), ("SIGNAL LAMP", "#17120c", "#d8a21c"), ("CUSTOMS", "#f2efe6", "#444c52"), ("ALBATROSS", "#f2efe6", "#7a241b"),
        ("PUMP ROOM", "#17120c", "#d8a21c"), ("TICKETS", "#f2efe6", "#1c2f55"), ("SPICES", "#f7eed8", "#a3541f"), ("QUARANTINE", "#17120c", "#d8a21c"),
    ]
    for i, (text, fg, bg) in enumerate(cells):
        x, y = i % 4 * w, i // 4 * h
        d.rectangle([x, y, x + w, y + h], fill=bg)
        d.rectangle([x + 7, y + 7, x + w - 8, y + h - 8], outline=fg, width=3)
        size = 96
        while d.textlength(text, font=font(size, 750)) > w - 44:
            size -= 2
        d.text((x + w / 2, y + h / 2 + 1), text, font=font(size, 750), fill=fg, anchor="mm")
    a = np.asarray(img) / 255
    wear = np.asarray(Image.fromarray((np.clip((fbm(12, 58) - .56) * 6, 0, 1) * 255).astype("u1")).resize(img.size)) / 255
    save("board", mix(a, hexa("#2c241e"), wear * .5))


def clouds():
    a = np.clip((fbm(3, 61, 6) - .36) * 2.6, 0, 1)
    lum = .45 + .55 * np.clip(fbm(4, 66, 5) * 1.5 - .2, 0, 1)
    save("clouds", np.dstack([lum, lum, lum, a]))


def sprites():
    n = 128
    yy, xx = np.mgrid[0:n, 0:n] / (n - 1) * 2 - 1
    r = np.hypot(xx, yy)
    noise = Image.fromarray((fbm(4, 41, 5) * 255).astype("u1")).resize((n, n))
    puff = np.clip(1 - r, 0, 1) ** 1.2 * np.clip(np.asarray(noise) / 255 * 2.4 - .5, 0, 1)
    white = np.ones((n, n, 3))
    save("smoke", np.dstack([white, puff]))
    save("glow", np.dstack([white, np.clip(1 - r, 0, 1) ** 2.4]))
    save("drop", np.dstack([white, np.clip(1 - np.abs(xx) * 9, 0, 1) * np.clip(1 - np.abs(yy), 0, 1)]))
    # A cone of light in wet air: narrow under the lamp, lost before the ground.
    n = 256
    yy, xx = np.mgrid[0:n, 0:n] / (n - 1)
    across = np.abs(xx - .5) / (.03 + .40 * yy)
    save("beam", np.dstack([np.ones((n, n, 3)), np.clip(1 - across, 0, 1) ** 1.3 * np.clip(yy * 14, 0, 1) * (1 - yy) ** 1.5]))
    # Ivy: overlapping leaves on a transparent ground.
    img = Image.new("RGBA", (256, 256), (34, 48, 22, 0))
    d, rng = ImageDraw.Draw(img), np.random.default_rng(4)
    for _ in range(170):
        a, rad = rng.uniform(0, 6.28), 118 * np.sqrt(rng.random())
        x, y, s, t = 128 + rad * np.cos(a), 128 + rad * np.sin(a), rng.uniform(9, 17), rng.uniform(0, 6.28)
        if rad + s > 124:
            continue
        g = rng.uniform(.55, 1.25)
        pts = [(x + s * q * np.cos(t + u), y + s * q * np.sin(t + u)) for u, q in ((0, 1.25), (.6, .72), (1.1, .95), (2.2, .6), (3.14, .5), (4.08, .6), (5.18, .95), (5.68, .72))]
        d.polygon(pts, fill=(int(52 * g), int(78 * g), int(34 * g), 255))
        d.line([(x - s * .4 * np.cos(t), y - s * .4 * np.sin(t)), pts[0]], fill=(int(96 * g), int(118 * g), int(66 * g), 255), width=1)
    img.save(os.path.join(OUT, "ivy.png"), optimize=True)
    # Torn-paint stroke behind titles.
    w, h = 1024, 200
    yy, xx = np.mgrid[0:h, 0:w]
    bristle = np.repeat(np.random.default_rng(6).random(h)[:, None], w, 1)
    rag = np.asarray(Image.fromarray((fbm(6, 71) * 255).astype("u1")).resize((w, h))) / 255
    left, right = 20 + bristle * 70 + rag * 60, w - 20 - np.roll(bristle, 9, 0) * 120 - rag * 90
    edge = 14 + rag * 34
    a = np.clip((xx - left) / 14, 0, 1) * np.clip((right - xx) / 26, 0, 1) * np.clip((yy - edge) / 5, 0, 1) * np.clip((h - edge - yy) / 5, 0, 1)
    a *= np.clip(1.5 - bristle * .9 * np.clip((xx / w - .55) * 3, 0, 1), 0, 1)
    save("stroke", np.dstack([np.ones((h, w, 3)), a]))


def font(size, weight=800):
    f = ImageFont.truetype(FONT, size)
    f.set_variation_by_axes([weight])
    return f


def sign(name, text, size, fg, bg, weather=.55, border=None):
    w, h = size
    img = Image.new("RGB", size, bg)
    d = ImageDraw.Draw(img)
    fs = h
    while fs > 8:
        f = font(fs)
        b = d.multiline_textbbox((0, 0), text, font=f, align="center", spacing=2)
        if b[2] - b[0] < w * .86 and b[3] - b[1] < h * .74:
            break
        fs -= 2
    if border:
        d.rectangle([6, 6, w - 7, h - 7], outline=border, width=6)
    d.multiline_text(((w - b[2] - b[0]) / 2, (h - b[3] - b[1]) / 2), text, font=f, fill=fg, align="center", spacing=2)
    a = np.asarray(img) / 255
    wear = np.asarray(Image.fromarray((np.clip((fbm(6, len(text) + 90) - .52) * 6, 0, 1) * 255).astype("u1")).resize(size)) / 255
    save(name, mix(a, hexa("#2c241e"), wear * weather))


def signs():
    sign("sign_hotel", "HOTEL", (512, 160), "#ffffff", "#000000", .0)
    sign("sign_pharmacy", "PHARMACY", (512, 128), "#ffffff", "#000000", .0)
    sign("sign_shelter", "SHELTER 07", (512, 128), "#f2efe6", "#1d3b2c", .5, "#f2efe6")
    sign("sign_quarantine", "QUARANTINE\nNO ENTRY", (512, 320), "#17120c", "#d8a21c", .7, "#17120c")
    sign("sign_exit", "DISTRICT 07  >", (512, 160), "#f0f0ea", "#1f5140", .6, "#f0f0ea")
    n = 256  # hazard stripes for barriers
    yy, xx = np.mgrid[0:n, 0:n]
    s = ((xx + yy) // 64 % 2).astype(float)
    c = mix(hexa("#c9c4b8"), hexa("#a32a1c"), s)
    save("hazard", mix(c, hexa("#3b2f27"), np.clip((fbm(6, 95)[:n, :n] - .5) * 5, 0, 1) * .8))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    jobs = [asphalt, concrete, brick, metal, windows, tiles, rib, water, clouds, sprites, signs, board]
    for job in [j for j in jobs if j.__name__ in sys.argv[1:]] or jobs:
        N = 1024 if job in (asphalt, concrete, brick) else 512  # the three seen from closest
        job()
    print("textures:", sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT)) // 1024, "KB")
