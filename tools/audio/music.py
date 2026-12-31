"""背景音を計算で作り、audio/music/*.res に入れる。 python tools/audio/music.py [書き出し先]
足音(150Hz以下の打撃と、2kHz前後の雑音)に紛れないよう、打楽器は clash だけに使う。どれも継ぎ目なく繰り返す。
drive は試合中ずっと鳴り、clash は撃ち合いの間だけ重なる。2つは同じ長さで、同時に進む。"""
import os, subprocess, sys, tempfile, wave
import numpy as np

RATE = 32000
rng = np.random.default_rng(7)
hz = lambda note: 440.0 * 2 ** ((note - 69) / 12)


class Loop:
    def __init__(self, seconds):
        self.n = int(seconds * RATE)
        self.out = np.zeros((self.n, 2))

    def add(self, at, sound, pan=0.0):  # 終わりからはみ出した分は、頭へ回す
        i = (int(at * RATE) + np.arange(len(sound))) % self.n
        np.add.at(self.out[:, 0], i, sound * np.sqrt((1 - pan) / 2))
        np.add.at(self.out[:, 1], i, sound * np.sqrt((1 + pan) / 2))

    def echo(self, delay, back, times):
        dry = self.out.copy()
        for k in range(1, times + 1):
            self.out += np.roll(dry[:, ::-1] if k % 2 else dry, int(delay * k * RATE), axis=0) * back ** k

    def band(self, low, high):
        spec = np.fft.rfft(self.out, axis=0)
        f = np.fft.rfftfreq(self.n, 1 / RATE)[:, None]
        self.out = np.fft.irfft(spec / (1 + (f / high) ** 4) * (f ** 2 / (f ** 2 + low ** 2)), self.n, axis=0)


def pad(note, seconds, attack, bright=4):
    t = np.arange(int((seconds + attack) * RATE)) / RATE
    env = np.minimum(1, t / attack) * np.minimum(1, (seconds + attack - t) / attack)
    env = np.sin(env * np.pi / 2) ** 2
    return env * sum(np.sin(2 * np.pi * hz(note) * k * d * t + rng.random() * 6.28) / k ** 1.7
                     for k in range(1, bright + 1) for d in (0.9975, 1.0, 1.0026))


def pluck(note, decay=2.2):
    t = np.arange(int(3.0 * RATE)) / RATE
    f = hz(note)
    return np.exp(-t * decay) * np.minimum(1, t / 0.012) * (np.sin(2 * np.pi * f * t + 0.9 * np.exp(-t * 5) * np.sin(2 * np.pi * f * 2 * t))
                                                          + 0.25 * np.sin(2 * np.pi * f * 2 * t) * np.exp(-t * 3))


def calm():
    beat = 60 / 76
    loop = Loop(16 * 4 * beat)
    chords = [[53, 57, 60, 64], [52, 55, 59, 62], [50, 53, 57, 60], [48, 52, 55, 59]] * 2 + \
             [[53, 57, 60, 67], [55, 59, 62, 65], [52, 55, 59, 62], [57, 60, 64, 67]] + [[50, 53, 57, 64], [55, 59, 62, 64], [48, 52, 55, 62], [48, 52, 55, 59]]
    for bar, chord in enumerate(chords):
        at = bar * 4 * beat
        for i, note in enumerate(chord):
            loop.add(at, pad(note, 4 * beat, 1.1) * 0.11, (i - 1.5) * 0.4)
        loop.add(at, pad(chord[0] - 12, 4 * beat, 0.5, 2) * 0.13)
        for step in (0, 1.5, 2.5, 3) if bar % 2 == 0 else (0.5, 1.5, 3):
            loop.add(at + step * beat, pluck(rng.choice(chord) + 12 * rng.integers(1, 3)) * rng.uniform(0.12, 0.2), rng.uniform(-0.6, 0.6))
    loop.echo(beat * 0.75, 0.42, 4)
    loop.band(70, 3200)
    return loop


def tense():
    beat = 60 / 92
    loop = Loop(16 * 4 * beat)
    roots = [38, 38, 41, 36, 38, 38, 34, 33] * 2
    for bar, root in enumerate(roots):
        at = bar * 4 * beat
        for note, level in ((root, 0.16), (root + 12, 0.12), (root + 19, 0.07), (root + (27 if bar % 4 < 2 else 24), 0.05)):
            loop.add(at, pad(note, 4 * beat, 0.8, 6) * level, rng.uniform(-0.5, 0.5))
        for step in np.arange(0, 4, 0.5):  # 低くつぶやく刻み。立ち上がりを丸め、足音と区別できるようにする
            loop.add(at + step * beat, pluck(root + (12 if step % 1 == 0 else 24), 6.0) * (0.17 if step % 2 == 0 else 0.1), 0.35 * (-1) ** int(step * 2))
        if bar % 4 == 3:
            loop.add(at + 2 * beat, pluck(root + 39, 1.2) * 0.1, 0.5)
    loop.echo(beat * 0.75, 0.35, 3)
    loop.band(60, 1900)
    return loop


def wind():
    loop = Loop(40)
    n, f = loop.n, np.fft.rfftfreq(loop.n, 1 / RATE)
    t = np.arange(n) / n * 2 * np.pi
    def noise(low, high):
        spec = np.fft.rfft(rng.standard_normal(n)) * (f / (f + low)) / (1 + (f / high) ** 3)
        x = np.fft.irfft(spec, n)
        return x / x.std()
    for side in (0, 1):
        gust = 0.55 + 0.3 * np.sin(3 * t + side) + 0.2 * np.sin(7 * t + 2 * side + 1)
        loop.out[:, side] += noise(150, 420) * 0.13 * gust + noise(500, 1100) * 0.03 * gust ** 2 + noise(40, 110) * 0.07
    for _ in range(7):  # 遠くの鐘のような音
        loop.add(rng.uniform(0, 40), pluck(rng.choice([69, 72, 76, 79]), 1.0) * 0.05, rng.uniform(-0.8, 0.8))
    loop.echo(0.61, 0.5, 4)
    return loop


# ---- 戦闘の曲。148BPM、24小節
FAST = 60 / 148
ROOTS = [38, 38, 34, 36, 38, 38, 41, 40] * 2 + [34, 36, 38, 38, 31, 33, 34, 33]  # D短調。最後の8小節で上へ押し上げる


def third(root):  # その和音が短調なら15、長調なら16
    return 15 if (root - 38) % 12 in (0, 2, 5, 7) else 16


def saw(note, seconds, bright, decay=0.0):
    t = np.arange(int(seconds * RATE)) / RATE
    env = np.minimum(1, t / 0.004) * np.minimum(1, (seconds - t) / 0.02) * np.exp(-t * decay)
    return env * sum(np.sin(2 * np.pi * hz(note) * k * d * t) / k * np.exp(-k / bright)
                     for k in range(1, int(bright * 3)) for d in (0.996, 1.004))


def drive():
    loop = Loop(24 * 4 * FAST)
    for bar, root in enumerate(ROOTS):
        at = bar * 4 * FAST
        for step in range(16):  # 走り続ける低音
            note = root + (12 if step in (3, 6, 11, 14) else 0)
            loop.add(at + step * FAST / 4, saw(note, FAST / 4 * 0.9, 7, 6) * (0.42 if step % 4 == 0 else 0.27), 0.15 * (-1) ** step)
        for step, tone in enumerate((0, 7, 12, third(root), 12, 7, third(root), 19)):  # 刻む弦
            loop.add(at + step * FAST / 2, saw(root + 12 + tone, FAST * 0.3, 5, 9) * 0.13, 0.5 * (-1) ** step)
        for note in (root + 12, root + 19):
            loop.add(at, pad(note, 4 * FAST, 0.15, 5) * 0.05, 0.4 if note % 2 else -0.4)
    loop.echo(FAST * 0.75, 0.25, 2)
    loop.band(55, 2600)
    return loop


def clash():
    loop = Loop(24 * 4 * FAST)
    def noise(seconds, decay):
        t = np.arange(int(seconds * RATE)) / RATE
        return rng.standard_normal(len(t)) * np.exp(-t * decay) * np.minimum(1, t / 0.001)
    t = np.arange(int(0.32 * RATE)) / RATE
    kick = np.sin(2 * np.pi * (48 * t + 5.5 * (1 - np.exp(-t * 32)))) * np.exp(-t * 11)
    snare = np.zeros(int(0.3 * RATE)); snare[:] = noise(0.3, 17) * 0.45
    snare += np.sin(2 * np.pi * 190 * t[:len(snare)]) * np.exp(-t[:len(snare)] * 24) * 0.7
    for bar, root in enumerate(ROOTS):
        at = bar * 4 * FAST
        fill = bar % 8 == 7
        for step in (0, 3, 6, 8, 11, 14) if bar % 2 else (0, 3, 8, 10):
            loop.add(at + step * FAST / 4, kick * 0.75)
        for step in (4, 12) + ((9, 13, 14, 15) if fill else ()):
            loop.add(at + step * FAST / 4, snare * (0.55 if step in (4, 12) else 0.4), 0.08)
        for step in range(16):
            hat = np.diff(noise(0.05, 85), prepend=0)
            loop.add(at + step * FAST / 4, hat * (0.13 if step % 4 == 2 else 0.065), 0.35)
        for step in (0, 6, 12) if bar % 2 else (0, 6):  # 金管のような一撃
            for tone in (12, 19, 24, 12 + third(root)):
                loop.add(at + step * FAST / 4, saw(root + tone, FAST * 0.7, 8, 4) * 0.1, (tone - 20) / 20)
        if bar >= 8:  # 旋律は2周目から
            line = ((74, 0, 3), (77, 3, 3), (76, 6, 2), (72, 8, 4), (69, 12, 4)) if bar % 2 == 0 else ((69, 0, 3), (74, 3, 3), (72, 6, 6), (76, 12, 4))
            for note, step, long in line:
                loop.add(at + step * FAST / 4, saw(note, long * FAST / 4, 6, 1.5) * 0.13, -0.15)
    loop.echo(FAST * 0.75, 0.16, 2)
    loop.band(38, 7000)
    return loop


here = os.path.dirname(os.path.abspath(__file__))
root = os.path.dirname(os.path.dirname(here))
work = sys.argv[1] if len(sys.argv) > 1 else tempfile.mkdtemp()
for make in (calm, tense, wind, drive, clash):
    out = make().out
    out *= 0.16 / np.sqrt((out ** 2).mean())
    out = np.tanh(out)
    print(make.__name__, "%.1f秒" % (len(out) / RATE), "平均 %.3f" % np.sqrt((out ** 2).mean()), "最大 %.2f" % np.abs(out).max(),
          "継ぎ目の段差 %.4f" % np.abs(out[0] - out[-1]).max())
    with wave.open(os.path.join(work, make.__name__ + ".wav"), "wb") as f:
        f.setparams((2, 2, RATE, 0, "NONE", ""))
        f.writeframes((out * 32767).astype("<i2").tobytes())
subprocess.run([os.path.join(root, "tools/godot/Godot_v4.8-stable_win64_console.exe"), "--headless", "--path", root,
                "--script", "res://tools/audio/pack_music.gd", "--", work], stdin=subprocess.DEVNULL, check=True)
