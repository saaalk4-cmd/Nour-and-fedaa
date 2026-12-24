#!/usr/bin/env python3
"""حارس الخصوصية: يقارن صلاحيات الـAPK بما نعلنه في docs/play-data-safety.md.

    aapt2 dump permissions app-release.apk > perms.txt
    python3 tool/ci/check_permissions.py perms.txt

- يطبع القائمة كاملة كملاحظة (annotation) في كل بناء.
- صلاحية حساسة (إعلانات، موقع، كاميرا، جهات اتصال، ملفات، ...) ⇒ يفشل.
- صلاحية جديدة غير حساسة ⇒ تحذير فقط: تُراجَع وتُضاف للجدول في
  docs/play-data-safety.md ولـDECLARED هنا.
"""
import os
import re
import sys

# المعلَنة في docs/play-data-safety.md وسببها.
DECLARED = {
    'android.permission.INTERNET': 'الحساب والمزامنة وتحميل المصحف والتلاوة',
    'android.permission.ACCESS_NETWORK_STATE': 'مكتبات Firebase تعرف وجود الاتصال',
    'android.permission.RECORD_AUDIO': '«سمّعني»: تسجيل على الهاتف فقط',
    'android.permission.POST_NOTIFICATIONS': 'تذكيرات ولي الأمر المحلية',
    'android.permission.VIBRATE': 'اهتزاز التذكير',
    'android.permission.RECEIVE_BOOT_COMPLETED': 'إعادة جدولة التذكير بعد التشغيل',
    'android.permission.WAKE_LOCK': '«ركن الاستماع»: يكمل والشاشة مطفأة',
    'android.permission.FOREGROUND_SERVICE': '«ركن الاستماع»: يكمل والشاشة مطفأة',
    'android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK':
        '«ركن الاستماع»: نوع الخدمة تشغيل صوت لا غير',
    # تضيفها مكتبات Google نفسها (ظهرت في أول تشغيل للحارس، ١٠ ديسمبر ٢٠٢٦):
    'android.permission.USE_BIOMETRIC': 'مكتبة Credential Manager للدخول بجوجل، لا يستخدمها التطبيق',
    'android.permission.USE_FINGERPRINT': 'مكتبة Credential Manager للدخول بجوجل، لا يستخدمها التطبيق',
    'com.google.android.providers.gsf.permission.READ_GSERVICES':
        'مكتبات Google Play services (Firebase والدخول بجوجل)',
}

# صلاحية داخلية تضيفها AndroidX لكل تطبيق (مستوى signature، لا تمس المستخدم).
INTERNAL = re.compile(r'\.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION$')

SENSITIVE = re.compile(
    r'AD_ID|ADSERVICES|LOCATION|CAMERA|CONTACTS|GET_ACCOUNTS|READ_PHONE|'
    r'CALL_LOG|CALL_PHONE|SMS|MMS|CALENDAR|BODY_SENSORS|ACTIVITY_RECOGNITION|'
    r'EXTERNAL_STORAGE|READ_MEDIA_|MANAGE_|BLUETOOTH|NEARBY_WIFI|EXACT_ALARM|'
    r'SYSTEM_ALERT_WINDOW|INSTALL_PACKAGES|QUERY_ALL_PACKAGES|PACKAGE_USAGE|'
    r'ACCESSIBILITY|FOREGROUND_SERVICE_(MICROPHONE|CAMERA|LOCATION)|'
    r'BILLING|NFC|HEALTH')


def parse(text: str) -> list:
    """أسماء uses-permission من ناتج aapt2 (بالصيغتين القديمة والجديدة)."""
    names = []
    for line in text.splitlines():
        line = line.strip()
        if not line.startswith('uses-permission'):
            continue
        m = re.search(r"name='([^']+)'", line) or \
            re.match(r'uses-permission[\w-]*:\s*(\S+)', line)
        if m and m.group(1) not in names:
            names.append(m.group(1))
    return names


def check(names: list) -> tuple:
    """يعيد (حساسة، جديدة غير معلنة)."""
    sensitive, unknown = [], []
    for n in names:
        if INTERNAL.search(n) or n in DECLARED:
            continue
        (sensitive if SENSITIVE.search(n) else unknown).append(n)
    return sensitive, unknown


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    names = parse(open(sys.argv[1], encoding='utf-8').read())
    if not names:
        print('::error title=الصلاحيات::لم أجد أي uses-permission في الناتج')
        return 1
    short = ' '.join(n.rsplit('.', 1)[-1] for n in names)
    print(f'::notice title=صلاحيات الـAPK::{short}')
    sensitive, unknown = check(names)
    for n in unknown:
        print(f'::warning title=صلاحية جديدة::{n} غير معلنة في '
              'docs/play-data-safety.md، راجعها وأضفها')
    for n in sensitive:
        print(f'::error title=صلاحية حساسة::{n} تخالف سياسة الخصوصية')
    summary = os.environ.get('GITHUB_STEP_SUMMARY')
    if summary:
        with open(summary, 'a', encoding='utf-8') as f:
            f.write('### صلاحيات الـAPK\n')
            for n in names:
                why = DECLARED.get(n, 'داخلية' if INTERNAL.search(n) else '⚠️ غير معلنة')
                f.write(f'- `{n}`: {why}\n')
    return 1 if sensitive else 0


if __name__ == '__main__':
    sys.exit(main())
