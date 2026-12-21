"""Cuts each AI picture off its white background.

Background = near-white pixels connected to the image edge (keeps music notes
and other loose bits). rembg's mask is added back so white feathers that touch
the edge aren't eaten.
Usage: python -I cut.py <src dir> <out dir>
"""
import os, sys
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
from rembg import remove, new_session

src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
session = new_session("isnet-general-use")
for i, name in enumerate(sorted(os.listdir(src))):
    im = Image.open(os.path.join(src, name)).convert("RGB")
    a = np.asarray(im).astype(np.int16)
    whiteish = (a.min(axis=2) > 232) & ((a.max(axis=2) - a.min(axis=2)) < 18)
    labels, _ = ndimage.label(whiteish)
    edge = set(np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))) - {0}
    bg = np.isin(labels, list(edge))
    keep = ~bg
    ai = np.asarray(remove(im, session=session, only_mask=True)) > 128
    mask = keep | ai
    # Fill holes, drop specks smaller than a few hundred pixels.
    mask = ndimage.binary_fill_holes(mask)
    lab, n = ndimage.label(mask)
    sizes = ndimage.sum(mask, lab, range(1, n + 1))
    mask = np.isin(lab, [j + 1 for j, s in enumerate(sizes) if s > 400])
    alpha = Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))
    rgba = im.convert("RGBA"); rgba.putalpha(alpha)
    rgba = rgba.crop(alpha.getbbox())
    rgba.save(os.path.join(out, f"c{i:02d}.png"))
    print(name, "->", f"c{i:02d}.png", rgba.size)
