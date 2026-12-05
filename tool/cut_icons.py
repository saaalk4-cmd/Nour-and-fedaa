import sys
from PIL import Image, ImageDraw, ImageFilter
src, out = sys.argv[1], sys.argv[2]
# الأسماء بترتيب الشبكة 3×2 (اختياري: تُمرَّر بعد مجلد الإخراج).
im = Image.open(src).convert('RGB')
names = sys.argv[3].split(',') if len(sys.argv) > 3 else ['quran','prayer','aqeedah','arabic','adhkar','akhlaq']
# عتبة الأبيض (أخفض = يمسح الظلال، أعلى = يحفظ الأجزاء الفاتحة).
LO, CH = (int(v) for v in sys.argv[4].split(',')) if len(sys.argv) > 4 else (185, 24)
only = sys.argv[5].split(',') if len(sys.argv) > 5 else None
W,H = im.size; cw,ch = W//3, H//2
for i,n in enumerate(names):
    if only and n not in only: continue
    c = im.crop(((i%3)*cw,(i//3)*ch,(i%3+1)*cw,(i//3+1)*ch)).convert('RGBA')
    # flood fill from borders: near-white connected to edges -> transparent
    w,h = c.size
    mask = Image.new('L',(w,h),0)
    px = c.load(); m = mask.load()
    from collections import deque
    q = deque()
    for x in range(w): q.append((x,0)); q.append((x,h-1))
    for y in range(h): q.append((0,y)); q.append((w-1,y))
    seen = set()
    while q:
        x,y = q.popleft()
        if (x,y) in seen or not (0<=x<w and 0<=y<h): continue
        seen.add((x,y))
        r,g,b,_ = px[x,y]
        if min(r,g,b) > LO and max(r,g,b)-min(r,g,b) < CH:
            m[x,y] = 255
            q.extend(((x+1,y),(x-1,y),(x,y+1),(x,y-1)))
    # soften edge
    mask = mask.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(1.2))
    alpha = Image.eval(mask, lambda v: 255-v)
    c.putalpha(alpha)
    bb = alpha.point(lambda v: 255 if v>40 else 0).getbbox()
    c = c.crop(bb)
    s = max(c.size); sq = Image.new('RGBA',(s,s),(0,0,0,0)); sq.paste(c,((s-c.size[0])//2,(s-c.size[1])//2))
    sq = sq.resize((256,256), Image.LANCZOS)
    sq.save(f'{out}/{n}.png', optimize=True)
    print(n, bb)
