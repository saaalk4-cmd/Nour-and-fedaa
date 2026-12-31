"""The phone's screen in numbers: its dots, and how clear the phone's own icons are.

With no picture library on the machine, `screencap` gives the dots as they are.
"""
import struct
import subprocess
from collections import Counter
from typing import NamedTuple


class Screen:
    """What is on the phone's screen now."""

    def __init__(self) -> None:
        # Android 7's emulator now and then sends a part of the picture and says
        # nothing, and then every dot would be read from another place.
        for left in range(4, -1, -1):
            try:
                self.raw = subprocess.run(
                    ['adb', 'exec-out', 'screencap'], stdin=subprocess.DEVNULL,
                    check=True, capture_output=True, timeout=60).stdout
                self.wide, self.tall = struct.unpack('<2I', self.raw[:8])
            except (subprocess.CalledProcessError, struct.error):
                if not left:
                    raise
                continue
            # The size and the kind come first: 12 bytes, and 16 from Android 9 on.
            self.start = len(self.raw) - self.wide * self.tall * 4
            if self.start >= 12:
                return
        raise RuntimeError(f'only {len(self.raw)} bytes of a screen of '
                           f'{self.wide}x{self.tall}, five times')

    def dots(self, left: int, top: int, right: int, bottom: int,
             step: tuple[int, int]) -> list[tuple[int, int, int]]:
        """The dots of a part of the screen, [step] apart across and down."""
        across, down = step
        return [tuple(self.raw[(at := self.start + 4 * (y * self.wide + x)):at + 3])
                for y in range(top, bottom, down) for x in range(left, right, across)]


def light(color: tuple[int, int, int]) -> float:
    r, g, b = (c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4
               for c in (c / 255 for c in color))
    return .2126 * r + .7152 * g + .0722 * b


def contrast(one: tuple[int, int, int], other: tuple[int, int, int]) -> float:
    dark, bright = sorted((light(one) + .05, light(other) + .05))
    return bright / dark


class Icon(NamedTuple):
    """What stands on a part of the screen: its color, and its contrast with the rest."""

    contrast: float
    color: str
    behind: str

    def __str__(self) -> str:
        return f'{self.contrast:.1f} of {self.color} on {self.behind}'


def clear(dots: list[tuple[int, int, int]]) -> Icon:
    """What stands on [dots]: whatever is not the color most of them have."""
    behind = Counter(dots).most_common(1)[0][0]
    all_ = sorted((contrast(dot, behind), dot) for dot in dots)
    # An icon covers more than one dot in a hundred of its place, a stray star less.
    much, color = all_[-len(all_) // 100]
    return Icon(much, bytes(color).hex(), bytes(behind).hex())


def bars(density: int) -> dict[str, Icon]:
    """How clear the phone's clock, battery and home button are on this page.

    Android 8 and older have the clock beside the battery, and maybe nothing left."""
    now, dp = Screen(), density / 160
    wide, tall, third, top = now.wide, now.tall, now.wide // 3, int(20 * dp)
    return {
        'left': clear(now.dots(0, 0, third, top, (2, 2))),
        'right': clear(now.dots(2 * third, 0, wide, top, (2, 2))),
        'buttons': clear(now.dots(wide // 2 - int(32 * dp), tall - int(44 * dp),
                                  wide // 2 + int(32 * dp), tall - int(4 * dp), (2, 2))),
    }
