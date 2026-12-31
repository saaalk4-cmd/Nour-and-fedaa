"""Runs the walk test on the phone, and does for it what the app itself cannot.

It opens the app, and integration_test/first_day_test.dart asks it for things
over `adb reverse`. The test waits for each answer, so nothing is missed and
nothing is guessed:

    /opened         the app has just started: once, and never again
    /shot/home/48   save the whole phone screen to build/phone/home.png, and say how
                    clear the phone's own clock and buttons are on the page. The app
                    sees buttons of 48 dp over its foot. Where one of them is lost
                    the walk goes on, but it does not pass
    /keyboard       from now on the phone's own keyboard opens for whoever writes,
                    though an emulator has keys of its own
    /type/words     type them, and press the button in the keyboard's corner
    /front          close what the phone itself put in front of the app, such as its
                    offer to keep a password
    /look           give the phone another look, as a new wallpaper does
    /agree          Android asks whether the app may stay alone on the screen: say yes
    /held           now the child has the phone: neither Home, nor Back, nor the list
                    of apps, nor another app may take the app's place
    /allow          Android asks whether the app may use the microphone: say yes
    /pin            keep the app alone on the screen without asking anybody
    /rings          somebody calls, and the phone rings on
    /answered       what is in front once the parent has the phone back; the call ends
    /lock           from now on the phone has a lock of its own, 1111
    /unlock         what the phone does with its lock once the app lets it go; open it
    /notifications  allow notifications, as a parent would
    /tours          answers "only" if the walk is to end once every screen was open
    /offline        turn Wi-Fi and mobile data off
    /back           press Android's Back button
    /away/30        press Home, and open the app again after 30 seconds
    /impatient      from now on the screen goes off after 15 seconds
    /awake/40       watch the screen for 40 seconds: it must stay on. From now on the
                    phone is patient again
    /asleep         make it impatient once more, wait until the screen goes off by
                    itself, and wake the phone: from now on it is patient
    /night/100      the sound must obey a headset's button; then turn the screen off
                    and put the phone in its deepest sleep: the sound must obey the
                    button there too, and go on for 100 seconds
    /silent         nothing of the app may be left playing, nor its service
    /shared         the picture a parent sends must be in Android's own window for
                    sharing; that window is closed again
    /reminder/17    move the clock to 5 pm: the parents' reminder must appear,
                    or when the hour is over where Android may hold it back
    /finished/passed    the test's own verdict, and the exit code here

When the walk has passed, Android is restarted: the reminders still to come must
be back without anybody opening the app.

With TOURS=10 in the environment the walk is made ten times instead, each from an
empty phone and only as far as every screen: to meet a rare fault once more, and
to read in the log where it is.

The walk needs no debug build this way, and no Flutter on the machine: the phone
gets a release build, shrunk like the one families download.

    python3 tool/ci/phone_hands.py 8765 build/phone
"""
import functools
import os
import re
import subprocess
import sys
import time
from datetime import datetime, timedelta
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

from screen import Icon, Screen, bars, contrast

APP = 'com.buraq.buraq'
API = int(os.environ.get('API') or 99)
# Android 10 and older cut the internet only for root.
ROOT = 'su 0 ' if API < 30 else ''
OUT = Path(sys.argv[2])
TOURS = int(os.environ.get('TOURS') or 0)
# No step of the walk is this quiet, unless the app is stuck or gone.
SILENCE = 330
# And it says its first word within seconds.
FIRST_WORD = 90


def adb(*args: str) -> bytes:
    return subprocess.run(['adb', *args], stdin=subprocess.DEVNULL, check=True,
                          capture_output=True, timeout=60).stdout


def phone(command: str, twice: bool = True) -> str:
    """Run a command on the phone.

    Android 8 and older now and then end one without a word (adb says 255), and
    it is run again. Not if doing it [twice] matters: it was most likely done.
    """
    for left in (2, 1, 0):
        try:
            return adb('shell', command).decode(errors='replace').strip()
        except subprocess.CalledProcessError as e:
            if e.returncode != 255 or not left:
                raise
            if not twice:
                return ''
            time.sleep(1)


def until(what: str, seconds: int, happened) -> float:
    """Ask every two seconds; returns how long it took."""
    since = time.monotonic()
    while not happened():
        if time.monotonic() - since > seconds:
            raise RuntimeError(f'not within {seconds} s: {what}')
        time.sleep(2)
    return time.monotonic() - since


@functools.cache
def density() -> int:
    return int(phone('wm density').split()[-1])


def shot(name: str) -> str:
    png = OUT / f'{name}.png'
    for _ in range(5):
        # Every PNG ends so, unless only a part of it came.
        if (picture := adb('exec-out', 'screencap', '-p')).endswith(b'IEND\xaeB`\x82'):
            break
    png.write_bytes(picture)
    said = f'{png.stat().st_size // 1024} KB, {_bars()}'
    for _ in range(2):
        if not _faint:
            break
        # Android fades its icons from one color to the other, so once more.
        time.sleep(1.5)
        said += f'; and then {_bars()}'
    if _faint:
        print(f'BURAQ faint on {name}: {", ".join(_faint)}. {_asked()}')
    return said


# The dark buttons are a solid grey: 5 on our light pages, and 3.3 on a night one,
# where white ones were asked for.
LEAST = {'left': 3, 'right': 3, 'buttons': 4}
_seen: dict[str, Icon] = {}
_faint: list[str] = []


def _bars() -> str:
    """The phone's clock, battery and home button on this page, and those lost on it."""
    _seen.update(bars(density()))
    _faint[:] = [name for name, icon in _seen.items() if icon.contrast < LEAST[name]]
    return ', '.join(f'{name} {icon}' for name, icon in _seen.items())


lost: list[str] = []
# Pages whose buttons are faint by the launcher's own doing.
launchers: list[str] = []


def page(name: str, foot: str) -> str:
    """A page of the app itself. What is lost on it fails the walk, when it is over.

    With the three buttons the app sees 48 dp of them over its foot, and before
    Android 10 none: there they are under it. Nor on 10 itself while the keyboard
    is open: there Flutter counts them as a part of the keyboard. And whatever the
    Android, they then stand on the phone's keyboard, in its colors and not ours.
    """
    said = shot(name)
    if 'buttons' in _faint and name == 'keyboard':
        _faint.remove('buttons')
    if 'buttons' in _faint and _launchers_color():
        _faint.remove('buttons')
        launchers.append(name)
    if _faint:
        lost.append(f'{", ".join(_faint)} on {name}')
    if int(foot) != (48 if API > 29 or API == 29 and name != 'keyboard' else 0):
        lost.append(f'the buttons, for the app sees {foot} dp of them on {name}')
    return said


def _asked() -> str:
    """What the page asked of Android for its bars, in Android's own words."""
    window = phone('dumpsys window windows | grep -A 30 "Window{.*' + APP + '/" | '
                   'grep -oE "(sysui|vsysui|apr|bhv|fmt)=[^=]*" || true')
    light = phone('dumpsys activity service com.android.systemui/.SystemUIService '
                  'LightBarController | grep -iE "nav|appearance" | head -12 || true')
    mode = phone('settings get secure navigation_mode; getprop qemu.hw.mainkeys')
    return ' | '.join(' '.join(part.split()) for part in (window, light, mode))


def _launchers_color() -> bool:
    """Whether the buttons are faint in a color that no app can change.

    From Android 15 on the launcher draws the three buttons, not System UI. The one
    in the emulator's Android 15 (AE3A.240806.043) is told what the page asks for,
    0 for white buttons and 1 for dark ones, and draws a dark grey of its own in the
    place of both. There the page answers for what it asked: that must be clear.
    """
    told = dict(re.findall(r'(m\w*NavButton\w*)=([\d.]+)', phone(
        'dumpsys activity service TouchInteractionService | grep NavButton || true')))
    if any(float(told.get(own, 0)) < 1 for own in (
            'mOnTaskbarBackgroundNavButtonColorOverride',
            'mOnBackgroundNavButtonColorOverrideMultiplier')):
        return False
    behind = tuple(bytes.fromhex(_seen['buttons'].behind))
    dark = tuple(int(c * .4) for c in behind)  # black, 60% of it
    asked = dark if float(told['mTaskbarNavButtonDarkIntensity']) > .5 else (255,) * 3
    return contrast(asked, behind) >= LEAST['buttons']


opened: list[bool] = []


def first_time() -> str:
    if opened:
        raise RuntimeError('Android closed the app and opened it from its start: '
                           + phone('logcat -b events -d | grep relaunch || true'))
    opened.append(True)
    return ''


def typed(words: str) -> None:
    phone(f'input text {words}', twice=False)
    phone('input keyevent KEYCODE_ENTER', twice=False)


def front() -> str:
    until('some window is in front', 20, lambda: keys_go_to() not in ('', 'null'))
    if APP in (window := keys_go_to()):
        return ''
    phone('input keyevent KEYCODE_BACK', twice=False)
    until(f'the app is in front again, not {window}', 20, lambda: APP in keys_go_to())
    return f'{window} was in front'


def look() -> str:
    """The colours of a new wallpaper are an "overlay", and so are the buttons.

    For any of them Android closes the open app and opens it from its start,
    unless the app says it needs none of that (configure_android.py). Older
    Android does not ask, but there only a new theme from the settings does it.
    """
    if API < 31:
        return 'colours follow the wallpaper from Android 12 on'
    for change in ('disable', 'enable'):
        phone(f'cmd overlay {change} com.android.internal.systemui.navbar.threebutton')
        time.sleep(4)
    return ''


def windows() -> list[str]:
    """The names of the windows on the screen, the one in front first."""
    return re.findall(r'Window #\d+ Window\{\w+ u\d+ ([^}]*)\}',
                      phone('dumpsys window windows'))


def alone() -> bool:
    """Whether Android keeps the app alone on the screen: "app pinning"."""
    return 'mLockTaskModeState=PINNED' in phone('dumpsys activity activities')


def agree() -> str:
    """Say yes to Android's own question, whether the app may stay alone.

    Its window takes no keys, so nothing can be asked where its button is. That is
    40 dp from the right side, over a picture of the phone's three buttons.
    """
    until('Android asks', 30, lambda: any('ScreenPinning' in w for w in windows()))
    time.sleep(1)  # it slides in
    shot('asked')
    dp = density() / 160
    wide, tall = map(int, re.findall(r'(\d+)x(\d+)', phone('wm size'))[-1])
    for up in range(56, int(tall / dp * .7), 24):
        phone(f'input tap {wide - 76 * dp:.0f} {tall - up * dp:.0f}')
        time.sleep(1)
        if alone():
            return f'its button is {up} dp over the foot'
    raise RuntimeError(f'no button there says yes: {windows()}')


def held() -> str:
    for what, command in (
            ('Home', 'input keyevent KEYCODE_HOME'),
            ('Back', 'input keyevent KEYCODE_BACK'),
            ('the list of apps', 'input keyevent KEYCODE_APP_SWITCH'),
            ('another app', 'am start -a android.settings.SETTINGS 2>&1 || true')):
        said = phone(command, twice=False)
        time.sleep(3)
        if APP not in (front := keys_go_to()) or not alone():
            raise RuntimeError(f'{what} took the app\'s place: {front} {said}')
    return ' '.join(said.split())


def allow() -> str:
    """Press the button that allows, in the window Android asks with."""
    until('Android asks', 30, lambda: 'GrantPermissions' in keys_go_to())
    for _ in range(5):
        time.sleep(2)
        phone('uiautomator dump /sdcard/asked.xml 2>&1 || true')
        page = phone('cat /sdcard/asked.xml || true')
        if button := re.search(r':id/(permission_allow\w*)"[^>]*'
                               r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', page):
            break
    else:
        raise RuntimeError(f'no button there allows: {page[:3000]}')
    left, top, right, bottom = map(int, button.groups()[1:])
    phone(f'input tap {(left + right) // 2} {(top + bottom) // 2}', twice=False)
    until('the app is in front again', 20, lambda: APP in keys_go_to())
    return button[1]


def pin() -> str:
    task = re.search(r'#(\d+)[^\n]*' + re.escape(APP),
                     phone('dumpsys activity activities'))
    said = phone(f'am task lock {task[1]} 2>&1')
    until('the app is alone', 20, alone)
    return said


def state() -> str:
    """Everything about calls, locks and windows that may matter."""
    asked = (
        "dumpsys telephony.registry | grep -m2 mCallState",
        "dumpsys telecom | grep -iE 'state|ring' | head -8",
        "dumpsys statusbar | grep -iE 'disable' | head -8",
        "dumpsys window | grep -iE 'lockscreen|keyguard' | head -8",
        "dumpsys activity activities | grep -iE 'keyguard|mLockTask|ResumedActivity' | head -8",
    )
    said = [' '.join(phone(f'{a} || true').split()) for a in asked]
    return '\n  '.join([f'keys go to {keys_go_to()}', f'windows {windows()[:14]}', *said])


def changed(one: Screen, other: Screen) -> str:
    """How much of each strip of 40 dp, from the top, is another picture."""
    strip = int(40 * density() / 160)
    said = []
    for top in range(0, strip * 8, strip):
        a, b = (s.dots(0, top, s.wide, top + strip, (4, 4)) for s in (one, other))
        said.append(sum(max(abs(p - q) for p, q in zip(x, y)) > 40
                        for x, y in zip(a, b)) * 100 // len(a))
    return f'changed from the top, in hundredths: {said}'


def rings() -> str:
    before = Screen()
    said = adb('emu', 'gsm', 'call', '5551234').decode(errors='replace').strip()
    time.sleep(10)
    now = Screen()
    shot('rings')
    return f'{said}; {changed(before, now)}\n  {state()}'


def loose() -> str:
    said = phone('am task lock stop 2>&1 || true')
    open_app()
    until('the app is in front again', 20, lambda: APP in keys_go_to())
    return said


def answered() -> str:
    time.sleep(6)
    said = state()
    shot('answered')
    adb('emu', 'gsm', 'cancel', '5551234')
    time.sleep(3)
    open_app()
    until('the app is in front again', 20, lambda: APP in keys_go_to())
    return said


def unlock() -> str:
    time.sleep(6)
    said = [state()]
    shot('locked')
    wake()
    time.sleep(3)
    said.append(state())
    phone('input text 1111', twice=False)
    phone('input keyevent KEYCODE_ENTER', twice=False)
    time.sleep(5)
    said.append(state())
    said.append(phone('locksettings clear --old 1111 2>&1 || true'))
    return '\n  then '.join(said)


def awake() -> bool:
    return 'mWakefulness=Awake' in phone('dumpsys power')


def wake() -> None:
    phone('input keyevent KEYCODE_WAKEUP')
    phone('wm dismiss-keyguard || input keyevent KEYCODE_MENU')


def away(seconds: int) -> None:
    phone('input keyevent KEYCODE_HOME')
    time.sleep(seconds)
    open_app()


def patience(seconds: int) -> None:
    """How long the screen stays on when nobody touches it.

    What the walk taps is the app's own test at work, and no touch to Android.
    """
    phone(f'settings put system screen_off_timeout {seconds * 1000};'
          'svc power stayon false')


def stays_awake(seconds: int) -> None:
    since = time.monotonic()
    while (so_far := time.monotonic() - since) < seconds:
        if not awake():
            wake()
            raise RuntimeError(f'the screen went off after {so_far:.0f} s')
        time.sleep(2)
    patience(600)


def asleep() -> str:
    patience(15)
    took = until('the screen goes off', 240, lambda: not awake())
    time.sleep(5)
    patience(600)
    wake()
    return f'after {took:.0f} s'


def sound() -> int:
    """What Android knows of the app's sound: 3 playing, 2 paused, 0 none."""
    ours = re.search(rf'package={re.escape(APP)}\s.*?PlaybackState {{state=(?:\w+\()?(\d+)',
                     phone('dumpsys media_session'), re.S)
    return int(ours[1]) if ours else 0


def told() -> int:
    """How much Android has to show of what is heard: its name, the corner's, a picture."""
    ours = re.search(rf'package={re.escape(APP)}\s.*?metadata: ?size=(\d+)',
                     phone('dumpsys media_session'), re.S)
    return int(ours[1]) if ours else 0


def keys_go_to() -> str:
    """The window that gets what is typed."""
    return ' '.join(re.findall(r'mCurrentFocus=(.*)', phone('dumpsys window')))


def obeys(where: str, press: str) -> None:
    """A headset's button stops the sound, and starts it again."""
    for button, state in ('pause', 2), ('play', 3):
        phone(press.format(button.upper(), button))
        until(f'the button {button} works {where}', 20, lambda: sound() == state)


def night(seconds: int) -> str:
    try:
        # A wired headset's button is a key like any other: Android gives it to the
        # app on the screen, and that app must hand it on. Any other window does,
        # so none may be in front: a phone's "not responding", for one.
        until('the keys go to the app', 20, lambda: APP in keys_go_to())
        obeys('with the app on the screen', 'input keyevent KEYCODE_MEDIA_{0}')
        until('the lock screen has the name and the picture', 20, lambda: told() == 3)
        phone('input keyevent KEYCODE_SLEEP')
        until('the screen goes off', 30, lambda: not awake())
        # Android sleeps deeply only away from the charger, and after hours. Not here.
        phone('dumpsys battery unplug')
        asleep = phone('dumpsys deviceidle force-idle')
        # With the screen off a typed key reaches nobody, so Android is told itself.
        # Its command for that is broken in 12: "packageName may not be empty".
        if API not in (31, 32):
            obeys('with the screen off',
                  'media dispatch {1} || cmd media_session dispatch {1}')
        since = time.monotonic()
        while (so_far := time.monotonic() - since) < seconds:
            if sound() != 3:
                raise RuntimeError(f'silence after {so_far:.0f} s')
            time.sleep(5)
        return f'{asleep}, {phone("dumpsys deviceidle get deep || true")}'
    except RuntimeError:
        print('the keys go to', keys_go_to())
        print(phone('dumpsys media_session')[:6000])
        print(phone(f'dumpsys activity services {APP}')[:3000])
        raise
    finally:
        phone('dumpsys deviceidle unforce || true')
        phone('dumpsys battery reset')
        wake()


def silent() -> None:
    until('the sound is gone, and its service', 30, lambda: not sound() and
          'ListeningService' not in phone(f'dumpsys activity services {APP}'))


def shared() -> str:
    def window() -> str:
        front = keys_go_to()
        return '' if APP in front or '/' not in front else front

    until('Android asks where to send it', 40, window)
    time.sleep(3)  # it draws the picture
    asked = f'{window()} {shot("share")}'
    sent = phone(f'su 0 ls -l /data/data/{APP}/cache/share_plus')
    if '.png' not in sent:
        raise RuntimeError(f'{asked}, but there is no picture: {sent}')
    for _ in range(4):  # one phone may open an app of its own at once
        phone('input keyevent KEYCODE_BACK', twice=False)
        time.sleep(3)
        if APP in keys_go_to():
            return f'{asked}: {sent}'
    raise RuntimeError(f'the app is not back: {keys_go_to()}')


def backup() -> str:
    """Android's own copy, the one it keeps in the parents' Google account, is asked for.

    It must be told that this app allows none (configure_android.py).
    """
    flags = ' '.join(re.findall(r'lags=\[ (.*) \]', phone(f'dumpsys package {APP}')))
    if 'HAS_CODE' not in flags or 'ALLOW_BACKUP' in flags:
        raise RuntimeError(f'Android may copy the child\'s data: {flags}')
    phone('bmgr enable true')
    local = re.search(r'\S+LocalTransport', phone('bmgr list transports'))
    if local:
        phone(f'bmgr transport {local[0]}')
    says = phone(f'bmgr backupnow {APP} 2>&1 || true')
    if f'{APP} with result: Success' in says:
        raise RuntimeError(f'Android took a copy of the child\'s data: {says}')
    return ' | '.join(says.split('\n'))


def planned() -> list[str]:
    """Android's own note of each reminder still to come."""
    return re.findall(r'Alarm\{.* ' + re.escape(APP) + r'\}.*\n'
                      r'.*ScheduledNotificationReceiver\n.*\n.*',
                      phone('dumpsys alarm').replace('\r', ''))


def shown() -> str:
    """Android's own note of the app's notification, if there is one."""
    notes = phone('dumpsys notification --noredact')
    ours = re.search(rf'NotificationRecord\(\S+ pkg={re.escape(APP)} .*', notes)
    if not ours:
        return ''
    title = re.search(r'android\.title=.*', notes[ours.start():])
    return f'{ours[0]}\n{title and title[0]}'


def interface() -> tuple[str, int]:
    """The phone's own interface: its process, and how many times it crashed."""
    return (phone('pidof com.android.systemui || true'),
            phone('logcat -b crash -d').count('com.android.systemui'))


def reminder(hour: int) -> str:
    plans, before = planned(), interface()
    first, *_ = plans or ['nothing']
    print(first)
    if f' {hour}:00:00' not in first:
        raise RuntimeError(f'not planned for {hour}:00: {first}')
    if note := shown():
        raise RuntimeError(f'something was already shown: {note}')
    now = datetime.strptime(phone('date +%Y%m%d%H%M%S'), '%Y%m%d%H%M%S')
    due = now.replace(hour=hour, minute=0, second=1)
    if due <= now:
        due += timedelta(days=1)
    # From Android 12 on it may come late, unless the parent gives a special
    # permission. Here nothing else wakes the phone, so it comes at the very end.
    late = timedelta(**{unit: int(n or 0) for unit, n in re.search(
        r'window=\+?(?:(?P<hours>\d+)h)?(?:(?P<minutes>\d+)m)?'
        r'(?:(?P<seconds>\d+)s)?', first).groupdict().items()})
    if late > timedelta(hours=1):
        raise RuntimeError(f'Android may hold it back for {late}')
    due += late
    phone('settings put global auto_time 0')
    phone(f'su 0 date {due:%m%d%H%M%Y.%S}')
    took = until('the reminder appears', 120, shown)
    print(shown())
    wake()
    phone('cmd statusbar expand-notifications || true')
    time.sleep(4)
    shot('reminder')
    # The phone's own interface draws the notification: it must be well after it.
    time.sleep(10)
    if interface() != before:
        raise RuntimeError('the phone\'s own interface crashed:\n'
                           + phone('logcat -b crash -d')[-1500:])
    phone('cmd statusbar collapse || true')
    return (f'{len(plans)} planned, at most {late} late, '
            f'shown after {took:.0f} s')


def restart() -> str:
    before = len(planned())
    # Android itself, not the whole emulator: apps hear the same "just started".
    phone('su 0 setprop ctl.restart zygote')

    def back() -> bool:
        try:
            return len(planned()) == before
        except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
            return False  # still starting

    until('Android goes down', 60, lambda: not back())
    took = until(f'{before} reminders are back', 300, back)
    return f'{before} reminders are back after {took:.0f} s'


DEEDS = {
    'opened': first_time,
    'shot': page,
    'keyboard': lambda: phone(
        'settings put secure show_ime_with_hard_keyboard 1'),
    'type': typed,
    'front': front,
    'look': look,
    'agree': agree,
    'held': held,
    'allow': allow,
    'pin': pin,
    'loose': loose,
    'rings': rings,
    'answered': answered,
    'lock': lambda: phone('locksettings set-pin 1111 2>&1 || true'),
    'unlock': unlock,
    'notifications': lambda: phone(
        f'pm grant {APP} android.permission.POST_NOTIFICATIONS')
    if API >= 33 else 'no need before Android 13',
    'tours': lambda: 'only' if TOURS else 'no',
    'offline': lambda: phone(f'{ROOT}svc wifi disable 2>&1;'
                             f'{ROOT}svc data disable 2>&1'),
    'back': lambda: phone('input keyevent KEYCODE_BACK', twice=False),
    'away': lambda seconds: away(int(seconds)),
    'impatient': lambda: patience(15),
    'awake': lambda seconds: stays_awake(int(seconds)),
    'asleep': asleep,
    'night': lambda seconds: night(int(seconds)),
    'silent': silent,
    'shared': shared,
    'backup': backup,
    'reminder': lambda hour: reminder(int(hour)),
}


def open_app() -> None:
    phone(f'am start -n {APP}/.MainActivity')


def stuck() -> str:
    """What the threads that run and draw the app are waiting for."""
    threads = phone(f'su 0 debuggerd -b $(pidof {APP}) || true').replace('\r', '')
    (OUT / 'threads.txt').write_text(threads)
    return '\n\n'.join(re.findall(
        rf'"(?:{re.escape(APP)}|\d\.\w+|RenderThread)" .*(?:\n +#.*)*', threads))


class Hands(BaseHTTPRequestHandler):
    def do_GET(self) -> None:
        what, *how = self.path.strip('/').split('/')
        code, text = 200, 'ok'
        try:
            if what == 'finished':
                self.server.verdict, = how
            else:
                text = DEEDS[what](*how) or text
        except Exception as e:  # the test prints it and fails there
            code, text = 500, f'{e!r} {getattr(e, "stderr", b"") or b""}'
        self.server.heard = time.monotonic()
        body = text.encode()
        self.send_response(code)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *_: object) -> None:
        pass


def walk(server: HTTPServer) -> str:
    opened.clear()
    lost.clear()
    launchers.clear()
    server.verdict = ''
    open_app()
    server.heard = time.monotonic()
    chances = 1
    while not server.verdict:
        server.handle_request()
        quiet = time.monotonic() - server.heard
        if quiet > SILENCE:
            print(stuck())
            server.verdict = f'no word from the app for {SILENCE} s'
        elif quiet > FIRST_WORD and not opened and chances:
            # The emulator's graphics hung so once, on Android 10. It is said aloud,
            # with the proof: an app that hangs so on real phones must not hide here.
            chances = 0
            print('::warning::the app opened and never said a word, so it is '
                  f'opened once more. Its threads:\n{stuck()}')
            phone(f'am force-stop {APP}')
            open_app()
            server.heard = time.monotonic()
        elif not phone(f'pidof {APP} || true'):
            server.verdict = 'the app is gone'
    if launchers:
        print("::warning::the phone's launcher draws the three buttons in a color of its "
              f'own, faint on {", ".join(launchers)}. The app asked for a clear one there')
    if server.verdict == 'passed' and lost:
        server.verdict = f"the phone's own icons are lost: {'; '.join(lost)}"
    return server.verdict


def emulator_fell() -> str:
    """Where the app fell, if that was inside the emulator's own drawing library.

    Old ones keep one list of textures for all threads, with no lock, and Flutter
    draws from two: about one walk in a hundred on Android 7 ends there. A real phone
    has a library of its own maker instead, so a fall anywhere else is ours.
    """
    time.sleep(8)  # Android writes it down a moment later
    place = re.search(r'#00 pc .*', phone('logcat -d -s DEBUG'))
    return place[0] if place and 'libEGL_emulation.so' in place[0] else ''


def main() -> int:
    server = HTTPServer(('127.0.0.1', int(sys.argv[1])), Hands)
    server.timeout = 10
    verdict = walk(server)
    if verdict == 'the app is gone' and (place := emulator_fell()):
        print('::warning::the emulator itself fell while drawing, so the walk is '
              f'made once more, from an empty phone: {place}')
        phone(f'pm clear {APP}')
        verdict = walk(server)
    for tour in range(1, TOURS):
        if verdict != 'passed':
            break
        print(f'BURAQ tours done: {tour}')
        phone(f'pm clear {APP}')
        verdict = walk(server)
    if verdict == 'passed' and not TOURS:
        print(restart())
    print(f'BURAQ the walk: {verdict}')
    return verdict != 'passed'


if __name__ == '__main__':
    sys.exit(main())
