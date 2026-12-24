"""يجمع الإيموجي المستخدم في المحتوى والكود ويحطّ له صورة 3D من Fluent Emoji (رخصة MIT).

الاستخدام: python3 tool/emoji3d.py <مجلد assets في حزمة @lobehub/fluent-emoji-3d>
"""
import glob, os, re, sys
from PIL import Image

SRC = sys.argv[1]
OUT = 'assets/emoji'
SIZE = 160

# كل رمز يبدأ به ملف في الحزمة، عدا الأرقام و# و* (تبدأ بها رموز المفاتيح) و© و®.
STARTS = {int(f.split('-')[0].split('.')[0], 16) for f in os.listdir(SRC) if f.endswith('.webp')}

def is_emoji(c):
    return ord(c) > 0xFF and ord(c) in STARTS

def graphemes(text):
    out, cur, i = [], '', 0
    while i < len(text):
        c = text[i]
        o = ord(c)
        if cur and (o in (0xFE0F, 0x200D) or 0x1F3FB <= o <= 0x1F3FF or cur.endswith('‍')):
            cur += c
        elif is_emoji(c):
            if cur: out.append(cur)
            cur = c
        else:
            if cur: out.append(cur); cur = ''
        i += 1
    if cur: out.append(cur)
    return out

def code(g):
    return '-'.join(f'{ord(c):04x}' for c in g)

found = set()
for f in glob.glob('assets/content/**/*.json', recursive=True) + glob.glob('lib/**/*.dart', recursive=True):
    if f.endswith('.g.dart'): continue
    found.update(graphemes(open(f, encoding='utf-8').read()))

os.makedirs(OUT, exist_ok=True)
have, missing = {}, []
for g in sorted(found):
    k = code(g.replace('️', ''))
    for cand in (code(g), k, code(g.replace('️', '')) + '-fe0f'):
        p = os.path.join(SRC, cand + '.webp')
        if os.path.exists(p):
            dst = os.path.join(OUT, k + '.webp')
            if not os.path.exists(dst):
                Image.open(p).convert('RGBA').resize((SIZE, SIZE), Image.LANCZOS).save(dst, 'WEBP', quality=88, method=6)
            have[k] = g
            break
    else:
        missing.append(g)

for f in glob.glob(f'{OUT}/*.webp'):
    if os.path.basename(f)[:-5] not in have:
        print('لم يعد مستعملًا:', f)
        os.remove(f)

with open('lib/core/widgets/emoji_assets.g.dart', 'w', encoding='utf-8') as f:
    f.write('// ملف مولَّد من tool/emoji3d.py — لا تعدّله يدويًا.\n\n')
    f.write('const emojiAssets = <String>{\n')
    for k in sorted(have):
        f.write(f"  '{k}',\n")
    f.write('};\n')
print(len(have), 'صورة،', 'ناقص:', ' '.join(missing))
