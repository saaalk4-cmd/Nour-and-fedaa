"""What the walk test needs done from outside the app.

integration_test/first_day_test.dart asks for it over `adb reverse`, and waits
for the answer, so nothing is missed and nothing is guessed:

    /shot/home    save the whole phone screen to build/phone/home.png
                  (SHOTS=console: taken by the emulator, not by Android;
                  SHOTS=none: no pictures)
    /mic          allow the microphone, as a parent would
    /offline      turn Wi-Fi and mobile data off
    /online       turn them back on

    python3 tool/ci/phone_hands.py 8765 build/phone
"""
import os
import re
import subprocess
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

APP = 'com.buraq.buraq'


def adb(*args: str) -> bytes:
    return subprocess.run(['adb', *args], stdin=subprocess.DEVNULL, check=True,
                          capture_output=True, timeout=60).stdout


class Hands(BaseHTTPRequestHandler):
    out: Path

    def work(self, what: str) -> str:
        if shot := re.fullmatch(r'shot/(\w+)', what):
            how, png = os.environ.get('SHOTS'), self.out / f'{shot[1]}.png'
            if how == 'none':
                return 'no picture'
            if how == 'console':
                adb('emu', 'screenrecord', 'screenshot', str(png.resolve()))
            else:
                png.write_bytes(adb('exec-out', 'screencap', '-p'))
            return f'{png.stat().st_size // 1024} KB'
        if what == 'mic':
            adb('shell', 'pm', 'grant', APP, 'android.permission.RECORD_AUDIO')
        elif what in ('offline', 'online'):
            on = 'enable' if what == 'online' else 'disable'
            said = adb('shell', f'svc wifi {on}; svc data {on} 2>&1')
            return said.decode(errors='replace').strip() or 'ok'
        else:
            raise ValueError(f'unknown: {what}')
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
