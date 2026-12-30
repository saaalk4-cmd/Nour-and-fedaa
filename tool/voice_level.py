#!/usr/bin/env python3
"""One loudness for every voice in the app.

The generator gives each clip its own level: the quietest question was 20 dB below the
loudest, and all of them were far below the app's own sounds and the reciter. A phone's
player can only turn a sound down, so the level has to be right in the files.

Nothing is encoded again. Every MP3 frame carries its own volume (global_gain, in steps of
1.5 dB), and that number is all that changes: same size, same length, same sound, and the
words still light up in time. Where a peak would be cut off, the frames around it rise
less, a step at a time.

  python3 tool/voice_level.py     brings new or changed voices to the level, then writes
                                  what every voice measures now in tool/voice_levels.tsv
                                  (needs ffmpeg and numpy)

test/voice_level_test.dart holds the files to that table.

Loudness is ITU-R BS.1770. One-channel speech at -19 LUFS is the usual -16 of a phone's
two speakers.
"""
import concurrent.futures as cf
import glob, hashlib, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TABLE = os.path.join(ROOT, 'tool', 'voice_levels.tsv')
TARGET = -19.0   # LUFS
CEILING = -0.5   # dBTP: the highest a peak may reach
STEP = 1.50515   # dB: one step of global_gain is a factor of 2 ** (1/4)
GRANULE = 576    # samples

BITRATE = {True: (0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320),
           False: (0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160)}
RATE = {True: (44100, 48000, 32000), False: (22050, 24000, 16000)}


def granules(mp3):
    """Where each granule keeps its global_gain (in bits), and the sample rate."""
    at = 0
    if mp3[:3] == b'ID3':
        at = 10 + (mp3[6] << 21 | mp3[7] << 14 | mp3[8] << 7 | mp3[9])
    places, rate, first = [], None, True
    while at < len(mp3):
        head = int.from_bytes(mp3[at:at + 4], 'big')
        mpeg1 = (head >> 19) & 3 == 3
        if head >> 21 != 0x7FF or (head >> 17) & 3 != 1 or (head >> 6) & 3 != 3 \
                or not (head >> 16) & 1 or (head >> 19) & 3 < 2:
            raise ValueError(f'not a one-channel MP3 frame without a checksum, at byte {at}')
        rate = RATE[mpeg1][(head >> 10) & 3]
        size = ((144 if mpeg1 else 72) * BITRATE[mpeg1][(head >> 12) & 15] * 1000 // rate
                + ((head >> 9) & 1))
        # The first frame only describes the file: no sound in it.
        if not (first and mp3[at:at + size].find(b'Info') > 0):
            places += [(at + 4) * 8 + n for n in ((39, 98) if mpeg1 else (30,))]
        first = False
        at += size
    return places, rate


def raised(mp3, places, steps):
    """The same file, each granule louder by its own number of steps."""
    out = bytearray(mp3)
    for bit, n in zip(places, steps):
        byte, over = bit >> 3, 8 - (bit & 7)
        two = out[byte] << 8 | out[byte + 1]
        gain = (two >> over) & 255
        gain = min(255, max(0, gain + int(n)))
        out[byte:byte + 2] = (two & ~(255 << over) | gain << over).to_bytes(2, 'big')
    return bytes(out)


def _ffmpeg(mp3, *how):
    done = subprocess.run(['ffmpeg', '-nostdin', '-hide_banner', '-threads', '1', *how],
                          input=mp3, capture_output=True)
    if done.returncode:
        raise RuntimeError(done.stderr.decode(errors='replace')[-400:])
    return done


def measure(mp3):
    """(loudness, highest peak) of a voice."""
    said = _ffmpeg(mp3, '-i', 'pipe:0', '-af', 'ebur128=peak=true', '-f', 'null', '-')
    said = said.stderr.decode(errors='replace').rpartition('Summary:')[2]
    return tuple(float(re.search(name + r':\s+(-?[\d.]+)', said)[1]) for name in ('I', 'Peak'))


def peaks(mp3, rate):
    """The highest peak of each granule's sound, in dB. Between samples too, so four times
    as many are looked at."""
    import numpy as np
    sound = np.frombuffer(
        _ffmpeg(mp3, '-flags2', '+skip_manual', '-i', 'pipe:0', '-ar', str(rate * 4),
                '-f', 'f32le', '-').stdout, dtype='<f4')
    whole = np.zeros(-(-len(sound) // (GRANULE * 4)) * GRANULE * 4, dtype='f4')
    whole[:len(sound)] = np.abs(sound)
    return 20 * np.log10(np.maximum(whole.reshape(-1, GRANULE * 4).max(axis=1), 1e-7))


def rises(high, count, rise, ceiling):
    """How many steps each granule goes up: `rise`, and less where its sound would pass the
    ceiling. It comes down a step in each granule, and goes back up in two."""
    import numpy as np
    room = np.minimum(rise, np.floor((ceiling - high) / STEP))
    room = np.concatenate([room, np.full(count + 2, rise)])
    # A granule is heard in its own time and in the next, and faintly after it.
    up = np.minimum(np.minimum(room[:count], room[1:count + 1]), room[2:count + 2])
    for n in range(count - 2, -1, -1):
        up[n] = min(up[n], up[n + 1] + 1)
    for n in range(1, count):
        up[n] = min(up[n], up[n - 1] + .5)
    return np.floor(up)


def levelled(mp3):
    """The voice at the level, with what it measures now."""
    places, rate = granules(mp3)
    high = peaks(mp3, rate)
    rise = round((TARGET - measure(mp3)[0]) / STEP)
    ceiling = CEILING
    for _ in range(8):
        new = raised(mp3, places, rises(high, len(places), rise, ceiling))
        loud, peak = measure(new)
        if peak > CEILING:
            ceiling -= peak - CEILING + .05
        elif loud < TARGET - STEP / 2:
            rise += 1  # what the peaks were kept from
        else:
            break
    return new, loud, peak


def mark(mp3):
    return hashlib.sha1(mp3).hexdigest()[:12]


def main():
    known = {}
    if os.path.exists(TABLE):
        with open(TABLE, encoding='utf-8') as table:
            for line in table:
                name, made, loud, peak = line.rstrip('\n').split('\t')
                known[name] = (made, float(loud), float(peak))

    def one(name):
        path = os.path.join(ROOT, name)
        with open(path, 'rb') as file:
            mp3 = file.read()
        if name in known and known[name][0] == mark(mp3):
            return name, known[name], False
        new, loud, peak = levelled(mp3)
        with open(path, 'wb') as file:
            file.write(new)
        return name, (mark(new), loud, peak), True

    names = sorted(os.path.relpath(f, ROOT) for f in glob.glob(
        os.path.join(ROOT, 'assets/audio/**/*.mp3'), recursive=True))
    with cf.ThreadPoolExecutor(os.cpu_count()) as together:
        voices = list(together.map(one, names))
    with open(TABLE, 'w', encoding='utf-8') as table:
        for name, (made, loud, peak), _ in voices:
            table.write(f'{name}\t{made}\t{loud}\t{peak}\n')
    print(f'{len(voices)} voices, {sum(new for *_, new in voices)} brought to the level')


if __name__ == '__main__':
    sys.exit(main())
