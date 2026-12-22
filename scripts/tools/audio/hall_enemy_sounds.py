"""Makes the stand-in sounds of the first enemy: big footsteps and a scream.
Run from the project folder: python scripts/tools/audio/hall_enemy_sounds.py
The steps are the game's own wood steps played much lower, with a thud under them.
The scream is made from nothing."""
import array, math, random, wave

RATE = 48000
OUT = "assets/audio/hall_enemy/"


def read(path):
    with wave.open(path) as f:
        return [v / 32768 for v in array.array("h", f.readframes(f.getnframes()))]


def write(name, samples, peak):
    top = max(abs(v) for v in samples)
    with wave.open(OUT + name, "w") as f:
        f.setnchannels(1), f.setsampwidth(2), f.setframerate(RATE)
        f.writeframes(array.array("h", [int(32767 * peak * v / top) for v in samples]).tobytes())


def band(samples, low, high):
    """One-pole high-pass and low-pass."""
    a, b = 1 - math.exp(-2 * math.pi * low / RATE), 1 - math.exp(-2 * math.pi * high / RATE)
    slow = out = 0.0
    result = []
    for v in samples:
        slow += a * (v - slow)
        out += b * (v - slow - out)
        result.append(out)
    return result


def formant(samples, freq, width):
    r = math.exp(-math.pi * width / RATE)
    c1, c2 = 2 * r * math.cos(2 * math.pi * freq / RATE), -r * r
    y1 = y2 = 0.0
    result = []
    for v in samples:
        y = (1 - r) * v + c1 * y1 + c2 * y2
        y1, y2 = y, y1
        result.append(y)
    return result


def step(source, speed, thud, seed):
    random.seed(seed)
    wood = read(source)
    count = int(RATE * 0.75)
    slow = []
    for i in range(count):
        at = i * speed
        k = int(at)
        slow.append(wood[k] + (wood[k + 1] - wood[k]) * (at - k) if k + 1 < len(wood) else 0.0)
    top = max(abs(v) for v in slow)
    phase, out = 0.0, []
    for i in range(count):
        t = i / RATE
        phase += 2 * math.pi * (thud + 70 * math.exp(-t * 45)) / RATE
        low = math.sin(phase) * math.exp(-t * 11) * min(1, t / 0.003)
        knock = random.uniform(-1, 1) * math.exp(-t * 60) * 0.35
        out.append(math.tanh(1.6 * (low + 0.8 * slow[i] / top + knock)) * min(1, (count - i) / 4800))
    return band(out, 25, 1800)


def scream(seconds):
    random.seed(4)
    count = int(RATE * seconds)
    phases, drift, wander, source = [0.0, 0.3, 0.6], 0.0, 0.0, []
    for i in range(count):
        t = i / count
        pitch = 420 + 620 * min(1, t / 0.14) - 330 * max(0, (t - 0.55) / 0.45) ** 1.5
        drift += random.uniform(-1, 1) * 0.02 - drift * 0.0015
        wander = 1 + 0.05 * math.tanh(drift) + 0.02 * math.sin(i / RATE * 2 * math.pi * 11)
        total = 0.0
        # Three voices: its own, one just beside it, and one far below.
        for n, (times, loud) in enumerate([(1.0, 1.0), (1.067, 0.7), (0.25, 0.9)]):
            phases[n] = (phases[n] + pitch * wander * times / RATE) % 1.0
            total += loud * (2 * phases[n] - 1)
        rough = 0.62 + 0.38 * math.sin(i / RATE * 2 * math.pi * 83 + 2 * math.sin(i / RATE * 2 * math.pi * 31))
        source.append(total * rough + random.uniform(-1, 1) * (0.5 + 0.8 * t))
    mix = [0.0] * count
    for freq, width, loud in [(900, 160, 1.0), (1700, 220, 1.0), (2900, 300, 0.9), (4100, 500, 0.5)]:
        voice = formant(source, freq, width)
        for i in range(count):
            mix[i] += loud * voice[i]
    top = max(abs(v) for v in mix)
    out = []
    for i in range(count):
        t = i / RATE
        shape = min(1, t / 0.05) * min(1, (seconds - t) / 0.35)
        out.append(math.tanh(4.5 * mix[i] / top) * shape)
    return band(out, 180, 9000)


for n, (take, speed, thud) in enumerate([(2, 0.52, 44), (5, 0.48, 41), (9, 0.55, 47)], 1):
    write("big_step_%02d.wav" % n, step("assets/audio/footsteps/wood/wood_%02d.wav" % take, speed, thud, n), 0.8)
write("scream_01.wav", scream(1.7), 0.8)
