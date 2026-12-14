"""يولّد أصوات التفاعل القصيرة في assets/sfx/ (موجات جيبية، بلا ترخيص).

تشغيل: python3 tool/gen_sfx.py
"""
import math
import random
import struct
import wave

SR = 22050


def write(name, samples):
    peak = max(1e-9, max(abs(s) for s in samples))
    with wave.open(f"assets/sfx/{name}.wav", "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(s / peak * 0.8 * 32767)) for s in samples))


def bell(f, dur, decay, start, buf):
    n, o = int(dur * SR), int(start * SR)
    for i in range(n):
        t = i / SR
        env = math.exp(-decay * t) * min(1, t * 400)
        v = env * (math.sin(2 * math.pi * f * t) + 0.35 * math.sin(2 * math.pi * 2 * f * t)
                   + 0.12 * math.sin(2 * math.pi * 3.01 * f * t))
        if o + i < len(buf):
            buf[o + i] += v


def make(total):
    return [0.0] * int(total * SR)


def main():
    b = make(0.06)  # لمسة: نقرة خشبية ناعمة
    for i in range(len(b)):
        t = i / SR
        b[i] = math.exp(-90 * t) * math.sin(2 * math.pi * 1500 * t) * min(1, t * 2000)
    write("tap", b)

    b = make(0.6)  # صحيح: جرسان صاعدان
    bell(1046.5, 0.6, 7, 0, b)
    bell(1568, 0.5, 7, 0.09, b)
    write("correct", b)

    b = make(0.3)  # خطأ: نغمة منخفضة لطيفة، لا صفّارة
    for i in range(len(b)):
        t = i / SR
        b[i] = math.exp(-9 * t) * math.sin(2 * math.pi * (330 - 180 * t) * t) * min(1, t * 300)
    write("wrong", b)

    b = make(1.2)  # احتفال: سلّم صاعد ولمعة
    for k, f in enumerate([523.25, 659.25, 783.99, 1046.5]):
        bell(f, 0.9, 4.5, 0.1 * k, b)
    for k, f in enumerate([2093, 2637, 3136]):
        bell(f, 0.3, 14, 0.45 + 0.07 * k, b)
    write("cheer", b)

    b = make(0.16)  # فرقعة بالون: نفخة قصيرة ثم «بُب» تهبط نغمتها
    rnd = random.Random(7)
    ph = 0.0
    for i in range(len(b)):
        t = i / SR
        ph += 2 * math.pi * (170 + 650 * math.exp(-32 * t)) / SR
        noise = (rnd.random() * 2 - 1) * math.exp(-150 * t)
        bloop = math.exp(-30 * t) * math.sin(ph)
        b[i] = (0.5 * noise + 0.85 * bloop) * min(1, t * 3000)
    write("pop", b)


if __name__ == "__main__":
    main()
