"""Renders the web build's synthesised sound effects (defense/js/combat.js sfx / tone / noise) to WAV files
for the Godot port: python tools/make_sfx.py  →  assets/sfx/<name>.wav

The web plays them live through WebAudio oscillators, noise and biquad filters. Here the same recipes are
rendered once, offline, at 22.05 kHz mono: oscillators (sine / square / sawtooth / triangle, the last three
with polyBLEP so they don't alias), an exponential pitch glide, a linear attack then an exponential fade to
0.0008, optional low-pass, and filtered white noise. Distance volume and the small random pitch (r) are
applied by the game when it plays them. No libraries needed; everything is made from code (no samples).
"""
import math
import os
import random
import struct
import sys

SR = 22050
random.seed(7)
NOISE = [random.uniform(-1.0, 1.0) for _ in range(SR)]


class Mix:
    def __init__(self):
        self.buf = []

    def add(self, at, data):
        i0 = int(at * SR)
        need = i0 + len(data)
        if len(self.buf) < need:
            self.buf.extend([0.0] * (need - len(self.buf)))
        for k, v in enumerate(data):
            self.buf[i0 + k] += v


def env(n, dur, v, a):
    """gain 0 → v linearly over a, then exponentially to 0.0008 at dur (WebAudio ramps)."""
    out = []
    for i in range(n):
        t = i / SR
        if t < a:
            g = v * t / a
        elif t < dur:
            g = v * (0.0008 / v) ** ((t - a) / max(1e-4, dur - a))
        else:
            g = 0.0008 * max(0.0, 1.0 - (t - dur) / 0.05)
        out.append(g)
    return out


class Biquad:
    """RBJ cookbook biquad; WebAudio lowpass / highpass Q is in dB, bandpass Q is linear."""

    def __init__(self, kind, q):
        self.kind = kind
        self.q = q
        self.x1 = self.x2 = self.y1 = self.y2 = 0.0

    def run(self, x, f):
        f = min(f, SR * 0.45)
        w = 2 * math.pi * f / SR
        cw, sw = math.cos(w), math.sin(w)
        if self.kind == 'bandpass':
            Q = max(0.05, self.q)
        else:
            Q = max(0.05, 10 ** (self.q / 20.0))
        al = sw / (2 * Q)
        if self.kind == 'lowpass':
            b0, b1, b2 = (1 - cw) / 2, 1 - cw, (1 - cw) / 2
        elif self.kind == 'highpass':
            b0, b1, b2 = (1 + cw) / 2, -(1 + cw), (1 + cw) / 2
        else:
            b0, b1, b2 = al, 0.0, -al
        a0, a1, a2 = 1 + al, -2 * cw, 1 - al
        y = (b0 * x + b1 * self.x1 + b2 * self.x2 - a1 * self.y1 - a2 * self.y2) / a0
        self.x2, self.x1 = self.x1, x
        self.y2, self.y1 = self.y1, y
        return y


def blep(t, dt):
    if t < dt:
        t /= dt
        return t + t - t * t - 1.0
    if t > 1.0 - dt:
        t = (t - 1.0) / dt
        return t * t + t + t + 1.0
    return 0.0


def tone(mx, f, dur, type='sine', to=None, v=0.3, a=0.005, lp=None, at=0.0):
    n = int((dur + 0.05) * SR)
    g = env(n, dur, v, a)
    flt = Biquad('lowpass', 1.0) if lp else None
    ph = 0.0
    tri = 0.0
    out = []
    for i in range(n):
        t = i / SR
        fr = f * (max(20.0, to) / f) ** min(1.0, t / dur) if to else f
        dt = fr / SR
        if type == 'sine':
            s = math.sin(2 * math.pi * ph)
        elif type == 'square':
            s = (1.0 if ph < 0.5 else -1.0) + blep(ph, dt) - blep((ph + 0.5) % 1.0, dt)
        elif type == 'sawtooth':
            s = 2.0 * ph - 1.0 - blep(ph, dt)
        else:
            s = 1.0 - 4.0 * abs(ph - 0.5)
        ph = (ph + dt) % 1.0
        s *= g[i]
        if flt:
            s = flt.run(s, lp)
        out.append(s)
    mx.add(at, out)


def noise(mx, dur, ft='lowpass', f=1200, fto=None, q=1.0, v=0.3, a=0.004, at=0.0):
    n = int((dur + 0.05) * SR)
    g = env(n, dur, v, a)
    flt = Biquad(ft, q)
    off = random.randrange(SR // 2)
    out = []
    for i in range(n):
        t = i / SR
        fr = f * (fto / f) ** min(1.0, t / dur) if fto else f
        out.append(flt.run(NOISE[(off + i) % SR], fr) * g[i])
    mx.add(at, out)


def S():
    """Every sound, as in combat.js sfx(n) with v = 1 and r = 1."""
    d = {}

    def snd(name):
        def deco(fn):
            d[name] = fn
            return fn
        return deco

    @snd('zap')
    def _(m):
        noise(m, .25, ft='highpass', f=2500, v=.22); tone(m, 1800, .18, type='sawtooth', to=120, v=.09, lp=4000)
        noise(m, .4, ft='lowpass', f=300, v=.25, at=.05)

    @snd('heart')
    def _(m):
        tone(m, 62, .13, to=38, v=.4, lp=300); tone(m, 58, .12, to=36, v=.3, lp=300, at=.2)

    @snd('horn')
    def _(m):
        tone(m, 98, 1.4, type='sawtooth', to=92, v=.1, lp=520); tone(m, 147, 1.4, type='sawtooth', to=139, v=.06, lp=520, at=.05)

    @snd('swing')
    def _(m): noise(m, .13, ft='bandpass', f=900, fto=3200, q=.8, v=.18)

    @snd('hit')
    def _(m):
        noise(m, .07, ft='bandpass', f=1500, q=1.2, v=.22); tone(m, 170, .08, type='square', to=80, v=.08, lp=900)

    @snd('shoot')
    def _(m):
        tone(m, 1000, .09, type='triangle', to=380, v=.14); noise(m, .06, ft='highpass', f=3000, v=.06)

    @snd('magic')
    def _(m):
        tone(m, 520, .22, to=1100, v=.14); tone(m, 1040, .18, type='triangle', to=2100, v=.05, at=.03)

    @snd('kill')
    def _(m):
        tone(m, 320, .16, type='square', to=70, v=.1, lp=1400); noise(m, .18, f=900, fto=200, v=.14)

    @snd('hurt')
    def _(m):
        tone(m, 240, .18, type='sawtooth', to=95, v=.16, lp=1200); noise(m, .1, f=600, v=.12)

    @snd('build')
    def _(m):
        noise(m, .12, f=380, v=.35); tone(m, 110, .14, type='triangle', v=.15)

    @snd('upgrade')
    def _(m):
        for k, f in enumerate([523, 659, 784, 1047]):
            tone(m, f, .18, type='triangle', v=.1, at=k * .06)

    @snd('pickup')
    def _(m):
        tone(m, 880, .07, type='square', v=.06, lp=3000); tone(m, 1320, .09, type='square', v=.05, lp=3000, at=.05)

    @snd('coin')
    def _(m):
        tone(m, 1568, .06, type='square', v=.05, lp=4000); tone(m, 2093, .12, type='square', v=.05, lp=4000, at=.05)

    @snd('level')
    def _(m):
        for k, f in enumerate([523, 659, 784, 1047, 1319]):
            tone(m, f, .28, type='triangle', v=.12, at=k * .07)

    @snd('achieve')
    def _(m):
        for k, f in enumerate([392, 523, 659, 784]):
            tone(m, f, .35, type='square', v=.06, lp=2400, at=k * .09)
        tone(m, 1047, .6, type='triangle', v=.1, at=.36)

    @snd('boss')
    def _(m):
        tone(m, 70, 1.4, type='sawtooth', to=42, v=.3, lp=500, a=.08); noise(m, 1.2, f=500, fto=120, v=.25, a=.1)

    @snd('night')
    def _(m):
        tone(m, 110, 1.6, type='sawtooth', v=.14, lp=700, a=.25); tone(m, 165, 1.5, type='sawtooth', v=.1, lp=700, a=.3, at=.1)

    @snd('dawn')
    def _(m):
        for k, f in enumerate([784, 988, 1175, 1568]):
            tone(m, f, .9, v=.1, at=k * .12)

    @snd('explode')
    def _(m):
        noise(m, .6, f=2400, fto=120, v=.4); tone(m, 90, .5, to=40, v=.3)

    @snd('freeze')
    def _(m):
        for k, f in enumerate([1760, 2349, 2637]):
            tone(m, f, .5, v=.07, at=k * .04)
        noise(m, .4, ft='highpass', f=4000, v=.08)

    @snd('death')
    def _(m): tone(m, 300, 1.2, type='triangle', to=60, v=.2, lp=900)

    @snd('tap')
    def _(m):
        tone(m, 1350, .035, type='triangle', v=.045); tone(m, 2100, .025, v=.02, at=.012)

    @snd('tab')
    def _(m): tone(m, 950, .03, type='triangle', v=.04)

    @snd('open')
    def _(m):
        noise(m, .16, ft='bandpass', f=500, fto=1900, q=.7, v=.07); tone(m, 660, .12, to=990, v=.035, at=.03)

    @snd('close')
    def _(m): noise(m, .13, ft='bandpass', f=1700, fto=450, q=.7, v=.06)

    @snd('err')
    def _(m):
        tone(m, 196, .09, type='square', v=.05, lp=900); tone(m, 165, .12, type='square', v=.05, lp=900, at=.1)

    @snd('equip')
    def _(m):
        noise(m, .06, ft='highpass', f=3500, v=.08); tone(m, 1760, .22, type='triangle', to=1660, v=.06)
        tone(m, 2637, .18, v=.03, at=.02)

    @snd('rare')
    def _(m):
        for k, f in enumerate([784, 988, 1319, 1568, 2093]):
            tone(m, f, .4, type='triangle', v=.07, at=k * .06)
        noise(m, .6, ft='highpass', f=6000, v=.05, at=.1)

    @snd('discover')
    def _(m):
        for k, f in enumerate([659, 880, 1175]):
            tone(m, f, .45, v=.08, at=k * .09)
        tone(m, 1760, .6, type='triangle', v=.035, at=.27)

    @snd('arrow')
    def _(m):
        tone(m, 420, .12, type='triangle', to=180, v=.07); noise(m, .05, ft='highpass', f=3500, v=.05)

    @snd('killBeast')
    def _(m):
        tone(m, 180, .22, type='sawtooth', to=70, v=.09, lp=700); noise(m, .16, f=700, fto=200, v=.12)

    @snd('killSlime')
    def _(m):
        noise(m, .14, ft='bandpass', f=500, fto=180, q=2, v=.2); tone(m, 140, .16, to=60, v=.1)

    @snd('killShard')
    def _(m):
        for k, f in enumerate([2349, 2794, 3136]):
            tone(m, f, .18, v=.05, at=k * .03)
        noise(m, .12, ft='highpass', f=5000, v=.08)

    @snd('killPoof')
    def _(m):
        noise(m, .22, ft='bandpass', f=1200, fto=3000, q=.6, v=.12); tone(m, 880, .14, to=1760, v=.04)

    @snd('thud')
    def _(m):
        noise(m, .08, f=300, v=.18); tone(m, 90, .09, to=60, v=.08)

    @snd('alarm')
    def _(m):
        for k, f in enumerate([880, 698, 880]):
            tone(m, f, .16, type='triangle', v=.07, at=k * .17)

    @snd('crackle')
    def _(m): noise(m, .03, ft='highpass', f=3000, v=.05)

    return d


def write(path, data, gain):
    peak = max(1e-6, max(abs(x) for x in data))
    with open(path, 'wb') as f:
        n = len(data)
        f.write(b'RIFF' + struct.pack('<I', 36 + n * 2) + b'WAVE')
        f.write(b'fmt ' + struct.pack('<IHHIIHH', 16, 1, 1, SR, SR * 2, 2, 16))
        f.write(b'data' + struct.pack('<I', n * 2))
        # a gentle soft clip stands in for the web's master compressor (threshold −14 dB, ratio 4)
        f.write(b''.join(struct.pack('<h', int(max(-1.0, min(1.0, math.tanh(x * gain * 1.6) / 1.6)) * 32767)) for x in data))
    return peak


def main():
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx')
    os.makedirs(out, exist_ok=True)
    only = set(sys.argv[1:])
    for name, fn in S().items():
        if only and name not in only:
            continue
        m = Mix()
        fn(m)
        # trim the silent tail
        buf = m.buf
        while buf and abs(buf[-1]) < 1e-4:
            buf.pop()
        pk = write(os.path.join(out, name + '.wav'), buf, 1.0)
        print('%-10s %.2fs peak %.2f' % (name, len(buf) / SR, pk))


if __name__ == '__main__':
    main()
