"""Builds the حجي كتكوت still + animated packs from the AI character cut-outs.
Usage: python -I build.py <cut dir> <fonts dir> <out dir>
Reuses the helpers from make_packs.py (border, captions, WebP limits, motions).
"""
import io, json, os, sys
from PIL import Image

here = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(here, "make_packs.py"), encoding="utf-8").read()
src = src[: src.rindex("\nmain()")]  # helpers only
helpers = {"__name__": "helpers"}
exec(compile(src, "make_packs.py", "exec"), helpers)
H = type("H", (), helpers)
helpers["N"] = 24          # 2 s at 12 fps: smaller and much faster to encode
helpers["FPS"] = 12


def fast_webp(frames, durations, limit):
    """Binary search on quality with the fast encoder; animated only."""
    lo, hi, best = 10, 85, None
    while lo <= hi:
        q = (lo + hi) // 2
        buf = io.BytesIO()
        frames[0].save(buf, "WEBP", save_all=True, append_images=frames[1:], duration=durations,
                       loop=0, quality=q, method=4, minimize_size=False, allow_mixed=False)
        if buf.tell() <= limit:
            best, lo = (buf.getvalue(), q), q + 1
        else:
            hi = q - 1
    if best is None:
        raise SystemExit("could not fit")
    return best


CUT, OUT = sys.argv[1], sys.argv[3]
helpers["CUT"] = CUT

STICKERS = [  # cut-out, caption, caption colour, emojis, motion
    ("c00.png", "هلا والله!", H.SUN, ["👋", "😄"], "hop"),
    ("c01.png", "دا أغنيلك", H.LIME, ["🎤", "🎶"], "dance"),
    ("c02.png", "آني المدير", H.WHITE, ["😎", "👔"], "punch"),
    ("c03.png", "يا ليل يا عين", H.PINK, ["🎤", "😌"], "dizzy"),
    ("c04.png", "شلونكم؟", H.MINT, ["🙂", "👋"], "hop"),
]


def main():
    packs = []
    for kind, folder, name in (("still", "hajji_still", "حجي كتكوت"),
                               ("animated", "hajji_animated", "حجي كتكوت المتحرك")):
        d = os.path.join(OUT, folder); os.makedirs(d, exist_ok=True)
        entries = []
        for i, (pose, text, fill, emojis, motion) in enumerate(STICKERS):
            fname = f"{'s' if kind == 'still' else 'a'}{i:02d}"
            if kind == "still" and os.path.exists(os.path.join(d, fname + ".webp")):
                first = Image.open(os.path.join(d, fname + ".webp")).convert("RGBA")
                data = open(os.path.join(d, fname + ".webp"), "rb").read(); q = "kept"
            elif kind == "still":
                im = H.still(pose, text, fill)
                data, q = H.webp_bytes([im])
                first = im
            else:
                frames = helpers['animated'](pose, text, fill, helpers[motion])
                data, q = fast_webp(frames, [1000 // helpers["FPS"]] * helpers["N"], H.ANIM_MAX)
                first = frames[0]
            open(os.path.join(d, fname + ".webp"), "wb").write(data)
            open(os.path.join(d, fname + "_thumb.png"), "wb").write(H.thumb(first))
            entries.append({"file": fname + ".webp", "thumb": fname + "_thumb.png", "emojis": emojis})
            print(kind, fname, len(data) // 1024, "KB q", q)
        packs.append({"name": name, "kind": kind, "folder": folder, "stickers": entries})
    json.dump({"version": 2, "packs": packs}, open(os.path.join(OUT, "manifest.json"), "w"),
              ensure_ascii=False, indent=2)
    # preview
    cell = 256
    sheet = Image.new("RGBA", (cell * 5, cell * 2), (232, 223, 214, 255))
    for r, p in enumerate(packs):
        for c, e in enumerate(p["stickers"]):
            im = Image.open(os.path.join(OUT, p["folder"], e["file"])).convert("RGBA").resize((cell, cell))
            sheet.alpha_composite(im, (c * cell, r * cell))
    sheet.save(os.path.join(here, "preview.png"))


main()
