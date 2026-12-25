"""Sculpts and rigs the original DEAD DISTRICT characters into assets/models.

Usage: python tool/bake_characters.py [survivor|zombie|runner|brute|screamer|blind|stalker|dog|civilian1|pistol ...]
"""
import os
import sys

import numpy as np

from sdf_mesh import *  # noqa: F403 - small in-repo toolkit

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "models")

# Skeleton: name, parent, bind position. Characters face +Z, so .L is +X.
SHO, ELB, WRI = v(.185, 1.44, -.01), v(.371, 1.218, -.01), v(.538, 1.019, .0)
HIP, KNE, ANK = v(.095, .94, 0), v(.102, .51, .008), v(.106, .09, -.02)
FLIP = v(-1, 1, 1)
JOINTS = [
    ("hips", -1, v(0, .98, 0)), ("spine", 0, v(0, 1.10, 0)), ("chest", 1, v(0, 1.28, 0)),
    ("neck", 2, v(0, 1.50, -.01)), ("head", 3, v(0, 1.57, 0)),
    ("upperArm.L", 2, SHO), ("foreArm.L", 5, ELB), ("hand.L", 6, WRI),
    ("upperArm.R", 2, SHO * FLIP), ("foreArm.R", 8, ELB * FLIP), ("hand.R", 9, WRI * FLIP),
    ("thigh.L", 0, HIP), ("shin.L", 11, KNE), ("foot.L", 12, ANK),
    ("thigh.R", 0, HIP * FLIP), ("shin.R", 14, KNE * FLIP), ("foot.R", 15, ANK * FLIP),
]
IDX = {n: i for i, (n, _, _) in enumerate(JOINTS)}
ARM = (WRI - ELB) / np.linalg.norm(WRI - ELB)
BONES = {
    "hips": (v(0, .93, 0), v(0, 1.06, 0)), "spine": (v(0, 1.10, 0), v(0, 1.22, 0)),
    "chest": (v(0, 1.28, 0), v(0, 1.45, 0)), "neck": (v(0, 1.50, -.01), v(0, 1.55, 0)), "head": (v(0, 1.60, 0), v(0, 1.75, 0)),
}
for s, m in (("L", v(1, 1, 1)), ("R", FLIP)):
    BONES |= {
        f"upperArm.{s}": (SHO * m, ELB * m), f"foreArm.{s}": (ELB * m, WRI * m), f"hand.{s}": (WRI * m, (WRI + ARM * .1) * m),
        f"thigh.{s}": (HIP * m, KNE * m), f"shin.{s}": (KNE * m, ANK * m), f"foot.{s}": (ANK * m, (ANK + v(0, -.04, .14)) * m),
    }


def weights(pos, groups, owner, only=None, soft=.022):
    d = np.full((len(pos), len(JOINTS)), 9.0)
    for n, (a, b) in BONES.items():
        if only and n not in only:
            continue
        d[:, IDX[n]] = capsule(a, b, 0)(pos)
        if n.endswith(".L"):
            d[pos[:, 0] < -.005, IDX[n]] = 9
        if n.endswith(".R"):
            d[pos[:, 0] > .005, IDX[n]] = 9
    w = np.exp(-(d - d.min(1, keepdims=True)) / soft)
    for i, g in enumerate(groups):
        if g.joint:
            m = owner == i
            w[m] = 0
            if isinstance(g.joint, str):
                w[m, IDX[g.joint]] = 1
            else:  # mirrored gear: pick the side the vertex is on
                w[np.nonzero(m)[0], np.where(pos[m, 0] > 0, IDX[g.joint[0]], IDX[g.joint[1]])] = 1
    top = np.argsort(-w, axis=1)[:, :4]
    tw = np.take_along_axis(w, top, 1)
    tw[tw < .02] = 0
    top[tw == 0] = 0
    return top, tw / tw.sum(1, keepdims=True)


def part(groups, lo, hi, cell, only=None, material="body", ao=.05, soft=.022):
    pos, nrm, tri = polygonise(groups, lo, hi, cell)
    col, owner = shade(groups, pos, nrm, ao)
    jnt, wgt = weights(pos, groups, owner, only, soft)
    return dict(pos=pos, nrm=nrm, col=col, tri=tri, material=material, jnt=jnt, wgt=wgt)


def flipped(p):
    """The same part on the other side of the body."""
    swap = np.arange(len(JOINTS))
    for n, i in IDX.items():
        if n.endswith(".L"):
            r = IDX[n[:-1] + "R"]
            swap[i], swap[r] = r, i
    return dict(p, pos=p["pos"] * FLIP, nrm=p["nrm"] * FLIP, tri=p["tri"][:, ::-1], jnt=swap[p["jnt"]])


def grime(amount, dark, freq=9, seed=3, low=0.0):
    """Tint: blotchy dirt, heavier near the ground when `low` is set."""
    dark = srgb(dark)

    def f(p, c):
        n = np.clip(fbm(p, freq, seed, 4) * 2.4 + amount + low * np.clip(.7 - p[:, 1], 0, .7), 0, 1)[:, None]
        g = 1 + .16 * noise(p, 55, seed + 5)[:, None]
        return (c * (1 - n) + dark * n) * g

    return f


def folds(p, amp=.006, freq=(16, 7, 16), seed=1):
    return amp * fbm(p, freq, seed, 3) * 1.6


# --- shared anatomy --------------------------------------------------------
def head_shape(gaunt):
    skull = ellipsoid((0, 1.690, -.008), (.077, .100, .098))
    jaw = ellipsoid((0, 1.600 - .012 * gaunt, .022), (.054 - .004 * gaunt, .060 + .008 * gaunt, .062))
    cheek = mirror(ellipsoid((.042, 1.640, .050), (.026, .022, .030)))
    brow = capsule((-.036, 1.698, .080), (.036, 1.698, .080), .013)
    nose = smooth(capsule((0, 1.682, .090), (0, 1.646, .108), .008, .013), mirror(ellipsoid((.011, 1.642, .098), (.009, .008, .011))), k=.01)
    base = smooth(smooth(skull, jaw, cheek, k=.045), brow, nose, k=.018)
    sockets = mirror(ellipsoid((.031, 1.676, .098), (.019 + .003 * gaunt, .012 + .004 * gaunt, .020 + .004 * gaunt)))
    base = carve(base, sockets, .012)
    if gaunt:
        base = carve(base, mirror(ellipsoid((.066, 1.616, .052), (.024, .034, .036))), .03)
        base = carve(base, ellipsoid((0, 1.588, .088), (.026, .026, .034)), .010)
    ears = mirror(ellipsoid((.079, 1.665, -.008), (.010, .029, .017)))
    neck = capsule((0, 1.44, -.018), (0, 1.60, -.014), .054 - .013 * gaunt)
    return smooth(smooth(base, ears, k=.010), neck, k=.03)


def eyes(r=.0150):
    return mirror(ellipsoid((.031, 1.675, .076), (r, r, r)))


def hand(curl, thick=.0095, spread=.35):
    """Left hand on the bind-pose arm line; fingers bend towards the palm."""
    fwd, up = ARM, v(0, 0, 1)
    side = np.cross(fwd, up)  # palm normal, towards the body
    side /= np.linalg.norm(side)
    palm = capsule(WRI + fwd * .015, WRI + fwd * .075, .024, .030)
    flat = displace(palm, lambda p: np.maximum(np.abs((p - WRI) @ side) - .013, 0) * .9)
    fingers = []
    for i, z in enumerate((.030, .011, -.009, -.028)):
        a = WRI + fwd * .080 + up * z
        d1 = fwd * np.cos(curl * .7) - side * np.sin(curl * .7) + up * z * spread * 6
        d2 = fwd * np.cos(curl * 1.7) - side * np.sin(curl * 1.7) + up * z * spread * 6
        m = a + d1 * .036
        fingers += [capsule(a, m, thick + .001, thick), capsule(m, m + d2 * .036, thick, thick * .75)]
    t = WRI + fwd * .030 + up * .028
    t2 = t + (fwd * .6 + up * .75 - side * .3) * .034
    fingers += [capsule(t, t2, thick + .003, thick), capsule(t2, t2 + (fwd * .9 + up * .2 - side * .35) * .030, thick, thick * .8)]
    return smooth(flat, *fingers, k=.010)


def torso(w=1.0):
    return smooth(
        ellipsoid((0, 1.335, -.008), (.172 * w, .180, .112 * w)), ellipsoid((0, 1.10, 0), (.140 * w, .170, .100 * w)),
        ellipsoid((0, .965, -.005), (.152 * w, .100, .112 * w)), mirror(capsule((.06, 1.455, -.012), SHO, .052, .060)), k=.06)


def legs(a, b, c):
    return mirror(smooth(capsule(HIP + v(-.01, .02, 0), KNE, a, b), capsule(KNE, ANK, b, c), k=.03))


def boots(r=.048):
    toe = ANK + v(.012, -.035, .135)
    foot = smooth(capsule(ANK + v(0, .10, 0), ANK + v(0, -.02, 0), r + .010, r + .004), capsule(ANK + v(0, -.035, -.015), toe, r, r - .006), k=.03)
    return mirror(carve(foot, box((.1, -.1, 0), (1, .1, 1), .001), .004))


# --- survivor --------------------------------------------------------------
def survivor():
    skin, navy, olive = srgb("#b98a6b"), srgb("#262f3b"), srgb("#4a4a35")
    tan, dark, strap = srgb("#6d5f45"), srgb("#1b1c1e"), srgb("#2b2a24")
    body = torso()
    jacket = smooth(displace(body, lambda p: -.010 + folds(p) + np.maximum(0, .985 - p[:, 1]) * 1.2), mirror(displace(capsule(SHO, ELB, .064, .052), lambda p: folds(p, .007))),
                    mirror(displace(capsule(ELB, ELB + (WRI - ELB) * .42, .053, .050), lambda p: folds(p, .006))), k=.035)
    cuff = mirror(capsule(ELB + (WRI - ELB) * .38, ELB + (WRI - ELB) * .47, .054))
    vest = displace(body, lambda p: np.maximum(-.030 + folds(p, .003), np.maximum(p[:, 1] - 1.435, 1.075 - p[:, 1])))
    vest = carve(vest, mirror(capsule((.215, 1.45, -.2), (.215, 1.45, .2), .085)), .012)
    straps = mirror(displace(body, lambda p: np.maximum(-.034, np.abs(np.abs(p[:, 0]) - .095) - .022) + np.maximum(1.25 - p[:, 1], 0)))
    pouches = union(*[box((x, 1.150, .137), (.036, .050, .022), .010) for x in (-.088, 0, .088)],
                    box((.083, 1.31, .128), (.040, .036, .016), .008), box((-.090, 1.33, .126), (.020, .052, .018), .007))
    flaps = union(*[box((x, 1.186, .141), (.038, .016, .024), .007) for x in (-.088, 0, .088)])
    pack = smooth(box((0, 1.265, -.212), (.150, .205, .088), .050), box((0, 1.445, -.205), (.140, .052, .092), .040), k=.02)
    pack = displace(pack, lambda p: folds(p, .008, (14, 10, 14), 8))
    pockets = union(box((0, 1.18, -.312), (.098, .088, .034), .022), mirror(box((.165, 1.17, -.21), (.028, .090, .055), .020)))
    packstrap = union(mirror(box((.070, 1.30, -.302), (.011, .215, .010), .004)), box((0, 1.365, -.300), (.155, .010, .012), .004))
    roll = displace(capsule((-.165, 1.030, -.205), (.165, 1.030, -.205), .060), lambda p: folds(p, .006))
    rolltie = mirror(capsule((.105, 1.030, -.205), (.122, 1.030, -.205), .066))
    trousers = displace(smooth(legs(.088, .066, .058), ellipsoid((0, .955, -.004), (.150, .095, .112)), k=.04), lambda p: folds(p, .009, (13, 9, 13), 5))
    cargo = mirror(box((.180, .70, 0), (.018, .078, .052), .014))
    knee = mirror(displace(ellipsoid(KNE + v(0, .01, .040), (.056, .085, .046)), lambda p: 0 * p[:, 0]))
    belt = displace(body, lambda p: np.maximum(-.020, np.abs(p[:, 1] - 1.015) - .024))
    holster = union(box((-.190, .800, .008), (.022, .090, .045), .014), box((-.182, .905, .0), (.013, .060, .022), .008))
    hood = displace(torus((0, 1.498, -.060), .082, .042, (1.15, .85, 1)), lambda p: folds(p, .012))
    glove = mirror(capsule(WRI - ARM * .035, WRI + ARM * .012, .034, .031))
    fore = mirror(capsule(ELB, WRI, .046, .030))
    dirt = lambda s, a=.0, c="#17130f", low=.0: grime(a, c, 9, s, low)  # noqa: E731
    groups = [
        Group("fore", fore, skin, tint=dirt(4, -.1, "#4d382b")), Group("jacket", jacket, navy, tint=dirt(1, .05)), Group("cuff", cuff, navy * 1.5),
        Group("vest", vest, olive, tint=dirt(2, .1)), Group("straps", straps, strap, "chest"),
        Group("pouches", pouches, olive * 1.25, "spine", dirt(6)), Group("flaps", flaps, olive * .8, "spine"),
        Group("pack", pack, tan, "chest", dirt(7, .12)), Group("pockets", pockets, tan * .82, "chest", dirt(8, .1)),
        Group("packstrap", packstrap, strap, "chest"), Group("roll", roll, srgb("#59606a"), "chest", dirt(9)), Group("rolltie", rolltie, strap, "chest"),
        Group("trousers", trousers, srgb("#3b3a36"), tint=dirt(3, .02, "#1c1712", 1.1)), Group("cargo", cargo, srgb("#333230"), ("thigh.L", "thigh.R")),
        Group("knee", knee, dark, ("shin.L", "shin.R")), Group("belt", belt, strap, "hips"), Group("holster", holster, dark, "thigh.R"),
        Group("boots", boots(.050), srgb("#2c241d"), ("foot.L", "foot.R"), dirt(5, .1, "#4a4036")), Group("glove", glove, dark),
        Group("hood", hood, navy * .85, "chest"),
    ]
    parts = [part(groups, (-.62, -.01, -.37), (.62, 1.56, .22), .0125)]

    skull = head_shape(0)
    hair_mask = lambda p: np.maximum(1.672 - p[:, 1] - np.clip(-p[:, 2], -.03, .05) * 1.9, (p[:, 2] - .058) * .9 + (1.735 - p[:, 1]) * .55)  # noqa: E731
    hair = displace(ellipsoid((0, 1.698, -.012), (.088, .110, .110)), lambda p: folds(p, .013, (38, 14, 38), 11))
    hair = lambda p, h=hair: np.maximum(h(p), hair_mask(p))  # noqa: E731
    beard = displace(skull, lambda p: -.006 + folds(p, .004, 60, 12))
    beard = lambda p, b=beard: np.max([b(p), p[:, 1] - 1.632 + np.abs(p[:, 0]) * -.35, .012 - p[:, 2], 1.545 - p[:, 1]], axis=0)  # noqa: E731
    beard = carve(beard, ellipsoid((0, 1.613, .098), (.024, .007, .020)), .004)
    brows = mirror(capsule((.016, 1.703, .094), (.046, 1.704, .082), .0050))
    scarf = smooth(torus((0, 1.512, .000), .066, .029, (1.1, 1, 1.05)), torus((0, 1.483, .012), .080, .026, (1.1, .9, 1.05)), ellipsoid((.03, 1.45, .085), (.05, .055, .024)), k=.02)
    scarf = displace(scarf, lambda p: folds(p, .012, (30, 22, 30), 13))
    head = [
        Group("skin", skull, skin, tint=dirt(14, -.12, "#5a3a2a")), Group("eyes", eyes(), srgb("#d8d2c8"), "head", lambda p, c: np.where((np.hypot(np.abs(p[:, 0]) - .031, p[:, 1] - 1.675) < .0065)[:, None], srgb("#1a1512"), c)),
        Group("hair", hair, srgb("#1d1511"), "head", lambda p, c: c * (1 + .5 * noise(p, (90, 20, 90), 2)[:, None])),
        Group("beard", beard, srgb("#2a1c15"), "head"), Group("brows", brows, srgb("#1d1511"), "head"),
        Group("scarf", scarf, srgb("#5b5a57"), "neck", dirt(15)),
    ]
    parts.append(part(head, (-.14, 1.40, -.15), (.14, 1.83, .15), .0066, ("chest", "neck", "head"), ao=.03))
    left = hand(.95)
    tips = lambda p: ((p - WRI) @ ARM > .112)  # noqa: E731 - fingerless gloves
    hg = [Group("hand", left, dark, tint=lambda p, c: np.where(tips(p)[:, None], skin, c))]
    h = part(hg, WRI + v(-.06, -.17, -.08), WRI + v(.15, .05, .09), .0062, ("foreArm.L", "hand.L"), ao=.02, soft=.01)
    parts += [h, flipped(h)]
    write_glb(os.path.join(OUT, "survivor.glb"), parts, {"body": pbr("body", .82)}, JOINTS, "survivor")


# --- standard infected -----------------------------------------------------
def zombie(name="zombie", scale=1.0):
    skin, shirt, jeans = srgb("#8f9281"), srgb("#a89d86"), srgb("#3c3a37")
    body = torso(.92)
    flesh = smooth(displace(body, lambda p: .012 + 0 * p[:, 0]), mirror(capsule(SHO, ELB, .046, .036)), mirror(capsule(ELB, WRI, .037, .026)), k=.03)
    ribs = lambda p: .004 * np.sin(p[:, 1] * 150) * np.clip((p[:, 1] - 1.12) * 8, 0, 1) * (p[:, 1] < 1.36)  # noqa: E731
    flesh = displace(flesh, ribs)
    tear = lambda p: np.maximum(0, fbm(p, (9, 6, 9), 21, 3) - .13) * .55  # noqa: E731 - holes in the cloth
    hem = lambda p: np.maximum(0, .93 + .05 * noise(p, (22, 1, 22), 5) - p[:, 1]) * 1.2  # noqa: E731
    top = smooth(displace(body, lambda p: -.007 + folds(p, .010)), mirror(displace(capsule(SHO, ELB, .064, .062), lambda p: folds(p, .008))), k=.03)
    sleeve = lambda p: np.maximum(0, (np.abs(p[:, 0]) - .315 - .03 * noise(p, 30, 6))) * 1.1  # noqa: E731
    top = displace(top, lambda p: tear(p) + hem(p) + sleeve(p))
    collar = mirror(box((.052, 1.482, .062), (.040, .010, .022), .006, rot_z(.5) @ rot_y(.5)))
    trousers = displace(smooth(legs(.082, .064, .060), ellipsoid((0, .945, -.004), (.142, .090, .106)), k=.04), lambda p: folds(p, .011, (13, 8, 13), 25))
    rip = lambda p: np.maximum(0, .035 - np.linalg.norm((p - KNE * v(1, 1, 1) - v(0, .01, .06)) * v(1, 1.4, 1), axis=1)) * 1.6  # noqa: E731
    trousers = displace(trousers, lambda p: rip(p) + np.maximum(0, .15 + .05 * noise(p, 30, 8) - p[:, 1]) * 1.3)
    shin = mirror(smooth(capsule(KNE + v(0, .06, 0), ANK, .050, .036), k=.01))
    belt = displace(body, lambda p: np.maximum(-.004, np.abs(p[:, 1] - 1.0) - .016))

    def shirt_tint(p, c):
        c = grime(.05, "#4a4033", 7, 22)(p, c)
        stain = np.clip(fbm(p, 6, 31, 3) * 3 + .75 - np.hypot(p[:, 0] * 3.2, (p[:, 1] - 1.30) * 2.6) - (p[:, 2] < 0) * .8, 0, 1)[:, None]
        return c * (1 - stain * .85) + srgb("#33241c") * stain * .85  # dried mud, not gore

    skin_tint = grime(-.02, "#4b4f45", 12, 23)
    groups = [
        Group("flesh", flesh, skin, tint=skin_tint), Group("shin", shin, skin, tint=skin_tint), Group("shirt", top, shirt, tint=shirt_tint),
        Group("collar", collar, shirt * .85, "chest"), Group("trousers", trousers, jeans, tint=grime(.05, "#1d1915", 8, 24, 1.2)),
        Group("belt", belt, srgb("#241c16"), "hips"), Group("boots", boots(.044), srgb("#2a2521"), ("foot.L", "foot.R"), grime(.1, "#4a4036", 9, 26)),
    ]
    parts = [part(groups, (-.60, -.01, -.19), (.60, 1.53, .19), .0195 * scale)]

    skull = displace(head_shape(1), lambda p: .003 * fbm(p, 45, 41, 2))
    wisps = displace(ellipsoid((0, 1.702, -.022), (.080, .101, .101)), lambda p: np.maximum(0, .10 - fbm(p, (40, 12, 40), 42, 3)) * .12 + np.maximum(0, 1.70 - p[:, 1]) * .5)
    teeth = union(*[box((x, 1.606, .076 - x * x * 14), (.0038, .0065, .003), .001) for x in np.linspace(-.018, .018, 5)],
                  *[box((x, 1.572, .070 - x * x * 14), (.0038, .0060, .003), .001) for x in np.linspace(-.014, .014, 4)])

    def face_tint(p, c):
        c = skin_tint(p, c)
        socket = np.clip(1.25 - np.linalg.norm((np.stack([np.abs(p[:, 0]) - .031, p[:, 1] - 1.676, p[:, 2] - .085], 1)) / v(.030, .024, .04), axis=1), 0, 1)[:, None]
        mouth = np.clip(1.5 - np.linalg.norm((p - v(0, 1.588, .078)) / v(.026, .026, .030), axis=1), 0, 1)[:, None]
        return c * (1 - .85 * socket) * (1 - .92 * mouth)

    head = [Group("skin", skull, skin * 1.05, tint=face_tint), Group("wisps", wisps, srgb("#2b2620"), "head"), Group("teeth", teeth, srgb("#a69a78"), "head")]
    parts.append(part(head, (-.12, 1.42, -.14), (.12, 1.82, .14), .0092 * scale, ("chest", "neck", "head"), ao=.03))
    parts.append(part([Group("eyes", mirror(ellipsoid((.031, 1.674, .0755), (.0112, .0100, .0112))), srgb("#ffffff"), "head")], (-.06, 1.65, .05), (.06, 1.70, .10), .0055, ("head",), "eyes", .001))
    h = part([Group("hand", hand(.55, .0088, .9), skin * .85, tint=grime(.05, "#33302a", 20, 44))], WRI + v(-.08, -.19, -.11), WRI + v(.17, .05, .12), .0082 * scale, ("foreArm.L", "hand.L"), ao=.02, soft=.01)
    parts += [h, flipped(h)]
    write_glb(os.path.join(OUT, f"{name}.glb"), parts, {"body": pbr("body", .78), "eyes": pbr("eyes", .4, 0, (1, .62, .18))}, JOINTS, name)


# --- the fast infected -----------------------------------------------------
def runner(name="runner", scale=1.0):
    """Thin limbs, bony chest, the rags of a tracksuit. Built to look light."""
    skin, top_c, stripe, legs_c = srgb("#c9c7b4"), srgb("#a8762c"), srgb("#ddd6c4"), srgb("#20262c")
    body = torso(.74)
    flesh = smooth(displace(body, lambda p: .010 + 0 * p[:, 0]), mirror(capsule(SHO, ELB, .036, .027)), mirror(capsule(ELB, WRI, .029, .020)), k=.02)
    flesh = displace(flesh, lambda p: .0055 * np.sin(p[:, 1] * 165) * np.clip((p[:, 1] - 1.08) * 9, 0, 1) * (p[:, 1] < 1.40))
    spikes = union(*[ellipsoid((0, y, -.098 + abs(y - 1.28) * .16), (.013, .017, .024)) for y in np.linspace(1.04, 1.46, 9)])
    tear = lambda p: np.maximum(0, fbm(p, (8, 6, 8), 61, 3) - .05) * .7  # noqa: E731
    top = smooth(displace(body, lambda p: -.006 + folds(p, .009, (18, 8, 18), 62)), mirror(capsule(SHO, SHO + (ELB - SHO) * .8, .052, .046)), k=.025)
    top = displace(top, lambda p: tear(p) + np.maximum(0, 1.09 + .07 * noise(p, (20, 1, 20), 63) - p[:, 1]) * 1.2 + np.maximum(0, np.abs(p[:, 0]) - .30) * 1.2)
    slim = displace(smooth(legs(.062, .046, .036), ellipsoid((0, .945, -.004), (.118, .088, .092)), k=.035), lambda p: folds(p, .005, (15, 9, 15), 64))
    slim = displace(slim, lambda p: np.maximum(0, .30 + .05 * noise(p, 26, 65) - p[:, 1]) * 1.4)
    shin = mirror(capsule(KNE + v(0, .04, 0), ANK, .036, .025))
    band = displace(slim, lambda p: np.maximum(-.004, np.abs(np.abs(p[:, 0]) - .150) - .010) + np.maximum(0, np.abs(p[:, 2]) - .02))
    skin_tint = grime(-.06, "#5d6257", 12, 66)

    def top_tint(p, c):
        w = ((np.abs(p[:, 1] - 1.30) < .014) | (np.abs(p[:, 1] - 1.255) < .014))[:, None]
        return grime(.02, "#3b2c18", 8, 67)(p, np.where(w, stripe, c))

    groups = [
        Group("flesh", flesh, skin, tint=skin_tint), Group("spine", spikes, skin * .8, "chest"), Group("shin", shin, skin, tint=skin_tint),
        Group("top", top, top_c, tint=top_tint), Group("legs", slim, legs_c, tint=grime(.0, "#0d0f10", 8, 68, .6)), Group("band", band, stripe),
        Group("shoes", boots(.036), srgb("#b9b2a2"), ("foot.L", "foot.R"), grime(.12, "#4a4036", 9, 69)),
    ]
    parts = [part(groups, (-.59, -.01, -.19), (.59, 1.53, .19), .0190 * scale)]
    skull = displace(head_shape(1.35), lambda p: .003 * fbm(p, 45, 70, 2))
    jaw = smooth(ellipsoid((0, 1.556, .050), (.036, .020, .046)), capsule((0, 1.57, .0), (0, 1.556, .05), .030), k=.02)
    teeth = union(*[box((x, 1.606, .080 - x * x * 14), (.0036, .0085, .003), .001) for x in np.linspace(-.022, .022, 6)],
                  *[box((x, 1.578, .082 - x * x * 14), (.0036, .0080, .003), .001) for x in np.linspace(-.018, .018, 5)])

    def face_tint(p, c):
        c = skin_tint(p, c)
        socket = np.clip(1.3 - np.linalg.norm((np.stack([np.abs(p[:, 0]) - .031, p[:, 1] - 1.676, p[:, 2] - .085], 1)) / v(.032, .027, .04), axis=1), 0, 1)[:, None]
        mouth = np.clip(1.5 - np.linalg.norm((p - v(0, 1.592, .072)) / v(.030, .022, .030), axis=1), 0, 1)[:, None]
        return c * (1 - .9 * socket) * (1 - .94 * mouth)

    head = [Group("skin", smooth(skull, jaw, k=.012), skin * 1.05, tint=face_tint), Group("teeth", teeth, srgb("#b5aa88"), "head")]
    parts.append(part(head, (-.12, 1.42, -.14), (.12, 1.82, .14), .0092 * scale, ("chest", "neck", "head"), ao=.03))
    parts.append(part([Group("eyes", mirror(ellipsoid((.031, 1.674, .0755), (.0112, .0100, .0112))), srgb("#ffffff"), "head")], (-.06, 1.65, .05), (.06, 1.70, .10), .0055, ("head",), "eyes", .001))
    h = part([Group("hand", hand(.25, .0072, 1.5), skin * .9, tint=grime(.05, "#33302a", 20, 71))], WRI + v(-.08, -.20, -.12), WRI + v(.18, .05, .13), .0080 * scale, ("foreArm.L", "hand.L"), ao=.02, soft=.01)
    parts += [h, flipped(h)]
    write_glb(os.path.join(OUT, f"{name}.glb"), parts, {"body": pbr("body", .74), "eyes": pbr("eyes", .4, 0, (.75, .95, 1))}, JOINTS, name)


# --- the heavy infected ----------------------------------------------------
def brute(name="brute", scale=1.0):
    """A wall of a body, half buried under a crust of growth and concrete."""
    skin, suit, crust = srgb("#767f6c"), srgb("#5b3a2a"), srgb("#8d8a80")
    belly = smooth(torso(1.42), ellipsoid((0, 1.12, .045), (.232, .200, .190)), ellipsoid((0, 1.44, -.075), (.225, .125, .150)), k=.08)
    arms = mirror(smooth(capsule(SHO + v(.045, .015, 0), ELB, .108, .086), capsule(ELB, WRI, .100, .068), k=.05))
    flesh = displace(smooth(belly, arms, k=.06), lambda p: .009 * fbm(p, 14, 81, 3))
    overall = displace(belly, lambda p: -.012 + folds(p, .012, (11, 7, 11), 82) + np.maximum(0, p[:, 1] - 1.34 - .05 * noise(p, (14, 1, 14), 83)) * 1.1)
    straps = mirror(displace(belly, lambda p: np.maximum(-.020, np.abs(np.abs(p[:, 0]) - .130) - .026) + np.maximum(1.26 - p[:, 1], 0)))
    trousers = displace(smooth(legs(.128, .108, .092), ellipsoid((0, .95, .010), (.200, .115, .165)), k=.06), lambda p: folds(p, .013, (10, 7, 10), 84))
    plates = smooth(*[ellipsoid(c, r) for c, r in (((.215, 1.520, -.035), (.105, .062, .105)), ((-.225, 1.500, -.030), (.120, .080, .110)), ((-.085, 1.560, -.130), (.115, .062, .080)),
                                                   ((.095, 1.470, -.185), (.110, .100, .055)), ((-.120, 1.350, -.185), (.095, .110, .050)), ((.040, 1.230, -.170), (.105, .080, .050)))], k=.015)
    plates = displace(plates, lambda p: .020 * fbm(p, 17, 85, 3) + .008 * np.abs(noise(p, 38, 86)))
    gauntlet = displace(capsule(ELB + (WRI - ELB) * .25, ELB + (WRI - ELB) * .80, .116, .100), lambda p: .018 * fbm(p, 20, 87, 3))
    moss = displace(plates, lambda p: -.004 + np.maximum(0, .10 - fbm(p, 9, 88, 3)) * .5)
    skin_tint = grime(.05, "#3a4034", 9, 89)
    groups = [
        Group("flesh", flesh, skin, tint=skin_tint), Group("overall", overall, suit, tint=grime(.12, "#241812", 7, 90)), Group("straps", straps, srgb("#33302a")),
        Group("trousers", trousers, suit * .8, tint=grime(.15, "#1d1510", 7, 91, .8)), Group("plates", plates, crust, "chest", grime(.1, "#4b4a45", 12, 92)),
        Group("moss", moss, srgb("#4f6a26"), "chest", grime(-.1, "#27380f", 20, 93)), Group("gauntlet", gauntlet, crust * .9, "foreArm.L", grime(.1, "#4b4a45", 12, 94)),
        Group("boots", boots(.072), srgb("#2a2622"), ("foot.L", "foot.R"), grime(.1, "#4a4036", 9, 95)),
    ]
    parts = [part(groups, (-.70, -.03, -.30), (.70, 1.66, .28), .0230 * scale, soft=.032)]
    skull = displace(head_shape(.6), lambda p: -.004 + .004 * fbm(p, 40, 96, 2))
    brow = capsule((-.045, 1.706, .078), (.045, 1.706, .078), .020)
    jaw = ellipsoid((0, 1.585, .040), (.062, .040, .062))
    neck = capsule((0, 1.44, -.03), (0, 1.58, -.012), .098, .080)
    crown = displace(ellipsoid((0, 1.735, -.030), (.086, .070, .095)), lambda p: .016 * fbm(p, 26, 97, 3) + np.maximum(0, 1.712 - p[:, 1]) * .8)
    tusks = union(*[box((x, 1.600, .098 - x * x * 12), (.0050, .0085, .004), .001) for x in np.linspace(-.026, .026, 5)])

    def face_tint(p, c):
        c = skin_tint(p, c)
        socket = np.clip(1.25 - np.linalg.norm((np.stack([np.abs(p[:, 0]) - .031, p[:, 1] - 1.674, p[:, 2] - .090], 1)) / v(.028, .020, .04), axis=1), 0, 1)[:, None]
        mouth = np.clip(1.4 - np.linalg.norm((p - v(0, 1.598, .096)) / v(.038, .013, .030), axis=1), 0, 1)[:, None]
        return c * (1 - .85 * socket) * (1 - .9 * mouth)

    head = [Group("skin", smooth(skull, brow, jaw, neck, k=.022), skin, tint=face_tint), Group("crown", crown, crust, "head", grime(.1, "#4b4a45", 14, 98)), Group("tusks", tusks, srgb("#a69a78"), "head")]
    parts.append(part(head, (-.13, 1.40, -.15), (.13, 1.84, .15), .0100 * scale, ("chest", "neck", "head"), ao=.03))
    parts.append(part([Group("eyes", mirror(ellipsoid((.031, 1.672, .0790), (.0105, .0085, .0112))), srgb("#ffffff"), "head")], (-.06, 1.65, .05), (.06, 1.70, .10), .0055, ("head",), "eyes", .001))
    h = part([Group("hand", hand(1.25, .0200, .75), skin * .8, tint=grime(.05, "#33302a", 20, 99)), Group("palm", ellipsoid(WRI + ARM * .055, (.062, .060, .062)), skin * .8, tint=grime(.05, "#33302a", 20, 99))],
             WRI + v(-.12, -.23, -.13), WRI + v(.19, .08, .14), .0110 * scale, ("foreArm.L", "hand.L"), ao=.02, soft=.012)
    parts += [h, flipped(h)]
    write_glb(os.path.join(OUT, f"{name}.glb"), parts, {"body": pbr("body", .85), "eyes": pbr("eyes", .4, 0, (1, .16, .08))}, JOINTS, name)


# --- the people of the market ----------------------------------------------
def civilian(look):
    """Three neighbours: a woman in a raincoat, an old fisherman, a teenager."""
    skin = srgb(("#a06f4e", "#c39678", "#7a5138")[look])
    coat = srgb(("#b8902e", "#38506b", "#8c3a30")[look])
    trousers_c = srgb(("#3a4148", "#4a4436", "#2b3240")[look])
    hem = (.70, .93, .95)[look]
    w = (.90, 1.06, .84)[look]
    body = torso(w)
    jacket = smooth(displace(body, lambda p: -.013 + folds(p)), mirror(displace(capsule(SHO, ELB, .060, .050), lambda p: folds(p, .007))), mirror(displace(capsule(ELB, WRI, .051, .042), lambda p: folds(p, .006))), k=.035)
    if look == 0:
        skirt = displace(capsule((0, .98, -.004), (0, .74, -.004), .150, .215), lambda p: folds(p, .010, (16, 4, 16), 5) + np.maximum(0, np.abs(p[:, 2]) * .35))
        jacket = smooth(jacket, skirt, k=.05)
    jacket = displace(jacket, lambda p: np.maximum(0, hem - p[:, 1]) * 1.6 + np.maximum(0, np.abs(p[:, 0]) - .515) * 1.2)
    zipper = displace(jacket, lambda p: np.maximum(-.003, np.abs(p[:, 0]) - .006) + np.maximum(0, -p[:, 2]) * 2)
    trousers = displace(smooth(legs(.080, .062, .054), ellipsoid((0, .950, -.004), (.142 * w, .090, .106)), k=.04), lambda p: folds(p, .009, (13, 9, 13), 5))
    hood = displace(torus((0, 1.498, -.055), .080, .040, (1.12, .85, 1)), lambda p: folds(p, .010))
    dirt = lambda s, a=.0: grime(a, "#1b1610", 9, s, .3)  # noqa: E731
    groups = [
        Group("jacket", jacket, coat, tint=dirt(101 + look)), Group("zip", zipper, coat * .35), Group("trousers", trousers, trousers_c, tint=dirt(105 + look)),
        Group("boots", boots(.046), srgb(("#5a2e22", "#22262a", "#c9c4b6")[look]), ("foot.L", "foot.R"), grime(.06, "#4a4036", 9, 108)), Group("hood", hood, coat * .85, "chest"),
    ]
    if look == 2:
        pack = displace(smooth(box((0, 1.25, -.180), (.120, .165, .062), .045), box((0, 1.17, -.235), (.085, .070, .028), .020), k=.02), lambda p: folds(p, .007))
        groups += [Group("pack", pack, srgb("#3f6b58"), "chest", dirt(110)), Group("bands", mirror(displace(body, lambda p: np.maximum(-.024, np.abs(np.abs(p[:, 0]) - .088) - .018) + np.maximum(1.2 - p[:, 1], 0))), srgb("#26352e"), "chest")]
    parts = [part(groups, (-.62, -.01, -.30), (.62, 1.56, .22), .0215)]
    skull = head_shape(0)
    hair_c = srgb(("#22150f", "#b3b0aa", "#17110e")[look])
    mask = lambda p: np.maximum(1.672 - p[:, 1] - np.clip(-p[:, 2], -.03, .05) * (3.2 if look == 0 else 1.9), (p[:, 2] - .058) * .9 + (1.735 - p[:, 1]) * .55)  # noqa: E731
    hair = displace(ellipsoid((0, 1.698, -.012), (.088, .110, .110)), lambda p: folds(p, .011, (38, 14, 38), 111 + look))
    hair = lambda p, h=hair: np.maximum(h(p), mask(p))  # noqa: E731
    if look == 0:
        hair = smooth(hair, displace(ellipsoid((0, 1.755, -.110), (.042, .040, .040)), lambda p: folds(p, .008, 50, 9)), k=.012)
    head = [
        Group("skin", skull, skin, tint=grime(-.16, "#4a2e20", 10, 114)),
        Group("eyes", eyes(), srgb("#d8d2c8"), "head", lambda p, c: np.where((np.hypot(np.abs(p[:, 0]) - .031, p[:, 1] - 1.675) < .0065)[:, None], srgb("#1a1512"), c)),
        Group("hair", hair, hair_c, "head"), Group("brows", mirror(capsule((.016, 1.703, .094), (.046, 1.704, .082), .0045)), hair_c * .9, "head"),
        Group("scarf", displace(torus((0, 1.505, 0), .066, .028, (1.1, 1, 1.05)), lambda p: folds(p, .010, (30, 22, 30), 13)), srgb(("#7d3b2e", "#6a6f74", "#d0a53a")[look]), "neck"),
    ]
    if look == 1:
        beard = displace(skull, lambda p: -.010 + folds(p, .005, 60, 12))
        beard = lambda p, b=beard: np.max([b(p), p[:, 1] - 1.628 + np.abs(p[:, 0]) * -.35, .010 - p[:, 2], 1.530 - p[:, 1]], axis=0)  # noqa: E731
        cap = union(displace(ellipsoid((0, 1.722, -.010), (.096, .092, .112)), lambda p: np.maximum(0, 1.722 - p[:, 1]) * 1.4), torus((0, 1.722, -.006), .090, .014, (1, 1, 1.12)))
        head += [Group("beard", carve(beard, ellipsoid((0, 1.613, .098), (.024, .007, .020)), .004), hair_c, "head"), Group("cap", cap, srgb("#2d3b33"), "head", grime(0, "#15110d", 20, 115))]
    if look == 2:
        head.append(Group("band", torus((0, 1.735, -.012), .084, .012, (1, 1, 1.2)), srgb("#c8c2b2"), "head"))
    parts.append(part(head, (-.14, 1.40, -.17), (.14, 1.84, .15), .0105, ("chest", "neck", "head"), ao=.03))
    h = part([Group("hand", hand(.6), skin * .95)], WRI + v(-.06, -.17, -.08), WRI + v(.15, .05, .09), .0092, ("foreArm.L", "hand.L"), ao=.02, soft=.01)
    parts += [h, flipped(h)]
    write_glb(os.path.join(OUT, f"civilian{look + 1}.glb"), parts, {"body": pbr("body", .84)}, JOINTS, f"civilian{look + 1}")



# --- the three special infected ---------------------------------------------
def special(kind, name=None, scale=1.0):
    """One silhouette each: long coat and swollen throat, blindfold, hood."""
    name = name or kind
    look = {
        "screamer": dict(w=.84, skin="#b7b3ae", cloth="#4d6a6b", low="#2c2e33", boots="#33302c", arm=.050, leg=(.074, .058, .052), gaunt=1.15, eye=(1, .92, .70)),
        "blind": dict(w=1.0, skin="#a3a08c", cloth="#8a7436", low="#4b4f45", boots="#2a2521", arm=.060, leg=(.084, .068, .064), gaunt=.9, eye=None),
        "stalker": dict(w=.72, skin="#6d6a72", cloth="#2b2830", low="#1d1c21", boots="#19181b", arm=.042, leg=(.060, .046, .038), gaunt=1.3, eye=(.80, .74, 1)),
    }[kind]
    skin, cloth, low = srgb(look["skin"]), srgb(look["cloth"]), srgb(look["low"])
    seed = {"screamer": 80, "blind": 90, "stalker": 100}[kind]
    body, a = torso(look["w"]), look["arm"]
    skin_tint, cloth_tint = grime(-.03, "#4b4d47", 12, seed), grime(.04, "#1f1b17", 8, seed + 1)
    flesh = smooth(displace(body, lambda p: .012 + 0 * p[:, 0]), mirror(capsule(SHO, ELB, a * .78, a * .60)), mirror(capsule(ELB, WRI, a * .62, a * .44)), k=.025)
    top = smooth(displace(body, lambda p: -.010 + folds(p, .010, (16, 7, 16), seed + 2)), mirror(displace(capsule(SHO, ELB + (WRI - ELB) * (.7 if kind != "blind" else .1), a * 1.25, a * 1.12), lambda p: folds(p, .007))), k=.03)
    tear = lambda p: np.maximum(0, fbm(p, (9, 6, 9), seed + 3, 3) - .17) * .5  # noqa: E731
    top = displace(top, lambda p: tear(p) + np.maximum(0, .93 + .05 * noise(p, (20, 1, 20), seed + 4) - p[:, 1]) * 1.2)
    trousers = displace(smooth(legs(*look["leg"]), ellipsoid((0, .945, -.004), (.146 * look["w"], .090, .108 * look["w"])), k=.04), lambda p: folds(p, .008, (13, 8, 13), seed + 5) + np.maximum(0, .16 + .05 * noise(p, 30, seed) - p[:, 1]) * 1.3)
    shin = mirror(capsule(KNE + v(0, .06, 0), ANK, look["leg"][2] * .82, look["leg"][2] * .62))
    groups = [
        Group("flesh", flesh, skin, tint=skin_tint), Group("shin", shin, skin, tint=skin_tint), Group("top", top, cloth, tint=cloth_tint),
        Group("trousers", trousers, low, tint=grime(.03, "#15130f", 8, seed + 6, 1.0)), Group("boots", boots(.042), srgb(look["boots"]), ("foot.L", "foot.R")),
    ]
    if kind == "screamer":
        # The coat falls to the knees, open at the front.
        coat = smooth(mirror(capsule((.075, 1.00, -.01), (.125, .56, -.02), .085, .105)), ellipsoid((0, .97, -.01), (.150, .10, .110)), k=.06)
        coat = displace(coat, lambda p: folds(p, .014, (22, 3, 22), 86) + np.maximum(0, .50 + .06 * noise(p, (18, 1, 18), 87) - p[:, 1]) * 1.2 + np.maximum(0, p[:, 2] - .02 - np.abs(p[:, 0]) * .9) * .9)
        groups.append(Group("coat", coat, cloth * .92, tint=cloth_tint))
    if kind == "blind":
        straps = displace(body, lambda p: np.maximum(-.017, np.abs(np.abs(p[:, 0]) - .095) - .020))
        belt = displace(body, lambda p: np.maximum(-.014, np.abs(p[:, 1] - 1.0) - .022))
        groups += [Group("straps", straps, srgb("#c9c2ae"), "chest"), Group("belt", belt, srgb("#3a2f22"), "hips")]
    parts = [part(groups, (-.60, -.01, -.21), (.60, 1.53, .21), .0195 * scale)]

    skull = displace(head_shape(look["gaunt"]), lambda p: .003 * fbm(p, 45, seed + 7, 2))
    head = []
    if kind == "screamer":
        jaw = smooth(ellipsoid((0, 1.542, .048), (.038, .022, .044)), capsule((0, 1.57, 0), (0, 1.545, .05), .030), k=.02)
        throat = mirror(ellipsoid((.030, 1.492, .036), (.044, .046, .044)))
        skull = smooth(skull, jaw, throat, k=.016)
        hair = displace(ellipsoid((0, 1.690, -.026), (.090, .112, .108)), lambda p: np.maximum(0, .13 - fbm(p, (46, 6, 46), 88, 3)) * .10 + np.maximum(0, p[:, 2] - .035) * .9)
        locks = mirror(displace(capsule((.070, 1.70, -.03), (.092, 1.46, -.01), .030, .012), lambda p: .006 * np.sin(p[:, 0] * 300)))
        head += [Group("hair", union(hair, locks), srgb("#4a4440"), "head")]
    if kind == "blind":
        cloth_band = carve(displace(head_shape(look["gaunt"]), lambda p: -.007 + .002 * np.sin(p[:, 1] * 420)), lambda p: .021 - np.abs(p[:, 1] - 1.676), .002)
        ears = mirror(ellipsoid((.088, 1.660, -.004), (.014, .040, .028)))
        knot = capsule((.01, 1.676, -.105), (.045, 1.60, -.125), .012, .006)
        head += [Group("band", union(cloth_band, knot), srgb("#cfc6b0"), "head"), Group("ears", ears, skin * .95, "head")]
    if kind == "stalker":
        hood = smooth(ellipsoid((0, 1.680, -.018), (.118, .142, .134)), ellipsoid((0, 1.765, -.075), (.050, .060, .070)), k=.05)
        hood = carve(hood, ellipsoid((0, 1.640, .100), (.074, .122, .110)), .006)
        cape = displace(ellipsoid((0, 1.480, -.012), (.135, .070, .105)), lambda p: folds(p, .006, (20, 8, 20), 108))
        head += [Group("hood", hood, cloth, "head", cloth_tint), Group("cape", cape, cloth * 1.05, "chest", cloth_tint)]
    wide = 1.7 if kind == "screamer" else 1.0

    def face_tint(p, c):
        c = skin_tint(p, c)
        socket = np.clip(1.25 - np.linalg.norm((np.stack([np.abs(p[:, 0]) - .031, p[:, 1] - 1.676, p[:, 2] - .085], 1)) / v(.030, .024, .04), axis=1), 0, 1)[:, None]
        mouth = np.clip(1.5 - np.linalg.norm((p - v(0, 1.588 - .008 * (wide - 1), .078)) / v(.026, .020 * wide, .034), axis=1), 0, 1)[:, None]
        return c * (1 - .85 * socket) * (1 - .94 * mouth)

    head.insert(0, Group("skin", skull, skin * 1.05, tint=face_tint))
    parts.append(part(head, (-.16, 1.38, -.17), (.16, 1.84, .15), .0096 * scale, ("chest", "neck", "head"), ao=.03))
    if look["eye"]:
        parts.append(part([Group("eyes", mirror(ellipsoid((.031, 1.674, .0755), (.0112, .0100, .0112))), srgb("#ffffff"), "head")], (-.06, 1.65, .05), (.06, 1.70, .10), .0055, ("head",), "eyes", .001))
    curl, thick, spread = (.2, .0068, 1.7) if kind == "stalker" else (.4, .0088, 1.0)
    h = part([Group("hand", hand(curl, thick, spread), skin * .88, tint=grime(.05, "#33302a", 20, seed + 9))], WRI + v(-.08, -.20, -.12), WRI + v(.18, .05, .13), .0082 * scale, ("foreArm.L", "hand.L"), ao=.02, soft=.01)
    parts += [h, flipped(h)]
    mats = {"body": pbr("body", .80)}
    if look["eye"]:
        mats["eyes"] = pbr("eyes", .4, 0, look["eye"])
    write_glb(os.path.join(OUT, f"{name}.glb"), parts, mats, JOINTS, name)


# --- Echo ------------------------------------------------------------------
DOG = [
    ("body", -1, v(0, .47, 0)), ("neck", 0, v(0, .54, .22)), ("dogHead", 1, v(0, .69, .37)), ("tail", 0, v(0, .53, -.32)),
    ("fore.L", 0, v(.072, .46, .17)), ("foreLow.L", 4, v(.078, .29, .13)), ("hind.L", 0, v(.072, .47, -.22)), ("hindLow.L", 6, v(.080, .28, -.15)),
    ("fore.R", 0, v(-.072, .46, .17)), ("foreLow.R", 8, v(-.078, .29, .13)), ("hind.R", 0, v(-.072, .47, -.22)), ("hindLow.R", 10, v(-.080, .28, -.15)),
]


def dog():
    """A lean shepherd-like mongrel with a dark saddle and a cloth collar."""
    coat, saddle, cream = srgb("#8f7f66"), srgb("#2f2a27"), srgb("#d9c7a3")
    trunk = smooth(ellipsoid((0, .47, .13), (.104, .138, .185)), ellipsoid((0, .485, -.06), (.084, .100, .19)), ellipsoid((0, .490, -.21), (.092, .118, .125)), k=.06)
    neck = capsule((0, .51, .19), (0, .685, .350), .102, .066)
    fore = mirror(smooth(capsule((.066, .48, .165), (.078, .30, .130), .058, .034), capsule((.078, .30, .130), (.078, .09, .150), .031, .022), ellipsoid((.078, .032, .172), (.030, .030, .044)), k=.022))
    hind = mirror(smooth(capsule((.062, .47, -.21), (.080, .29, -.150), .078, .042), capsule((.080, .29, -.150), (.080, .165, -.265), .036, .022), capsule((.080, .165, -.265), (.080, .06, -.240), .022, .021), ellipsoid((.080, .030, -.215), (.029, .028, .044)), k=.022))
    tail = smooth(capsule((0, .53, -.31), (0, .43, -.45), .030, .036), capsule((0, .43, -.45), (0, .35, -.60), .036, .010), k=.02)
    fur = lambda p: .0045 * fbm(p, (60, 26, 34), 120, 2)  # noqa: E731
    body = displace(smooth(trunk, neck, fore, hind, tail, k=.03), fur)

    def coat_tint(p, c):
        y = p[:, 1] + .02 * noise(p, 16, 121)
        back = np.clip((y - .50 + np.abs(p[:, 0]) * .25) * 16, 0, 1) * np.clip((.30 - p[:, 2]) * 12, 0, 1)
        back = np.maximum(back, np.clip((-.36 - p[:, 2]) * 14, 0, 1) * np.clip((y - .36) * 10, 0, 1))[:, None]
        pale = np.maximum(np.clip((.385 - y) * 14, 0, 1) * (np.abs(p[:, 0]) < .045), np.clip((.075 - p[:, 1]) * 30, 0, 1))[:, None]
        c = c * (1 - pale) + cream * pale
        return (c * (1 - back) + saddle * back) * (1 + .12 * noise(p, (70, 30, 40), 122))[:, None]

    collar = displace(neck, lambda p: np.maximum(-.011, np.abs((p - v(0, .605, .282)) @ (v(0, .17, .155) / .230)) - .020))
    skull = smooth(ellipsoid((0, .725, .395), (.066, .064, .082)), capsule((0, .706, .45), (0, .690, .560), .040, .027), mirror(ellipsoid((.032, .712, .425), (.036, .034, .045))), k=.022)
    ears = mirror(displace(capsule((.043, .770, .372), (.058, .868, .358), .033, .004), lambda p: np.maximum(0, np.abs(p[:, 2] - .362) - .010) * .8))
    skull = displace(smooth(skull, ears, k=.012), lambda p: fur(p) * .5)

    def head_tint(p, c):
        mask = np.maximum(np.clip((p[:, 2] - .475 + .010 * noise(p, 60, 123)) * 26, 0, 1), np.clip((p[:, 1] - .785) * 22, 0, 1))[:, None]
        cheek = np.clip((.700 - p[:, 1]) * 40, 0, 1)[:, None] * np.clip((.47 - p[:, 2]) * 30, 0, 1)[:, None]
        mouth = np.clip(1 - np.abs(p[:, 1] - .679) / .0045, 0, 1)[:, None] * (p[:, 2] > .47)[:, None]
        c = (c * (1 - cheek) + cream * cheek) * (1 - mask) + saddle * mask
        return c * (1 - .8 * mouth)

    eyes = mirror(ellipsoid((.036, .742, .4620), (.0135, .0125, .0120)))
    nose = smooth(ellipsoid((0, .703, .586), (.0170, .0130, .0120)), k=.01)
    bones = {
        "body": [(0, .47, -.25), (0, .47, .18)], "neck": [(0, .57, .245), (0, .665, .335)], "dogHead": [(0, .72, .38), (0, .70, .56)], "tail": [(0, .50, -.35), (0, .35, -.60)],
        "fore.L": [(.072, .42, .16), (.078, .30, .13)], "foreLow.L": [(.078, .27, .13), (.078, .03, .17)], "hind.L": [(.074, .40, -.19), (.080, .30, -.152)], "hindLow.L": [(.080, .26, -.18), (.080, .03, -.23)],
    }
    for n in ("fore", "foreLow", "hind", "hindLow"):
        bones[f"{n}.R"] = [(-x, y, z) for x, y, z in bones[f"{n}.L"]]
    index = {n: i for i, (n, _, _) in enumerate(DOG)}

    def sculpt(groups, lo, hi, cell, joint=None, material="body", ao=.04):
        pos, nrm, tri = polygonise(groups, lo, hi, cell)
        col, _ = shade(groups, pos, nrm, ao)
        d = np.full((len(pos), len(DOG)), 9.0)
        for n, (a, b) in bones.items():
            if joint and n != joint:
                continue
            d[:, index[n]] = capsule(a, b, 0)(pos) - (.045 if n == "body" else 0)
            if n[-2:] in (".L", ".R"):
                d[(pos[:, 0] < -.004) if n.endswith("L") else (pos[:, 0] > .004), index[n]] = 9
        w = np.exp(-(d - d.min(1, keepdims=True)) / .020)
        top = np.argsort(-w, axis=1)[:, :4]
        tw = np.take_along_axis(w, top, 1)
        tw[tw < .02] = 0
        top[tw == 0] = 0
        return dict(pos=pos, nrm=nrm, col=col, tri=tri, material=material, jnt=top, wgt=tw / tw.sum(1, keepdims=True))

    parts = [
        sculpt([Group("coat", body, coat, tint=coat_tint), Group("collar", collar, srgb("#b9402f"))], (-.17, -.01, -.65), (.17, .78, .45), .0125),
        sculpt([Group("head", skull, coat * 1.05, tint=head_tint), Group("nose", nose, srgb("#141313")), Group("eyes", eyes, srgb("#2a1a0e"))], (-.12, .63, .29), (.12, .89, .61), .0068, "dogHead", ao=.02),
    ]
    write_glb(os.path.join(OUT, "dog.glb"), parts, {"body": pbr("body", .86)}, DOG, "dog")


# --- the "Corbeau-9", an original sidearm ----------------------------------
def pistol():
    """Muzzle towards +Z, grip down, origin at the grip."""
    steel, poly = srgb("#33363b"), srgb("#17181a")
    slide = carve(box((0, .072, .052), (.0140, .0165, .1010), .0035), box((-.012, .080, .050), (.008, .008, .020), .001), .001)
    slide = carve(slide, union(*[mirror(box((.0155, .072, z), (.0022, .013, .0022), .0005, rot_x(.25))) for z in np.linspace(-.040, -.012, 5)]), .0008)
    slide = carve(slide, union(*[mirror(box((.0155, .072, z), (.0022, .013, .0022), .0005, rot_x(.25))) for z in np.linspace(.118, .138, 4)]), .0008)
    barrel = carve(capsule((0, .074, .06), (0, .074, .1585), .0072), capsule((0, .074, .13), (0, .074, .2), .0045), .001)
    frame = smooth(box((0, .049, .055), (.0125, .0085, .0880), .003), box((0, .052, -.035), (.0125, .010, .018), .005), k=.004)
    rail = union(*[box((0, .0395, z), (.0110, .0035, .0045), .001) for z in np.linspace(.095, .135, 4)])
    grip = box((0, -.006, -.018), (.0145, .056, .0245), .009, rot_x(-.22))
    grip = displace(grip, lambda p: .0011 * np.sin(p[:, 1] * 900) * np.sin(p[:, 2] * 900) * (p[:, 1] < .035))
    mag = box((0, -.0625, -.0065), (.0150, .006, .0265), .003, rot_x(-.22))
    guard = carve(box((0, .024, .038), (.0065, .021, .030), .010), box((0, .026, .038), (.02, .0155, .0245), .008), .001)
    trigger = capsule((0, .040, .030), (0, .019, .038), .0035)
    hammer = box((0, .080, -.052), (.004, .010, .006), .002, rot_x(.5))
    sights = union(box((0, .0920, -.040), (.0085, .0045, .0045), .001), box((0, .0920, .144), (.0022, .0045, .0055), .001))
    sights = carve(sights, box((0, .0950, -.040), (.0022, .0045, .02), .0005), .0005)
    dots = union(box((-.0055, .0925, -.0447), (.0014, .0014, .0008), .0003), box((.0055, .0925, -.0447), (.0014, .0014, .0008), .0003), box((0, .0935, .1382), (.0014, .0014, .0008), .0003))
    wear = lambda p, c: c * (1 + .5 * np.clip(noise(p, 160, 3), 0, 1))[:, None]  # noqa: E731
    groups = [
        Group("slide", slide, steel, tint=wear), Group("barrel", barrel, srgb("#6a6d70")), Group("frame", union(frame, rail), poly * 1.3),
        Group("grip", grip, poly), Group("mag", mag, poly * .8), Group("guard", guard, poly * 1.3), Group("trigger", trigger, srgb("#7a1d18")),
        Group("hammer", hammer, steel), Group("sights", sights, poly), Group("dots", dots, srgb("#e8e2d0")),
    ]
    pos, nrm, tri = polygonise(groups, (-.022, -.085, -.075), (.022, .105, .175), .0029)
    col, _ = shade(groups, pos, nrm, .006)
    write_glb(os.path.join(OUT, "pistol.glb"), [dict(pos=pos, nrm=nrm, col=col, tri=tri, material="gun")], {"gun": pbr("gun", .42, .75)}, name="pistol")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    jobs = {"survivor": survivor, "zombie": zombie, "zombie_low": lambda: zombie("zombie_low", 1.75), "pistol": pistol,
            "runner": runner, "runner_low": lambda: runner("runner_low", 1.7), "brute": brute, "brute_low": lambda: brute("brute_low", 1.7),
            "dog": dog, **{k: (lambda k=k: special(k)) for k in ("screamer", "blind", "stalker")},
            **{f"{k}_low": (lambda k=k: special(k, f"{k}_low", 1.7)) for k in ("screamer", "blind", "stalker")},
            "civilian1": lambda: civilian(0), "civilian2": lambda: civilian(1), "civilian3": lambda: civilian(2)}
    for k in sys.argv[1:] or jobs:
        jobs[k]()
