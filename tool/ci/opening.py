"""Watches the screen from the tap on the icon to the app's first page.

What Android shows until then is the app's own cream with its mark in the middle
(tool/ci/res), by day and in dark mode. A white or a black screen is a failure, and
so is a mark that never comes.

    python3 tool/ci/opening.py
"""
import struct
import subprocess
import sys
import time

APP = 'com.buraq.buraq'
CREAM, GOLD = (0xFB, 0xF3, 0xE4), (0xDD, 0xAF, 0x68)


def adb(*args: str) -> bytes:
    return subprocess.run(['adb', *args], stdin=subprocess.DEVNULL, check=True,
                          capture_output=True, timeout=60).stdout


def near(a, b) -> bool:
    return all(abs(x - y) <= 8 for x, y in zip(a, b))


def share(points: list, wanted) -> float:
    return sum(map(wanted, points)) / len(points)


def screen() -> tuple[str, str]:
    """What is on the screen now, in a word and in numbers."""
    for again in (True, True, False):
        try:
            raw = adb('exec-out', 'screencap')
            break
        except subprocess.CalledProcessError:
            if not again:
                raise
    wide, tall = struct.unpack('<2I', raw[:8])
    # Android 9 and newer say more before the picture.
    start = len(raw) - wide * tall * 4

    def points(left, top, right, bottom, n):
        return [tuple(raw[(at := start + 4 * (y * wide + x)):at + 3])
                for y in range(top, bottom, max(1, (bottom - top) // n))
                for x in range(left, right, max(1, (right - left) // n))]

    whole = points(0, 0, wide, tall, 24)
    # The mark is 160dp of a phone some 360dp to 411dp wide.
    middle = points(wide * 3 // 10, tall // 2 - wide // 10, wide * 7 // 10,
                    tall // 2 + wide // 10, 40)
    cream = share(whole, lambda p: near(p, CREAM))
    white = share(whole, lambda p: min(p) >= 250)
    black = share(whole, lambda p: max(p) <= 10)
    gold = share(middle, lambda p: near(p, GOLD))
    kind = ('white' if white > .8 else 'black' if black > .8 else
            'mark' if cream > .7 and gold > .1 else
            'cream' if cream > .9 else 'other')
    return kind, f'cream {cream:.0%}, white {white:.0%}, black {black:.0%}, gold {gold:.0%}'


def opened(mode: str) -> set[str]:
    """One start of the app: everything seen on the way."""
    adb('shell', f'am force-stop {APP}')
    adb('shell', 'input keyevent KEYCODE_HOME')
    time.sleep(2)
    # The phone's own first screen may be as dark as a fault is, and it is not one.
    home = screen()[0]
    seen, last = set(), None
    began = time.monotonic()
    start = subprocess.Popen(['adb', 'shell', f'am start -W -n {APP}/.MainActivity'],
                             stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
    done = None
    while done is None or time.monotonic() - done < 2:
        kind, numbers = now = screen()
        if seen or kind != home:
            seen.add(kind)
        if now != last:
            print(f'BURAQ opening, dark mode {mode}, {time.monotonic() - began:.2f} s: '
                  f'{kind} ({numbers})')
        last = now
        if done is None and (start.poll() is not None or time.monotonic() - began > 60):
            done = time.monotonic()
    return seen


def main() -> int:
    marks = 0
    for mode in ('no', 'yes'):
        # Android 9 and older have no dark mode to turn on.
        subprocess.run(['adb', 'shell', f'cmd uimode night {mode}'],
                       stdin=subprocess.DEVNULL, capture_output=True, timeout=60)
        for _ in range(3):
            seen = opened(mode)
            if seen & {'white', 'black'}:
                print('::error::a white or a black screen while the app opens')
                return 1
            # The phone may be quicker than the eye.
            if 'mark' in seen:
                marks += 1
                break
    adb('shell', 'cmd uimode night no || true')
    if marks < 2:
        print('::error::the mark was never on the screen while the app opened')
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
