import sys
from PIL import Image, ImageDraw, ImageFilter
src, out = sys.argv[1], sys.argv[2]
# الأسماء بترتيب الشبكة 3×2 (اختياري: تُمرَّر بعد مجلد الإخراج).
im = Image.open(src).convert('RGB')
names = sys.argv[3].split(',') if len(sys.argv) > 3 else ['quran','prayer','aqeedah','arabic','adhkar','akhlaq']
# عتبة الأبيض (أخفض = يمسح الظلال، أعلى = يحفظ الأجزاء الفاتحة).
LO, CH = (int(v) for v in sys.argv[4].split(',')) if len(sys.argv) > 4 else (185, 24)
only = sys.argv[5].split(',') if len(sys.argv) > 5 else None
# الشبكة: 3×2 افتراضيًا، أو صف واحد بعدد الأسماء إن كانت ثلاثة.
ROWS = 2 if len(names) > 3 else 1
SIZE = 256 if ROWS == 2 else 512
W,H = im.size; cw,ch = W//3, H//ROWS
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
    # فراغات بيضاء مغلقة (داخل حلقة التعليق أو بين الذراع والجسم): تُفرَّغ إن كبرت،
    # وتبقى اللمعات الصغيرة في العيون.
    seen2 = set()
    for sy in range(h):
        for sx in range(w):
            if m[sx,sy] or (sx,sy) in seen2: continue
            r,g,b,_ = px[sx,sy]
            if not (min(r,g,b) > 238 and max(r,g,b)-min(r,g,b) < 12): continue
            comp=[]; st=[(sx,sy)]; seen2.add((sx,sy))
            while st:
                x,y = st.pop(); comp.append((x,y))
                for nx,ny in ((x+1,y),(x-1,y),(x,y+1),(x,y-1)):
                    if 0<=nx<w and 0<=ny<h and (nx,ny) not in seen2 and not m[nx,ny]:
                        r,g,b,_ = px[nx,ny]
                        if min(r,g,b) > 238 and max(r,g,b)-min(r,g,b) < 12:
                            seen2.add((nx,ny)); st.append((nx,ny))
            if len(comp) > 300:
                for x,y in comp: m[x,y] = 255
    # soften edge
    mask = mask.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(1.2))
    alpha = Image.eval(mask, lambda v: 255-v)
    c.putalpha(alpha)
    bb = alpha.point(lambda v: 255 if v>40 else 0).getbbox()
    c = c.crop(bb)
    s = max(c.size); sq = Image.new('RGBA',(s,s),(0,0,0,0)); sq.paste(c,((s-c.size[0])//2,(s-c.size[1])//2))
    sq = sq.resize((SIZE,SIZE), Image.LANCZOS)
    sq.save(f'{out}/{n}.png', optimize=True)
    print(n, bb)
