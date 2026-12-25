"""Synthesises every DEAD DISTRICT sound. Original audio, no samples used.

Usage: python tool/bake_audio.py [weapons|steps|voices|world|music|campaign|stealth ...]
"""
import os
import sys
import wave

import numpy as np
from scipy.signal import butter, lfilter, sosfilt

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
SR = 22050
rng = np.random.default_rng(7)


def t(s):
    return np.arange(int(s * SR)) / SR


def band(x, lo, hi, order=2):
    if lo <= 0:
        return sosfilt(butter(order, hi, "low", fs=SR, output="sos"), x)
    if hi >= SR / 2:
        return sosfilt(butter(order, lo, "high", fs=SR, output="sos"), x)
    return sosfilt(butter(order, (lo, hi), "band", fs=SR, output="sos"), x)


def white(s):
    return rng.standard_normal(int(s * SR))


def drift(s, rate, seed):
    """Slow random curve in 0..1."""
    n = max(4, int(s * rate) + 3)
    k = np.random.default_rng(seed).random(n)
    return np.interp(np.linspace(0, n - 1, int(s * SR)), np.arange(n), k)


def loop(x, fade=.8):
    """Cross-fades the tail into the head so the sound repeats cleanly."""
    n = int(fade * SR)
    w = np.linspace(0, 1, n)
    body = x[:-n].copy()
    body[:n] = x[:n] * np.sqrt(w) + x[-n:] * np.sqrt(1 - w)
    return body


def echo(x, delays, tail=.5):
    out = np.concatenate([x, np.zeros(int(tail * SR))])
    for d, g in delays:
        n = int(d * SR)
        out[n:n + len(x)] += g * band(x, 0, 1800)[: len(out) - n]
    return out


def save(name, x, peak=.85):
    x = x / max(np.abs(x).max(), 1e-9) * peak
    n = 60
    x[-n:] *= np.linspace(1, 0, n) if not name.endswith("loop") else 1
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def click(freq, s=.03, decay=160):
    q = t(s)
    return np.sin(2 * np.pi * freq * q) * np.exp(-q * decay) + .6 * white(s) * np.exp(-q * decay * 1.6)


def at(total, *hits):
    out = np.zeros(int(total * SR))
    for start, x, g in hits:
        i = int(start * SR)
        x = x[: len(out) - i]
        out[i:i + len(x)] += x * g
    return out


def weapons():
    q = t(.5)
    shot = band(white(.5), 300, 7000) * np.exp(-q * 34) * 1.2 + np.sin(2 * np.pi * (62 * q + 26 * (1 - np.exp(-q * 30)))) * np.exp(-q * 13) * 1.3
    save("shot", np.tanh(echo(shot, [(.09, .20), (.17, .13), (.29, .08)]) * 1.8), .95)
    save("dry", at(.12, (0, click(2400), 1), (.03, click(1500), .5)))
    slide = band(white(.09), 1200, 6000) * np.hanning(int(.09 * SR))
    save("reload", at(1.35, (.05, click(1300), .8), (.12, slide, .3), (.62, click(700, .06, 70), 1), (.66, click(1900), .6), (1.02, slide, .7), (1.12, click(1700, .05, 90), 1)))
    thud = np.sin(2 * np.pi * 85 * t(.2)) * np.exp(-t(.2) * 26) + band(white(.2), 200, 1600) * np.exp(-t(.2) * 40)
    save("hit", thud)
    save("impact", band(white(.25), 900, 6000) * np.exp(-t(.25) * 30) + click(320, .25, 40)[: int(.25 * SR)], .6)
    wood = sum(band(white(.5), f, f * 1.5) * np.exp(-t(.5) * d) for f, d in ((250, 14), (700, 18), (1500, 25)))
    save("smash", wood + at(.5, *[(rng.uniform(.02, .3), click(rng.uniform(500, 1400), .05, 70), .5) for _ in range(9)]))


def steps():
    for i in range(3):
        q = t(.16)
        x = band(white(.16), 120, 900 + i * 150) * np.exp(-q * 38) + .5 * band(white(.16), 1800, 5000) * np.exp(-((q - .03) / .02) ** 2)
        save(f"step{i + 1}", x, .5)


def voice(s, f0, formants, breath, seed, rasp=26):
    q = t(s)
    pitch = f0 * (.82 + .45 * drift(s, 5, seed)) * (1 + .06 * np.sin(2 * np.pi * rasp * q))
    phase = np.cumsum(pitch) / SR
    src = (2 * (phase % 1) - 1) * (.6 + .4 * np.sign(np.sin(2 * np.pi * rasp * q + 3 * drift(s, 9, seed + 1)))) + breath * white(s)
    out = 0
    for i, (f, bw, g) in enumerate(formants):
        fm = f * (.9 + .25 * drift(s, 3, seed + 5 + i).mean())
        r = np.exp(-np.pi * bw / SR)
        out = out + g * lfilter([1 - r], [1, -2 * r * np.cos(2 * np.pi * fm / SR), r * r], src)
    return out * np.sin(np.pi * np.clip(q / s, 0, 1)) ** .6


def voices():
    low = [(430, 90, 1), (980, 120, .7), (2300, 200, .25)]
    save("groan1", voice(1.7, 68, low, .25, 11), .8)
    save("groan2", voice(2.1, 58, [(520, 90, 1), (870, 110, .8), (2100, 220, .2)], .3, 21, 19), .8)
    save("groan3", voice(1.3, 84, [(600, 100, 1), (1150, 130, .7), (2600, 220, .3)], .3, 31, 31), .8)
    save("snarl", voice(.75, 118, [(720, 110, 1), (1350, 140, .8), (2800, 240, .4)], .5, 41, 38), .9)
    save("fall", at(1.1, (0, voice(.9, 62, low, .5, 51, 17), 1), (.55, np.sin(2 * np.pi * 60 * t(.3)) * np.exp(-t(.3) * 16), .10)), .8)
    save("hurt", voice(.38, 150, [(650, 110, 1), (1200, 130, .7), (2500, 200, .3)], .25, 61, 9), .7)


def world():
    def chime(notes, step=.08):
        return at(.6, *[(i * step, np.sin(2 * np.pi * f * t(.35)) * np.exp(-t(.35) * 12), 1) for i, f in enumerate(notes)])

    save("pickup", chime((587, 880)), .4)
    save("ui", click(900, .05, 110), .35)
    q = t(2.2)
    spin = np.cumsum(30 + 90 * (1 - np.exp(-q * 1.8))) / SR
    save("purifier_on", np.tanh(sum(np.sin(2 * np.pi * spin * k) / k for k in (1, 2, 3, 5)) + .25 * band(white(2.2), 300, 1500)) * np.minimum(1, q * 2) * np.minimum(1, (2.2 - q) * 3), .6)
    save("shelter", at(2.4, (0, np.sin(2 * np.pi * 392 * t(.7)) + np.sin(2 * np.pi * 494 * t(.7)), .5), (.75, np.sin(2 * np.pi * 523 * t(1.4)) * np.exp(-t(1.4) * 2), 1)), .5)
    s = 5.0
    save("thunder", (band(white(s), 0, 160, 3) * 6 + band(white(s), 150, 900) * np.exp(-t(s) * 6)) * np.exp(-t(s) * .9) * (.3 + drift(s, 7, 71)), .9)
    h = np.sin(2 * np.pi * 48 * t(.18)) * np.exp(-t(.18) * 22)
    save("heart_loop", at(.95, (0, h, 1), (.24, h, .7)), .8)
    q = t(4.8)
    hum = sum(np.sin(2 * np.pi * 60 * k * q) / k for k in (1, 2, 3, 4)) + .5 * band(white(4.8), 400, 1300)
    save("purifier_loop", loop(hum), .4)
    save("rain_loop", loop(band(white(6.8), 700, 8000) * (.8 + .3 * drift(6.8, 2, 81)) + at(6.8, *[(rng.uniform(0, 6.7), click(rng.uniform(900, 2600), .02, 260), rng.uniform(.5, 2)) for _ in range(260)])), .5)
    crackle = at(4.8, *[(rng.uniform(0, 4.7), click(rng.uniform(700, 3000), .015, 300), rng.uniform(.5, 3)) for _ in range(90)])
    save("fire_loop", loop(band(white(4.8), 60, 500) * (.5 + drift(4.8, 9, 91)) + crackle), .6)
    wind = sum(band(white(12.8), f, f * 1.25) * drift(12.8, .7, 100 + i) ** 2 for i, f in enumerate((180, 290, 460, 720)))
    save("wind_loop", loop(wind + .15 * band(white(12.8), 0, 120)), .6)


def campaign():
    """Voices of the new infected, machines and places of levels 2 to 6."""
    save("shriek", voice(.95, 310, [(1100, 160, 1), (2100, 220, .9), (3300, 320, .6)], .7, 201, 47) + .12 * voice(.95, 460, [(1500, 200, 1), (2900, 300, .6)], .3, 205, 61), .85)
    save("runner_breath", voice(.55, 190, [(900, 150, 1), (1700, 200, .8), (3000, 300, .5)], 1.1, 211, 13), .7)
    save("roar", np.tanh(1.6 * voice(2.0, 40, [(260, 70, 1), (620, 100, .8), (1300, 200, .3)], .45, 221, 21)), .95)
    save("brute_groan", voice(1.9, 36, [(230, 70, 1), (540, 90, .7), (1100, 200, .2)], .35, 231, 12), .9)
    q = t(.42)
    save("stomp", np.sin(2 * np.pi * (52 * q + 9 * (1 - np.exp(-q * 24)))) * np.exp(-q * 13) + .35 * band(white(.42), 100, 700) * np.exp(-q * 26), .9)
    for i in range(2):
        q = t(.34)
        x = band(white(.34), 350, 2600 + i * 700) * np.exp(-((q - .05) / .06) ** 2) + .5 * band(white(.34), 1200, 6000) * np.exp(-((q - .16) / .07) ** 2)
        drops = at(.34, *[(rng.uniform(.10, .30), np.sin(2 * np.pi * f * t(.05) * (1 + 3 * t(.05))) * np.exp(-t(.05) * 70), .30) for f in rng.uniform(500, 1500, 5)])
        save(f"wade{i + 1}", x + drops, .55)
    save("fuse", at(.4, (0, click(900, .06, 70), 1), (.10, click(2100, .05, 90), .8), (.16, band(white(.12), 2500, 9000) * np.exp(-t(.12) * 40), .4)), .7)
    q = t(3.6)
    crank = at(3.6, *[(.1 + i * .22, band(white(.18), 80, 500) * np.exp(-t(.18) * 22), 1.4) for i in range(6)])
    rise = np.cumsum(20 + 80 * np.clip((q - 1.1) / 1.6, 0, 1) ** 1.4) / SR
    run = sum(np.sin(2 * np.pi * rise * k) / k for k in (1, 2, 3, 4, 6)) * np.clip((q - 1.0) * 2, 0, 1) * np.clip((3.6 - q) * 1.6, 0, 1)
    save("power_on", np.tanh(crank + run * .9 + at(3.6, (2.5, click(180, .3, 14), 2))), .8)
    q = t(2.4)
    chain = at(2.4, *[(i * .085, click(rng.uniform(900, 2400), .05, 80), rng.uniform(.4, 1)) for i in range(26)])
    save("grille", np.tanh(chain * .8 + .6 * band(white(2.4), 150, 900) * (.5 + .5 * np.sin(2 * np.pi * 11.7 * q)) * np.minimum(1, (2.4 - q) * 3) + at(2.4, (2.15, click(140, .22, 20), 2.5))), .8)
    q = t(1.5)
    squeal = np.sin(2 * np.pi * np.cumsum(620 + 240 * np.sin(2 * np.pi * 1.7 * q) + 50 * drift(1.5, 20, 241)) / SR) * (.5 + .5 * np.sin(2 * np.pi * 27 * q))
    save("valve", (.45 * squeal + .8 * band(white(1.5), 1500, 8000) * np.exp(-q * 2.2)) * np.minimum(1, q * 8) * np.minimum(1, (1.5 - q) * 5), .7)
    q = t(2.8)
    horn = sum(np.tanh(2 * np.sin(2 * np.pi * f * q)) * g for f, g in ((98, 1), (123.5, .8), (147, .5)))
    save("horn", band(horn, 0, 900) * np.minimum(1, q * 5) * np.minimum(1, (2.8 - q) * 1.6), .85)
    save("beacon", at(1.2, *[(i * .3, np.sin(2 * np.pi * 740 * t(.18)) * np.hanning(int(.18 * SR)), 1) for i in range(3)]), .5)
    save("relief", at(1.3, *[(i * .13, np.sin(2 * np.pi * f * t(.7)) * np.exp(-t(.7) * 5), 1) for i, f in enumerate((440, 554, 659, 880))]), .45)
    save("alarm", at(1.0, (0, np.sin(2 * np.pi * 420 * t(.22)) * np.hanning(int(.22 * SR)), 1), (.3, np.sin(2 * np.pi * 330 * t(.5)) * np.hanning(int(.5 * SR)), 1)), .5)
    s = 9.8
    drops = []
    for _ in range(26):
        f, g = rng.uniform(600, 1700), rng.uniform(.3, 1)
        d = np.sin(2 * np.pi * f * t(.16) * (1 + 1.2 * t(.16))) * np.exp(-t(.16) * 32)
        a = rng.uniform(.0, 8.6)
        drops += [(a, d, g), (a + .21, d, g * .35), (a + .43, d, g * .15)]
    save("drip_loop", loop(at(s, *drops) + .10 * band(white(s), 60, 420) * (.4 + drift(s, 1, 251)) + .05 * np.sin(2 * np.pi * 55 * t(s))), .5)
    save("steam_loop", loop(band(white(5.8), 1800, 9000) * (.6 + .4 * drift(5.8, 6, 261)) + .4 * band(white(5.8), 200, 700)), .45)
    s = 11.8
    swell = np.sin(np.pi * ((t(s) / 3.93) % 1)) ** 2
    save("sea_loop", loop(band(white(s), 90, 900) * (.25 + .75 * swell) + .35 * band(white(s), 900, 5000) * swell ** 3), .6)


def stealth():
    """Echo, the throwables, hiding, dodging and the special infected."""
    def yap(s, f, seed):
        q = t(s)
        pitch = f * (1 + .55 * np.exp(-q * 16)) * (1 - .25 * q / s)
        src = np.tanh(3 * np.sin(2 * np.pi * np.cumsum(pitch) / SR)) + .7 * white(s) * np.exp(-q * 14)
        return (band(src, 380, 1500) + .6 * band(src, 1500, 3200)) * np.exp(-q * 15) * np.minimum(1, q * 160)
    save("bark", echo(at(.62, (0, yap(.26, 330, 1), 1), (.30, yap(.28, 300, 2), .9)), [(.11, .16)], .25), .9)
    save("growl", voice(1.5, 74, [(320, 90, 1), (760, 140, .6), (1700, 240, .2)], .45, 301, 34), .75)
    q = t(.7)
    save("whine", at(1.0, (0, np.sin(2 * np.pi * np.cumsum(720 + 260 * np.sin(np.pi * q / .7)) / SR) * np.hanning(len(q)), 1), (.72, yap(.24, 420, 4), .8)), .5)
    glass = at(1.0, *[(rng.uniform(0, .32) ** 1.4, np.sin(2 * np.pi * f * t(.3)) * np.exp(-t(.3) * rng.uniform(14, 36)), rng.uniform(.2, .8)) for f in rng.uniform(2200, 7600, 34)])
    save("bottle", glass + at(1.0, (0, band(white(.16), 1500, 9000) * np.exp(-t(.16) * 36), 2.4)), .85)
    s = 2.6
    tune = at(s, *[(i * .26, np.sign(np.sin(2 * np.pi * f * t(.22))) * np.hanning(int(.22 * SR)), .5) for i, f in enumerate((440, 554, 494, 659, 587, 494, 440, 370, 440, 494))])
    save("radio", band(tune, 500, 2600) + .30 * band(white(s), 900, 3600) * (.5 + drift(s, 7, 311)), .7)
    q = t(2.4)
    save("flare", band(white(2.4), 1600, 8000) * (.5 + .5 * drift(2.4, 14, 321)) * np.exp(-q * 1.1) + at(2.4, (0, band(white(.2), 400, 3000) * np.exp(-t(.2) * 24), 2)), .6)
    q = t(.32)
    save("whoosh", band(white(.32), 300, 2400) * np.hanning(len(q)) ** 2, .5)
    save("locker", at(.7, (0, click(520, .10, 40), 1), (.05, band(white(.30), 700, 2600) * np.hanning(int(.30 * SR)) * np.sin(2 * np.pi * 31 * t(.30)), .5), (.40, click(210, .16, 30), 1.6)), .6)
    q = t(1.3)
    save("slow", np.sin(2 * np.pi * np.cumsum(150 * np.exp(-q * 2.2) + 38) / SR) * np.exp(-q * 2.0) + .10 * band(white(1.3), 200, 1400) * np.exp(-q * 5), .8)
    s = 2.0
    q = t(s)
    f = (820 + 520 * np.minimum(1, q * 3)) * (1 - .22 * np.clip(q - 1.2, 0, 1)) * (1 + .035 * np.sin(2 * np.pi * 23 * q))
    ph = 2 * np.pi * np.cumsum(f) / SR
    cry = np.sin(ph) + .7 * np.sin(ph * 1.51) + .5 * np.sin(ph * 2.02) + .5 * band(white(s), 1200, 5000)
    save("scream", echo(cry * np.minimum(1, q * 7) * np.minimum(1, (s - q) * 3), [(.13, .3), (.27, .2)], .5), .9)
    save("screamer_breath", voice(1.5, 150, [(640, 110, 1), (1500, 160, .6), (3000, 260, .3)], .8, 331, 11), .6)
    clicks = [(.05 + i * .11 + rng.uniform(0, .03), click(rng.uniform(1300, 2100), .03, 170), rng.uniform(.4, 1)) for i in range(9)]
    save("blind_call", at(1.3, *clicks) + .25 * voice(1.3, 92, [(480, 90, 1), (1200, 140, .5)], .4, 341, 15), .65)
    save("blind_snarl", voice(1.0, 120, [(560, 110, 1), (1250, 140, .8), (2500, 240, .3)], .5, 351, 38), .85)
    save("stalker_call", band(white(1.2), 2200, 7000) * np.hanning(int(1.2 * SR)) * (.6 + .4 * np.sin(2 * np.pi * 9 * t(1.2))) + .2 * voice(1.2, 170, [(900, 130, 1), (2100, 200, .5)], .8, 361, 7), .45)
    save("stalker_hiss", band(white(.8), 1800, 8500) * np.exp(-((t(.8) - .22) / .2) ** 2) + .5 * voice(.8, 260, [(1100, 140, 1), (2600, 220, .6)], .5, 371, 41), .75)


def music():
    """A slow beating drone in D minor, with distant metal notes."""
    s = 32.8
    q = t(s)
    pad = 0
    for i, f in enumerate((36.7, 73.4, 73.9, 110, 116.5, 146.8)):
        pad = pad + np.sin(2 * np.pi * f * q + 2.2 * np.sin(2 * np.pi * (.05 + .013 * i) * q)) * (.25 + .75 * drift(s, .35, 120 + i)) / (1 + i * .35)
    bells = []
    for i, f in enumerate((587, 698, 554, 466, 587, 440, 698, 415)):
        w = t(3.6)
        note = sum(np.sin(2 * np.pi * f * m * w) * np.exp(-w * d) * g for m, d, g in ((1, 1.1, 1), (2.76, 2.4, .4), (5.4, 4, .15)))
        bells.append((1.2 + i * 3.95, note, .16))
    x = np.tanh(pad * .55) + at(s, *bells) + .05 * band(white(s), 0, 300)
    save("music_loop", loop(x, 1.6), .7)
    pulse = np.sin(2 * np.pi * 55 * t(.30)) * np.exp(-t(.30) * 13) + .15 * band(white(.30), 100, 700) * np.exp(-t(.30) * 30)
    b = at(8.0, *[(i * .5, pulse, 1 if i % 4 == 0 else .55) for i in range(16)])
    q = t(8.0)
    saw = band(2 * ((q * 73.42) % 1) - 1, 80, 420) * (.5 + .5 * np.sin(2 * np.pi * 2 * q)) * .35
    save("tension_loop", b + saw, .7)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for job in ([globals()[n] for n in sys.argv[1:]] or [weapons, steps, voices, world, music, campaign, stealth]):
        job()
    print("audio:", sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT)) // 1024, "KB")
