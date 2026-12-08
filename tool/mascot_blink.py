"""يعمل نسخة «رمشة» من صور الفانوس: يمسح العينين بلون الوش ويرسم مكانهم عين مقفولة.

الاستخدام: python3 tool/mascot_blink.py
"""
from PIL import Image, ImageDraw
import numpy as np

# صندوق كل عين (y0, y1, x0, x1) في صورة 512×512، من تحليل البكسلات الغامقة.
EYES = {
    'mascot': [(266, 304, 261, 295), (268, 306, 186, 220)],
    'mascot_explain': [(255, 295, 219, 257), (255, 295, 300, 337)],
    'mascot_point': [(254, 294, 250, 287), (257, 297, 169, 206)],
}
NAVY = (27, 31, 64, 255)


def blink(name, eyes):
    im = Image.open(f'assets/brand/{name}.png').convert('RGBA')
    a = np.array(im).astype(float)
    H, W = a.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    luma = a[..., :3] @ [0.299, 0.587, 0.114]
    for (y0, y1, x0, x1) in eyes:
        cy, cx = (y0 + y1) / 2, (x0 + x1) / 2
        ry, rx = (y1 - y0) / 2 + 6, (x1 - x0) / 2 + 6
        e = ((yy - cy) / ry) ** 2 + ((xx - cx) / rx) ** 2
        hole = e <= 1
        warm = (a[..., 0] > 200) & (a[..., 0] - a[..., 2] > 45)
        # الوش المعروف حوالين العين: فاتح ودافي، ومش جزء من الحفرة.
        face = (~hole) & (luma > 150) & warm
        # بداية الملء: متوسط لون الوش في الحلقة اللي حوالين العين.
        ring = face & (e <= 2.2)
        a[hole] = a[ring].mean(axis=0)
        use = hole | face
        # ملء ناعم (توزيع حراري) على قطعة صغيرة حوالين العين بس.
        Y0, Y1 = int(cy - ry - 4), int(cy + ry + 5)
        X0, X1 = int(cx - rx - 4), int(cx + rx + 5)
        pa, ph, pu = a[Y0:Y1, X0:X1], hole[Y0:Y1, X0:X1], use[Y0:Y1, X0:X1]
        for _ in range(2500):
            acc = np.zeros_like(pa)
            cnt = np.zeros(pa.shape[:2] + (1,))
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                sh = np.roll(np.roll(pa, dy, 0), dx, 1)
                ok = np.roll(np.roll(pu, dy, 0), dx, 1)[..., None]
                acc += sh * ok
                cnt += ok
            new = acc / np.maximum(cnt, 1)
            pa[ph] = new[ph]
    out = Image.fromarray(a.clip(0, 255).astype('uint8'), 'RGBA')
    # عين مقفولة: قوس مبتسم، مرسوم بدقة 4 أضعاف عشان الحواف تبقى ناعمة.
    S = 4
    big = Image.new('RGBA', (512 * S, 512 * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    for (y0, y1, x0, x1) in eyes:
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2 + 4
        w = (x1 - x0) * 0.62
        box = [(cx - w) * S, (cy - w * 0.75) * S, (cx + w) * S, (cy + w * 0.75) * S]
        d.arc(box, start=20, end=160, fill=NAVY, width=int(5 * S))
    out.alpha_composite(big.resize((512, 512), Image.LANCZOS))
    out.save(f'assets/brand/{name}_blink.png', optimize=True)


for n, e in EYES.items():
    blink(n, e)
print('تم')
