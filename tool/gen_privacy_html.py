#!/usr/bin/env python3
"""يولّد docs/site/privacy.html من docs/privacy-policy-ar.md.

    python3 tool/gen_privacy_html.py          # يكتب الصفحة
    python3 tool/gen_privacy_html.py --check  # يفشل لو الصفحة لا تطابق المصدر (CI)

يدعم ما تستخدمه السياسة فقط: # و## وفقرات وقوائم «- » و**عريض** و`كود`.
سطور «> » ملاحظات داخلية للمسودة فلا تظهر في الصفحة المنشورة.
"""
import html
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / 'docs' / 'privacy-policy-ar.md'
OUT = ROOT / 'docs' / 'site' / 'privacy.html'

HEAD = (
    '<!doctype html>\n'
    '<html lang="ar" dir="rtl"><head><meta charset="utf-8">'
    '<meta name="viewport" content="width=device-width,initial-scale=1">'
    '<title>سياسة الخصوصية — براق</title>'
    '<style>:root{--bg:#FBF3E4;--fg:#0E1630;--accent:#DDAF68}\n'
    '@media (prefers-color-scheme: dark){:root{--bg:#0E1630;--fg:#FBF3E4}}\n'
    "body{background:var(--bg);color:var(--fg);font-family:system-ui,'Segoe UI',"
    'Tahoma,sans-serif;line-height:1.8;margin:0}\n'
    'main{max-width:720px;margin:0 auto;padding:24px 16px}h1{font-size:1.6rem}'
    'h2{font-size:1.2rem;border-bottom:2px solid var(--accent);'
    'padding-bottom:4px;margin-top:2rem}\n'
    'a{color:inherit}</style></head><body><main>\n'
)
TAIL = ('<p><a href="delete-account.html">طلب حذف الحساب</a></p>\n'
        '</main></body></html>\n')


def inline(text: str) -> str:
    out = html.escape(text, quote=False)
    out = re.sub(r'\*\*(.+?)\*\*', r'<strong>\1</strong>', out)
    out = re.sub(r'`(.+?)`', r'<code>\1</code>', out)
    return out


def render(md: str) -> str:
    lines = []
    in_list = False
    for raw in md.splitlines():
        line = raw.rstrip()
        if line.startswith('- '):
            if not in_list:
                lines.append('<ul>')
                in_list = True
            lines.append(f'<li>{inline(line[2:])}</li>')
            continue
        if in_list:
            lines.append('</ul>')
            in_list = False
        if not line or line.startswith('>'):
            continue
        if line.startswith('## '):
            lines.append(f'<h2>{inline(line[3:])}</h2>')
        elif line.startswith('# '):
            lines.append(f'<h1>{inline(line[2:])}</h1>')
        else:
            lines.append(f'<p>{inline(line)}</p>')
    if in_list:
        lines.append('</ul>')
    return HEAD + '\n'.join(lines) + '\n' + TAIL


def main() -> int:
    page = render(SRC.read_text(encoding='utf-8'))
    if '--check' in sys.argv:
        if OUT.read_text(encoding='utf-8') != page:
            print('docs/site/privacy.html لا يطابق docs/privacy-policy-ar.md: '
                  'شغّل python3 tool/gen_privacy_html.py')
            return 1
        print('privacy.html مطابق للمصدر')
        return 0
    OUT.write_text(page, encoding='utf-8')
    print(f'كُتب {OUT.relative_to(ROOT)}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
