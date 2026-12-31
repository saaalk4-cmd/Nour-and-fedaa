"""يجمع الإيموجي المستخدم في المحتوى والكود ويحطّ له صورة 3D من Fluent Emoji (رخصة MIT).

الاستخدام: python3 tool/emoji3d.py <مجلد assets في حزمة @lobehub/fluent-emoji-3d>

مفاتيح الحروف في الحزمة مكتوب عليها «abc»، فنمسحها ونكتب عليها حروفنا بخط التطبيق.
وعائلتها أمها بلا حجاب، فنركّب عائلتنا من رسومها: أم بخمار وأمامها أب وطفله.
ورموزها للانحناء والجثوّ ليست من الصلاة، فمكانها رسومنا التي وافق عليها المراجع.
"""
import glob, os, shutil, sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

SRC = sys.argv[1]
OUT = 'assets/emoji'
FONT = 'assets/fonts/BalooBhaijaan2-800.ttf'

# المفتاح: سطوره، ومقاس الحرف، والمسافة بين الحروف، وبين السطور (من 256).
LETTERS = {
    '1f524': (['أبت'], 84, 7, 0),
    '1f521': (['أب', 'جد'], 84, 18, 76),
}

# العائلة: الأب وطفله الواقفان أمام الأم.
FAMILIES = {
    '1f468-200d-1f469-200d-1f467': '1f468-200d-1f467',
    '1f468-200d-1f469-200d-1f466': '1f468-200d-1f466',
}
MOTHER = '1f9d5'

# هيئات الصلاة: tool/salah_figures/<اسم الهيئة>.webp كما وافق عليها المراجع الشرعي.
POSTURES = {
    '1f64c': 'takbir',
    '1f647': 'ruku',
    '1f9ce': 'sujood',
    '1f9ce-200d-2642': 'juloos',
}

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

def theirs(k):
    return Image.open(os.path.join(SRC, k + '.webp')).convert('RGBA')

def family(front):
    out = Image.new('RGBA', (256, 256))
    out.alpha_composite(theirs(MOTHER).resize((230, 230), Image.LANCZOS), (48, 24))
    out.alpha_composite(theirs(front), source=(37, 0))
    return out

def blank(key):
    """المفتاح بلا حروفه: ما تحتها يُكمَّل في كل صف مما على يمينها ويسارها."""
    letters = key.getchannel('R').point(lambda v: 255 * (v > 125)).filter(ImageFilter.MaxFilter(9))
    inside = Image.new('L', key.size)
    inside.paste(255, (32, 32, 228, 224))
    on = ImageChops.multiply(letters, inside).load()
    out = key.copy()
    px = out.load()
    for y in range(key.height):
        xs = [x for x in range(key.width) if on[x, y]]
        if not xs:
            continue
        a, b = xs[0] - 1, xs[-1] + 1
        for x in range(a + 1, b):
            t = (x - a) / (b - a)
            px[x, y] = tuple(round(p + (q - p) * t) for p, q in zip(px[a, y], px[b, y]))
    return out

def with_letters(key, rows, em, gap, step):
    big = 4
    w = key.width * big
    mask = Image.new('L', (w, w))
    pen = ImageDraw.Draw(mask)
    font = ImageFont.truetype(FONT, em * big)
    box = {c: font.getbbox(c, anchor='ls') for row in rows for c in row}
    # السطور فوق بعضها أعمدة: كل حرف في وسط عموده، والعمود بعرض أعرض حروفه.
    wide = [max(box[c][2] - box[c][0] for c in column) for column in zip(*rows)]
    for i, row in enumerate(rows):
        right = (w + sum(wide) + gap * big * (len(row) - 1)) / 2
        for c, column in zip(row, wide):
            a, _, b, _ = box[c]
            pen.text((right - (column + b - a) / 2 - a, w / 2 + i * step * big), c,
                     font=font, fill=255, anchor='ls')
            right -= column + gap * big
    a, t, b, d = mask.getbbox()
    mask = ImageChops.offset(mask, round((w - a - b) / 2), round((w - t - d) / 2))

    # الحرف منفوخ كحروف الحزمة: أفتح عند حافة، وأغمق عند التي تقابلها.
    def rim(shift):
        moved = ImageChops.offset(mask, shift * big, shift * big).filter(ImageFilter.GaussianBlur(3 * big))
        return ImageChops.multiply(ImageChops.invert(moved), mask)
    face = Image.new('RGB', (w, w), (241, 235, 252))
    face.paste((203, 193, 235), mask=rim(-3).point(lambda v: int(v * .75)))
    face.paste((255, 255, 255), mask=rim(3).point(lambda v: int(v * .8)))
    out = key.resize((w, w), Image.LANCZOS)
    out.paste(face, mask=mask)
    return out.resize(key.size, Image.LANCZOS)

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
            if k in POSTURES:
                shutil.copyfile(f'tool/salah_figures/{POSTURES[k]}.webp', dst)
            elif k not in LETTERS and k not in FAMILIES:
                # كما هي في الحزمة (256): أوضح من نسخة نصغّرها، وأخف منها.
                shutil.copyfile(p, dst)
            elif not os.path.exists(dst):
                im = family(FAMILIES[k]) if k in FAMILIES else with_letters(blank(theirs(k)), *LETTERS[k])
                im.save(dst, 'WEBP', quality=88, method=6)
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
