"""Builds the two bundled "حجي كتكوت" packs from the cut-out photos.

Usage: python -I make_packs.py <cut dir> <fonts dir> <out dir>
Writes <out>/hajji_still, <out>/hajji_animated and <out>/manifest.json.
"""
import io
import json
import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

CUT, FONTS, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
S = 512
INK = (20, 22, 58, 255)
SUN, LIME, PINK, MINT, LILAC = "#FFD23F", "#C9F25B", "#FF5FA2", "#7CE0C3", "#B9A4FF"
WHITE = "#FFFFFF"
STATIC_MAX, ANIM_MAX, TRAY_MAX = 100 * 1024, 500 * 1024, 50 * 1024

AR = os.path.join(FONTS, "Lalezar.ttf")
LATIN = os.path.join(FONTS, "BricolageGrotesque.ttf")


def bird(name):
    """The cut-out with specks removed and a rounded white die-cut edge."""
    im = Image.open(os.path.join(CUT, name)).convert("RGBA")
    a = im.getchannel("A").point(lambda v: 255 if v > 110 else 0)
    # Opening: drops loose specks the cut-out left behind.
    a = a.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.MaxFilter(5))
    im.putalpha(a)
    box = a.getbbox()
    return im.crop(box)


def die_cut(im, edge):
    """Adds a white border of about [edge] px, with rounded corners."""
    pad = edge * 2
    canvas = Image.new("RGBA", (im.width + pad * 2, im.height + pad * 2))
    canvas.paste(im, (pad, pad), im)
    a = canvas.getchannel("A")
    grown = a.filter(ImageFilter.GaussianBlur(edge * 0.6)).point(
        lambda v: 255 if v > 12 else v * 20
    )
    white = Image.new("RGBA", canvas.size, (255, 255, 255, 0))
    white.putalpha(grown)
    shadow = Image.new("RGBA", canvas.size, (20, 22, 58, 0))
    shadow.putalpha(grown.filter(ImageFilter.GaussianBlur(4)).point(lambda v: v * 0.25))
    out = Image.new("RGBA", canvas.size)
    out.alpha_composite(shadow, (0, 3))
    out.alpha_composite(white)
    out.alpha_composite(canvas)
    return out.crop(out.getchannel("A").getbbox())


def fit(im, w, h):
    k = min(w / im.width, h / im.height)
    return im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)


def caption(text, fill, max_w=470, size=96, angle=-4):
    """Arabic caption in Lalezar with a thick ink outline, slightly tilted."""
    while True:
        font = ImageFont.truetype(AR, size, layout_engine=ImageFont.Layout.RAQM)
        stroke = max(6, size // 9)
        box = font.getbbox(text, direction="rtl", language="ar", stroke_width=stroke)
        w, h = box[2] - box[0], box[3] - box[1]
        if w <= max_w or size <= 40:
            break
        size -= 4
    layer = Image.new("RGBA", (w + 20, h + 20))
    d = ImageDraw.Draw(layer)
    d.text(
        (10 - box[0], 10 - box[1]),
        text,
        font=font,
        fill=fill,
        stroke_width=stroke,
        stroke_fill=INK,
        direction="rtl",
        language="ar",
    )
    return layer.rotate(angle, resample=Image.BICUBIC, expand=True)


def still(pose, text, fill, angle=-4):
    cap = caption(text, fill, angle=angle)
    cap_h = cap.height
    sticker = die_cut(fit(bird(pose), 440, S - 40 - cap_h * 0.75), 9)
    canvas = Image.new("RGBA", (S, S))
    x = (S - sticker.width) // 2
    canvas.alpha_composite(sticker, (x, 14))
    # The caption overlaps the bird's feet a little, like a slapped-on label.
    canvas.alpha_composite(cap, ((S - cap.width) // 2, S - cap.height - 10))
    return canvas


def webp_bytes(frames, durations=None, limit=STATIC_MAX):
    for q in (86, 80, 74, 68, 60, 52, 44, 36):
        buf = io.BytesIO()
        if durations is None:
            frames[0].save(buf, "WEBP", quality=q, method=6)
        else:
            frames[0].save(
                buf,
                "WEBP",
                save_all=True,
                append_images=frames[1:],
                duration=durations,
                loop=0,
                quality=q,
                method=6,
                minimize_size=True,
                allow_mixed=False,
            )
        if buf.tell() <= limit:
            return buf.getvalue(), q
    raise SystemExit(f"could not fit under {limit} bytes")


def thumb(im):
    t = im.copy()
    t.thumbnail((96, 96), Image.LANCZOS)
    canvas = Image.new("RGBA", (96, 96))
    canvas.alpha_composite(t, ((96 - t.width) // 2, (96 - t.height) // 2))
    buf = io.BytesIO()
    canvas.save(buf, "PNG", optimize=True)
    assert buf.tell() <= TRAY_MAX
    return buf.getvalue()


# --- Animation helpers ------------------------------------------------------

FPS = 16
N = 32  # two seconds, looping


def place(canvas, im, cx, base_y, angle=0.0, sx=1.0, sy=1.0):
    """Draws [im] with its bottom centre at (cx, base_y), turned about that point."""
    w, h = max(1, round(im.width * sx)), max(1, round(im.height * sy))
    im = im.resize((w, h), Image.BICUBIC)
    pad = Image.new("RGBA", (w * 2, h * 2))
    pad.alpha_composite(im, (w // 2, 0))
    pad = pad.rotate(angle, resample=Image.BICUBIC, center=(w, h))
    layer = Image.new("RGBA", canvas.size)
    layer.paste(pad, (round(cx - w), round(base_y - h)), pad)
    canvas.alpha_composite(layer)


def put(canvas, im, x, y):
    layer = Image.new("RGBA", canvas.size)
    layer.paste(im, (round(x), round(y)), im)
    canvas.alpha_composite(layer)


def star(size, fill):
    im = Image.new("RGBA", (size * 2 + 8, size * 2 + 8))
    c = size + 4
    pts = []
    for i in range(10):
        r = size if i % 2 == 0 else size * 0.45
        a = -math.pi / 2 + i * math.pi / 5
        pts.append((c + r * math.cos(a), c + r * math.sin(a)))
    ImageDraw.Draw(im).polygon(pts, fill=fill, outline=INK, width=max(3, size // 5))
    return im


def vein(size, fill):
    """The comic "anger" mark: four bent strokes around a centre."""
    im = Image.new("RGBA", (size * 2, size * 2))
    d = ImageDraw.Draw(im)
    c, g, r = size, size * 0.22, size * 0.85
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        ux, uy = math.cos(a), math.sin(a)
        px, py = -uy, ux
        p0 = (c + ux * g + px * r * 0.5, c + uy * g + py * r * 0.5)
        p1 = (c + ux * r * 0.75, c + uy * r * 0.75)
        p2 = (c + ux * g - px * r * 0.5, c + uy * g - py * r * 0.5)
        d.line([p0, p1, p2], fill=INK, width=max(6, size // 3), joint="curve")
        d.line([p0, p1, p2], fill=fill, width=max(3, size // 6), joint="curve")
    return im


def heart(size, fill):
    im = Image.new("RGBA", (size * 2 + 8, size * 2 + 8))
    d = ImageDraw.Draw(im)
    pts = []
    for i in range(80):
        t = i / 80 * 2 * math.pi
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((size + 4 + x * size / 17, size + 4 - y * size / 17))
    d.polygon(pts, fill=fill, outline=INK, width=max(3, size // 6))
    return im


def latin(text, size, fill):
    font = ImageFont.truetype(LATIN, size)
    font.set_variation_by_axes([800]) if hasattr(font, "set_variation_by_axes") else None
    box = font.getbbox(text, stroke_width=size // 8)
    im = Image.new("RGBA", (box[2] - box[0] + 8, box[3] - box[1] + 8))
    ImageDraw.Draw(im).text(
        (4 - box[0], 4 - box[1]), text, font=font, fill=fill,
        stroke_width=size // 8, stroke_fill=INK,
    )
    return im


def animated(pose, text, fill, motion, extra=None, cap_angle=-4):
    cap = caption(text, fill, angle=cap_angle, size=88)
    body = die_cut(fit(bird(pose), 330, S - 70 - cap.height * 0.8), 8)
    base_y = S - cap.height * 0.6
    frames = []
    for i in range(N):
        t = i / N
        canvas = Image.new("RGBA", (S, S))
        if extra:
            extra(canvas, t, behind=True)
        motion(canvas, body, t, base_y)
        if extra:
            extra(canvas, t, behind=False)
        canvas.alpha_composite(cap, ((S - cap.width) // 2, S - cap.height - 8))
        frames.append(canvas)
    return frames


def hop(canvas, body, t, base_y):
    phase = (t * 2) % 1
    lift = math.sin(phase * math.pi) * 70
    squash = 1 - 0.12 * max(0, 1 - phase * 6) - 0.12 * max(0, phase * 6 - 5)
    place(canvas, body, S / 2, base_y - lift, sx=2 - squash, sy=squash)


def shake(canvas, body, t, base_y):
    place(canvas, body, S / 2, base_y, angle=13 * math.sin(t * 2 * math.pi * 3))


def dance(canvas, body, t, base_y):
    a = math.sin(t * 2 * math.pi * 2)
    place(canvas, body, S / 2 + 34 * a, base_y - abs(a) * 18, angle=-9 * a)


def bob(canvas, body, t, base_y):
    place(canvas, body, S / 2, base_y - 8 * math.sin(t * 2 * math.pi * 2))


rng = random.Random(7)
JITTER = [(rng.uniform(-7, 7), rng.uniform(-5, 5)) for _ in range(N)]


def rage(canvas, body, t, base_y):
    dx, dy = JITTER[int(t * N)]
    tinted = body.copy()
    red = Image.new("RGBA", body.size, (255, 40, 60, 0))
    red.putalpha(body.getchannel("A").point(lambda v: v * (0.18 + 0.14 * math.sin(t * 2 * math.pi * 4))))
    tinted.alpha_composite(red)
    place(canvas, tinted, S / 2 + dx, base_y + dy, angle=dx * 0.6)


def punch(canvas, body, t, base_y):
    # Quick zoom in with an overshoot, hold, then ease back.
    if t < 0.25:
        u = t / 0.25
        k = 0.82 + 0.33 * (1 - (1 - u) ** 3) + 0.08 * math.sin(u * math.pi)
    elif t < 0.8:
        k = 1.15
    else:
        u = (t - 0.8) / 0.2
        k = 1.15 - 0.33 * (u * u)
    place(canvas, body, S / 2, base_y, sx=k, sy=k)


def dizzy(canvas, body, t, base_y):
    place(canvas, body, S / 2, base_y, angle=10 * math.sin(t * 2 * math.pi * 2),
          sx=1 + 0.03 * math.sin(t * 4 * math.pi))


def breathe(canvas, body, t, base_y):
    k = 1 + 0.035 * math.sin(t * 2 * math.pi)
    place(canvas, body, S / 2, base_y, sx=2 - k, sy=k)


def hearts(canvas, t, behind):
    if not behind:
        return
    for j, (x0, sz, col) in enumerate([(130, 34, PINK), (380, 44, PINK), (250, 28, SUN), (420, 26, LILAC), (90, 24, SUN)]):
        u = (t + j / 5) % 1
        h = heart(sz, col)
        h = h.rotate(15 * math.sin((u + j) * 2 * math.pi), resample=Image.BICUBIC, expand=True)
        a = h.getchannel("A").point(lambda v: v * min(1, (1 - u) * 2.5))
        h.putalpha(a)
        put(canvas, h, x0 - h.width / 2 + 14 * math.sin(u * 6), 380 - u * 360)


def marks(symbol, color):
    def draw(canvas, t, behind):
        if behind:
            return
        pop = 1 + 0.2 * math.sin(t * 2 * math.pi * 2)
        im = latin(symbol, round(78 * pop), color)
        put(canvas, im, 390 - im.width / 2, 40)
    return draw


def stars(canvas, t, behind):
    for j in range(3):
        a = (t + j / 3) * 2 * math.pi
        depth = math.sin(a)
        if (depth < 0) != behind:
            continue
        im = star(22 + round(6 * depth), SUN)
        x = S / 2 + math.cos(a) * 150
        y = 70 + depth * 22
        put(canvas, im, x - im.width / 2, y)


def zzz(canvas, t, behind):
    if behind:
        return
    for j in range(3):
        u = (t + j / 3) % 1
        im = latin("z", 34 + round(u * 34), LILAC)
        im.putalpha(im.getchannel("A").point(lambda v: v * min(1, (1 - u) * 2, u * 6)))
        put(canvas, im, 360 + u * 70, 170 - u * 140)


def anger(canvas, t, behind):
    if behind:
        return
    k = 1 + 0.25 * abs(math.sin(t * 2 * math.pi * 3))
    im = vein(round(36 * k), "#FF4B5C")
    put(canvas, im, 390 - im.width / 2, 90 - im.height / 2)


STILLS = [
    ("p02.png", "شكو ماكو؟", SUN, ["👋", "😄"]),
    ("p03.png", "صباح الخير", LIME, ["☀️", "😊"]),
    ("p05.png", "الحجي وصل", WHITE, ["😎", "🦜"]),
    ("p07.png", "لا تحجي وياي", PINK, ["😤", "🙄"]),
    ("p08.png", "ها شنو؟", SUN, ["🤨", "❓"]),
    ("p09.png", "زعلان", LILAC, ["😠", "💢"]),
    ("p10.png", "شبيك؟", MINT, ["🤔", "❓"]),
    ("p13.png", "يمعود!", SUN, ["😩", "🙄"]),
    ("p15.png", "اي والله", LIME, ["👍", "💯"]),
    ("p16.png", "تعبان", LILAC, ["😴", "😮‍💨"]),
    ("p17.png", "على راسي", MINT, ["🫡", "❤️"]),
    ("p19.png", "هسه أجيك", WHITE, ["🏃", "⏳"]),
    ("p20.png", "حبيبي", PINK, ["❤️", "😍"]),
    ("p06.png", "مشغول", SUN, ["⏳", "🙅"]),
    ("p21.png", "تصبح على خير", LILAC, ["🌙", "😴"]),
]

ANIMATED = [
    ("p05.png", "ياهلا!", SUN, hop, None, ["👋", "🎉"]),
    ("p13.png", "لا لا لا", PINK, shake, None, ["🙅", "😤"]),
    ("p17.png", "رقصة الحجي", LIME, dance, None, ["💃", "🎶"]),
    ("p20.png", "أحبكم", PINK, bob, hearts, ["❤️", "😍"]),
    ("p09.png", "معصب!", WHITE, rage, anger, ["😡", "💢"]),
    ("p08.png", "شنو؟!", SUN, punch, marks("?!", SUN), ["😳", "❓"]),
    ("p10.png", "دايخ", MINT, dizzy, stars, ["😵‍💫", "💫"]),
    ("p16.png", "نعسان", LILAC, breathe, zzz, ["😴", "💤"]),
]


def main():
    manifest = {"packs": []}
    still_dir = os.path.join(OUT, "hajji_still")
    anim_dir = os.path.join(OUT, "hajji_animated")
    os.makedirs(still_dir, exist_ok=True)
    os.makedirs(anim_dir, exist_ok=True)
    preview = []

    entries = []
    for i, (pose, text, fill, emojis) in enumerate(STILLS):
        im = still(pose, text, fill, angle=-4 if i % 2 else 3)
        data, q = webp_bytes([im])
        name = f"s{i:02d}"
        open(os.path.join(still_dir, name + ".webp"), "wb").write(data)
        open(os.path.join(still_dir, name + "_thumb.png"), "wb").write(thumb(im))
        entries.append({"file": name + ".webp", "thumb": name + "_thumb.png", "emojis": emojis})
        preview.append(im)
        print(f"still {name} {text} {len(data)//1024} KB q{q}", flush=True)
    manifest["packs"].append({"name": "حجي كتكوت", "kind": "still", "folder": "hajji_still", "stickers": entries})

    entries = []
    for i, (pose, text, fill, motion, extra, emojis) in enumerate(ANIMATED):
        frames = animated(pose, text, fill, motion, extra, cap_angle=-4 if i % 2 else 3)
        data, q = webp_bytes(frames, durations=[1000 // FPS] * N, limit=ANIM_MAX)
        name = f"a{i:02d}"
        open(os.path.join(anim_dir, name + ".webp"), "wb").write(data)
        open(os.path.join(anim_dir, name + "_thumb.png"), "wb").write(thumb(frames[0]))
        entries.append({"file": name + ".webp", "thumb": name + "_thumb.png", "emojis": emojis})
        preview.extend([frames[0], frames[N // 4], frames[N // 2]])
        print(f"anim {name} {text} {len(data)//1024} KB q{q}", flush=True)
    manifest["packs"].append({"name": "حجي كتكوت المتحرك", "kind": "animated", "folder": "hajji_animated", "stickers": entries})

    with open(os.path.join(OUT, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)

    cell, cols = 200, 6
    rows = (len(preview) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cell, rows * cell), (238, 240, 246))
    for i, im in enumerate(preview):
        t = im.resize((cell - 8, cell - 8), Image.LANCZOS)
        sheet.paste(t, ((i % cols) * cell + 4, (i // cols) * cell + 4), t)
    sheet.save(os.path.join(os.path.dirname(OUT.rstrip("/")) or ".", "preview_sheet.png"))


main()
