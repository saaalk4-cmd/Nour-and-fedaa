"""Turn a line-art coloring page into the app's two files.

usage: python3 -I tool/coloring_regions.py page.png out_dir name [line_px] [map_px]

  name_lines.webp : the outlines on a transparent background (lossless)
  name.rgn        : the tap regions, run-length encoded (see below)
  name_check.png  : (in out_dir/../check) every region in a random color, for review

needs numpy, Pillow and scipy (dev machine only).

.rgn format (little endian):
  b"RGN1", u16 width, u16 height, u16 regions,
  then runs over the pixels in row order: varint region id (1..regions),
  varint run length.  Every pixel belongs to a region: pixels under the
  lines take the nearest region, so a tap on a line still colors something
  and the fill always reaches under the outlines.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

src, out_dir, name = sys.argv[1], sys.argv[2], sys.argv[3]
LINE = int(sys.argv[4]) if len(sys.argv) > 4 else 1024
MAP = int(sys.argv[5]) if len(sys.argv) > 5 else 512

im = Image.open(src).convert("L")
# Trim a uniform white margin, keep the page square.
g = np.asarray(im)
ys, xs = np.where(g < 200)
if len(xs):
    pad = 24
    x0, x1 = max(0, xs.min() - pad), min(g.shape[1], xs.max() + pad)
    y0, y1 = max(0, ys.min() - pad), min(g.shape[0], ys.max() + pad)
    side = max(x1 - x0, y1 - y0)
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    bx0, by0 = cx - side // 2, cy - side // 2
    H, W = g.shape
    box = (max(0, bx0), max(0, by0), min(W, bx0 + side), min(H, by0 + side))
    canvas = Image.new("L", (side, side), 255)
    # crop() outside the image gives black, so only crop inside and offset.
    canvas.paste(im.crop(box), (box[0] - bx0, box[1] - by0))
    im = canvas

big = np.asarray(im.resize((LINE, LINE), Image.LANCZOS)).astype(np.float32)

# 1) outlines: dark = opaque.  Light grey haze becomes fully transparent.
alpha = np.clip((215.0 - big) / (215.0 - 70.0), 0, 1)
ink = alpha > 0.5
# drop tiny specks of ink
lab, n = ndimage.label(ink)
if n:
    sizes = ndimage.sum(np.ones_like(lab), lab, index=np.arange(1, n + 1))
    small = np.isin(lab, np.where(sizes < 12)[0] + 1)
    alpha[small] = 0
rgba = np.zeros((LINE, LINE, 4), np.uint8)
rgba[..., 0], rgba[..., 1], rgba[..., 2] = 0x2A, 0x26, 0x22
rgba[..., 3] = (alpha * 255).astype(np.uint8)
os.makedirs(out_dir, exist_ok=True)
Image.fromarray(rgba, "RGBA").save(
    os.path.join(out_dir, f"{name}_lines.webp"), "WEBP", lossless=True, quality=100, method=6)

# 2) regions at MAP resolution
small_g = np.asarray(Image.fromarray(big.astype(np.uint8)).resize((MAP, MAP), Image.BOX)).astype(np.float32)
barrier = small_g < 200
barrier = ndimage.binary_dilation(barrier, structure=np.ones((2, 2), bool))
labels, n = ndimage.label(~barrier, structure=[[0, 1, 0], [1, 1, 1], [0, 1, 0]])
sizes = ndimage.sum(np.ones_like(labels), labels, index=np.arange(1, n + 1))
keep = np.where(sizes >= 24)[0] + 1
remap = np.zeros(n + 1, np.int32)
remap[keep] = np.arange(1, len(keep) + 1)
labels = remap[labels]
# every barrier / tiny pixel takes the nearest real region
_, (iy, ix) = ndimage.distance_transform_edt(labels == 0, return_indices=True)
labels = labels[iy, ix]
# stable numbering by first appearance
flat = labels.ravel()
_, first = np.unique(flat, return_index=True)
order = np.argsort(first)
ids = np.unique(flat)[order]
renum = np.zeros(ids.max() + 1, np.int32)
renum[ids] = np.arange(1, len(ids) + 1)
labels = renum[labels]
count = int(labels.max())


def varint(v):
    out = bytearray()
    while True:
        b = v & 0x7F
        v >>= 7
        if v:
            out.append(b | 0x80)
        else:
            out.append(b)
            return out


flat = labels.ravel()
change = np.flatnonzero(np.diff(flat)) + 1
starts = np.concatenate([[0], change])
ends = np.concatenate([change, [flat.size]])
buf = bytearray(b"RGN1")
buf += MAP.to_bytes(2, "little") + MAP.to_bytes(2, "little") + count.to_bytes(2, "little")
for s, e in zip(starts, ends):
    buf += varint(int(flat[s])) + varint(int(e - s))
with open(os.path.join(out_dir, f"{name}.rgn"), "wb") as f:
    f.write(buf)

# 3) review image: random colors under the outlines
check_dir = os.path.join(os.path.dirname(out_dir.rstrip("/")), "check")
os.makedirs(check_dir, exist_ok=True)
rng = np.random.default_rng(7)
pal = rng.integers(90, 250, size=(count + 1, 3)).astype(np.uint8)
fill = Image.fromarray(pal[labels], "RGB").resize((LINE, LINE), Image.NEAREST).convert("RGBA")
fill.alpha_composite(Image.fromarray(rgba, "RGBA"))
fill.convert("RGB").resize((640, 640), Image.LANCZOS).save(os.path.join(check_dir, f"{name}_check.png"))
print(name, "regions", count, "runs", len(starts), "rgn", len(buf), "bytes",
      "lines", os.path.getsize(os.path.join(out_dir, f"{name}_lines.webp")), "bytes")
