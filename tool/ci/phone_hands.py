"""What the walk test needs done from outside the app.

integration_test/first_day_test.dart asks for it over `adb reverse`, and waits
for the answer, so nothing is missed and nothing is guessed:

    /shot/home    save the whole phone screen to build/phone/home.png
    /mic          allow the microphone, as a parent would
    /offline      turn Wi-Fi and mobile data off
    /back         press Android's Back button
    /away/30      press Home, and open the app again after 30 seconds
    /impatient    from now on the screen goes off after 15 seconds
    /awake/40     watch the screen for 40 seconds: it must stay on
    /asleep       wait until the screen goes off by itself, then wake the phone

    python3 tool/ci/phone_hands.py 8765 build/phone
"""
import os
import re
import subprocess
import sys
import time
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

APP = 'com.buraq.buraq'
# Android 10 and older cut the internet only for root.
ROOT = 'su 0 ' if int(os.environ.get('API') or 99) < 30 else ''


def adb(*args: str) -> bytes:
    return subprocess.run(['adb', *args], stdin=subprocess.DEVNULL, check=True,
                          capture_output=True, timeout=60).stdout


def phone(command: str) -> str:
    return adb('shell', command).decode(errors='replace').strip()


def awake() -> bool:
    return 'mWakefulness=Awake' in phone('dumpsys power')


def wake() -> None:
    phone('input keyevent KEYCODE_WAKEUP')
    phone('wm dismiss-keyguard || input keyevent KEYCODE_MENU')


class Hands(BaseHTTPRequestHandler):
    out: Path

    def work(self, asked: str) -> str:
        what, _, how = asked.partition('/')
        since = time.monotonic()
        if what == 'shot' and re.fullmatch(r'\w+', how):
            png = self.out / f'{how}.png'
            png.write_bytes(adb('exec-out', 'screencap', '-p'))
            return f'{png.stat().st_size // 1024} KB'
        if what == 'mic':
            phone(f'pm grant {APP} android.permission.RECORD_AUDIO')
        elif what == 'offline':
            return phone(f'{ROOT}svc wifi disable 2>&1;'
                         f'{ROOT}svc data disable 2>&1') or 'ok'
        elif what == 'back':
            phone('input keyevent KEYCODE_BACK')
        elif what == 'away':
            phone('input keyevent KEYCODE_HOME')
            time.sleep(int(how))
            phone(f'am start -n {APP}/.MainActivity')
        elif what == 'impatient':
            phone('settings put system screen_off_timeout 15000')
            phone('svc power stayon false')
        elif what == 'awake':
            while (seconds := time.monotonic() - since) < int(how):
                if not awake():
                    wake()
                    raise RuntimeError(f'the screen went off after {seconds:.0f} s')
                time.sleep(2)
        elif what == 'asleep':
            while awake():
                if time.monotonic() - since > 240:
                    raise RuntimeError('the screen never went off')
                time.sleep(2)
            seconds = time.monotonic() - since
            time.sleep(5)
            wake()
            return f'after {seconds:.0f} s'
        else:
            raise ValueError(f'unknown: {asked}')
        return 'ok'

    def do_GET(self) -> None:
        try:
            code, text = 200, self.work(self.path.strip('/'))
        except Exception as e:  # the test prints it and fails there
            code, text = 500, f'{e} {getattr(e, "stderr", b"") or b""}'
        body = text.encode()
        self.send_response(code)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *_: object) -> None:
        pass


if __name__ == '__main__':
    Hands.out = Path(sys.argv[2])
    HTTPServer(('127.0.0.1', int(sys.argv[1])), Hands).serve_forever()
