"""Synth sound effects for Realm Protector 2, made with code like the sprites (no recordings).
Writes 16-bit mono WAVs to assets/sounds/ (or the folder given). Pure python, no packages.
Run:  python3 tools/audio/sfx.py [out_dir]
scripts/sfx.gd plays them by name."""
import math, os, random, struct, sys, wave

RATE = 22050
rng = random.Random(3)


def env(t, length, attack=0.005):
    """Fast attack, linear-ish fade to 0 at `length`."""
    if t < attack:
        return t / attack
    return max(0.0, 1.0 - (t - attack) / (length - attack)) ** 1.6


def square(phase):
    return 1.0 if (phase % 1.0) < 0.5 else -1.0


def render(length, f):
    return [f(i / RATE) for i in range(int(length * RATE))]


def blip():  # credit picked up / paid: two quick rising square notes
    return render(0.12, lambda t: 0.35 * square((880 if t < 0.05 else 1320) * t) * env(t, 0.12))


def zap():  # blaster shot: square sweep down
    L = 0.14
    return render(L, lambda t: 0.3 * square(1800 * t - 5000 * t * t) * env(t, L))


def boom():  # mortar blast: low falling sine plus filtered noise
    L, last = 0.7, [0.0]

    def f(t):
        last[0] = last[0] * 0.9 + rng.uniform(-1, 1) * 0.1  # low-passed noise
        return (0.6 * math.sin(2 * math.pi * (90 * t - 60 * t * t)) + 2.2 * last[0]) * env(t, L)
    return render(L, f)


def glitch():  # enemy torn out of existence: random square chirps
    L, notes = 0.22, [rng.choice([220, 330, 660, 990, 1500]) for _ in range(8)]
    return render(L, lambda t: 0.28 * square(notes[int(t / L * 8) % 8] * t) * env(t, L))


def shield():  # shot bounces off a force field: bright ringing sine with wobble
    L = 0.25
    return render(L, lambda t: 0.35 * math.sin(2 * math.pi * 1250 * t + 3 * math.sin(2 * math.pi * 40 * t)) * env(t, L))


def hum():  # night ambience: 4 s seamless loop of a low two-tone drone
    L = 4.0  # 55 Hz and 82.5 Hz both fit a whole number of cycles in 4 s, so the loop has no click
    return render(L, lambda t: 0.18 * math.sin(2 * math.pi * 55 * t) + 0.08 * math.sin(2 * math.pi * 82.5 * t)
                  * (0.6 + 0.4 * math.sin(2 * math.pi * 0.25 * t)))


def save(path, samples):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32000)) for s in samples))


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "..", "assets", "sounds")
    os.makedirs(out, exist_ok=True)
    for name in ("blip", "zap", "boom", "glitch", "shield", "hum"):
        save(os.path.join(out, name + ".wav"), globals()[name]())
        print("wrote", name + ".wav")
