"""Draws the project logo: a chat bubble over an older one, its lines led by the three lists' colours, and a
magnifying glass. For CurseForge and the repository, not the addon.

    python tools/make_logo.py            (a Python with Pillow)

Writes art/logo.png, 512x512.
"""
import pathlib

from PIL import Image, ImageDraw, ImageFilter

SIZE = 512
SCALE = 4  # drawn large, then scaled down, for smooth edges
ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "art" / "logo.png"

NIGHT_TOP, NIGHT_BOTTOM = (34, 52, 92), (18, 26, 48)
PAPER, OLD_PAPER, INK = (246, 234, 204), (196, 178, 140), (58, 50, 38)
GOLD, GOLD_DARK, LENS = (236, 186, 74), (176, 124, 36), (214, 232, 252, 205)
# The lists' marks: blacklist, good deeds, notes.
MARKS = [(24, 24, 24), (76, 175, 80), (74, 143, 217)]


def px(f):
    return int(f * SIZE * SCALE)


def bubble(draw, box, fill, tail):
    x0, y0, x1, y1 = (px(v) for v in box)
    draw.rounded_rectangle((x0, y0, x1, y1), radius=px(0.07), fill=fill)
    tx, ty = px(tail[0]), y1 - px(0.01)
    draw.polygon([(tx, ty), (tx + px(0.11), ty), (tx - px(0.02), ty + px(0.1))], fill=fill)


def shadow(size, shapes):
    layer = Image.new("RGBA", size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    for shape in shapes:
        shape(draw, (0, 0, 0, 110))
    return layer.filter(ImageFilter.GaussianBlur(px(0.018)))


def main():
    big = SIZE * SCALE
    image = Image.new("RGBA", (big, big), (0, 0, 0, 0))

    # Night-blue tile, lighter at the top.
    gradient = Image.new("RGBA", (big, big))
    gdraw = ImageDraw.Draw(gradient)
    for y in range(big):
        t = y / (big - 1)
        gdraw.line([(0, y), (big, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(NIGHT_TOP, NIGHT_BOTTOM)))
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, big - 1, big - 1), radius=px(0.2), fill=255)
    image.paste(gradient, (0, 0), mask)

    old_box, new_box = (0.2, 0.12, 0.82, 0.5), (0.12, 0.24, 0.76, 0.66)
    glass_centre, glass_radius, ring = (0.66, 0.64), 0.16, 0.045
    gx, gy, gr = px(glass_centre[0]), px(glass_centre[1]), px(glass_radius)
    handle = [(gx + int(gr * 0.72), gy + int(gr * 0.72)), (px(0.9), px(0.9))]

    image.alpha_composite(shadow(image.size, [
        lambda d, c: bubble(d, (new_box[0] + 0.01, new_box[1] + 0.02, new_box[2] + 0.01, new_box[3] + 0.02), c, (0.24, 0)),
        lambda d, c: d.ellipse((gx - gr + px(0.01), gy - gr + px(0.02), gx + gr + px(0.01), gy + gr + px(0.02)), fill=c),
        lambda d, c: d.line([(x + px(0.01), y + px(0.02)) for x, y in handle], fill=c, width=px(0.075)),
    ]))

    draw = ImageDraw.Draw(image)
    bubble(draw, old_box, OLD_PAPER, (0.62, 0))
    bubble(draw, new_box, PAPER, (0.22, 0))

    # Three lines of writing, each led by a list's colour.
    for i, (length, colour) in enumerate(zip((0.46, 0.38, 0.3), MARKS)):
        y = px(0.33 + i * 0.1)
        x = px(0.19)
        dot = px(0.026)
        draw.ellipse((x - dot, y - dot, x + dot, y + dot), fill=colour)
        draw.rounded_rectangle((x + px(0.05), y - px(0.017), x + px(0.05 + length), y + px(0.017)),
                               radius=px(0.017), fill=INK)

    # The magnifying glass: a tinted lens over the bubble, a gold ring, a darker handle.
    lens = Image.new("RGBA", image.size, (0, 0, 0, 0))
    ImageDraw.Draw(lens).ellipse((gx - gr, gy - gr, gx + gr, gy + gr), fill=LENS)
    image.alpha_composite(lens)
    draw = ImageDraw.Draw(image)
    draw.line(handle, fill=GOLD_DARK, width=px(0.075))
    draw.ellipse((handle[1][0] - px(0.0375), handle[1][1] - px(0.0375), handle[1][0] + px(0.0375),
                  handle[1][1] + px(0.0375)), fill=GOLD_DARK)
    draw.ellipse((gx - gr, gy - gr, gx + gr, gy + gr), outline=GOLD, width=px(ring))
    # A glint on the lens.
    inset = px(0.045)
    draw.arc((gx - gr + inset, gy - gr + inset, gx + gr - inset, gy + gr - inset),
             start=195, end=255, fill=(255, 255, 255), width=px(0.02))

    OUT.parent.mkdir(exist_ok=True)
    image.resize((SIZE, SIZE), Image.LANCZOS).save(OUT)
    print(OUT)


if __name__ == "__main__":
    main()
