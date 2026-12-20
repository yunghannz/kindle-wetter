"""Nachbau der FBInk-Befehle, die wetter.lua benutzt, für die Vorschau auf dem Mac.

Zeichnet auf eine Leinwand (FAKE_CANVAS) in Kindle-Auflösung und speichert bei
-s eine Kopie nach FAKE_OUT. Unterstützt -k, -t (inkl. compute), -C, -B, -s.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

W, H = 1072, 1448
CANVAS = os.environ.get("FAKE_CANVAS", "/tmp/fakefbink.png")
OUT = os.environ.get("FAKE_OUT", "/tmp/kindle-vorschau.png")
FALLBACK = {
    "Regular": "/System/Library/Fonts/Supplemental/Arial.ttf",
    "Bold": "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
}


def color(name):
    if name == "BLACK":
        return 0
    if name == "WHITE":
        return 255
    if name.startswith("GRAY"):
        return int(name[4], 16) * 0x11
    raise ValueError(name)


def kv(spec):
    out = {}
    for part in spec.split(","):
        if "=" in part:
            k, v = part.split("=", 1)
            out[k] = v
        elif part:
            out[part] = True
    return out


def font(path, px):
    if not os.path.exists(path):
        path = FALLBACK["Bold" if "Bold" in path else "Regular"]
    # FBInk setzt px als Zeilenhöhe; Pillow misst Em-Größe. 0.86 kommt der Ember-Darstellung nahe.
    return ImageFont.truetype(path, round(px * 0.86))


def wrap(draw, text, f, width):
    words = text.split(" ")  # geschützte Leerzeichen bleiben im Wort
    lines, cur = [], ""
    for w in words:
        trial = (cur + " " + w).strip()
        if draw.textlength(trial, font=f) <= width or not cur:
            cur = trial
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


def main(args):
    img = Image.open(CANVAS) if os.path.exists(CANVAS) else Image.new("L", (W, H), 255)
    d = ImageDraw.Draw(img)
    fg, bg = 0, 255
    i, clear, region, tspec, refresh, text = 0, False, None, None, False, None
    while i < len(args):
        a = args[i]
        if a in ("-q", "-b", "-f", "-l", "-O"):
            pass
        elif a == "-C":
            i += 1; fg = color(args[i])
        elif a == "-B":
            i += 1; bg = color(args[i])
        elif a == "-k":
            clear = True
            if i + 1 < len(args) and "=" in args[i + 1] and not args[i + 1].startswith("-"):
                i += 1; region = kv(args[i])
        elif a == "-t":
            i += 1; tspec = kv(args[i])
        elif a == "-s":
            refresh = True
        else:
            text = a
        i += 1

    if clear:
        if region:
            l, t = int(region["left"]), int(region["top"])
            d.rectangle([l, t, l + int(region["width"]) - 1, t + int(region["height"]) - 1], fill=bg)
        else:
            d.rectangle([0, 0, W, H], fill=bg)

    if tspec is not None and text is not None:
        px = int(tspec["px"])
        f = font(tspec["regular"], px)
        left, right = int(tspec.get("left", 0)), int(tspec.get("right", 0))
        lines = wrap(d, text, f, W - left - right)
        if "compute" in tspec:
            width = max(d.textlength(l, font=f) for l in lines)
            print(f"next_top=0;computed_lines={len(lines)};rendered_lines=0;"
                  f"bbox_width={int(width)};bbox_height={px * len(lines)};truncated=0;")
            return
        top = int(tspec.get("top", 0))
        for n, line in enumerate(lines):
            y = top + n * px + px * 0.82
            d.text((left, y), line.replace("\u00a0", " "), font=f, fill=fg, anchor="ls")

    img.save(CANVAS)
    if refresh:
        img.save(OUT)


if __name__ == "__main__":
    main(sys.argv[1:])
