"""Draws the marks shown next to names: a green thumbs-up, a black cross and a blue memo for the lists,
and two silhouettes for friends, in the colours the friends list gives their names.

Run with a Python that has Pillow (macOS: the thumb is the Apple Color Emoji glyph, recoloured):
    python tools/make_icons.py
Writes ChatArchive/Media/Good.tga, Black.tga, Note.tga, BNetFriend.tga and Friend.tga: 64x64, 32-bit with alpha,
as WoW textures must be.
"""
import pathlib
import sys

from PIL import Image, ImageDraw, ImageFont

SIZE = 64
ROOT = pathlib.Path(__file__).resolve().parent.parent
MEDIA = ROOT / "ChatArchive" / "Media"
EMOJI_FONT = "/System/Library/Fonts/Apple Color Emoji.ttc"


def emoji(char, tint):
    """The emoji glyph with its shading kept, recoloured: tint maps grey 0..255 to an RGB triple."""
    # Apple Color Emoji only has bitmap strikes; 160 px is the largest.
    font = ImageFont.truetype(EMOJI_FONT, 160)
    glyph = Image.new("RGBA", (180, 180), (0, 0, 0, 0))
    ImageDraw.Draw(glyph).text((10, 10), char, font=font, embedded_color=True)
    glyph = glyph.crop(glyph.getbbox())
    grey = glyph.convert("L")
    channels = [grey.point(lambda v, i=i: int(tint(v)[i])) for i in range(3)]
    return fit(Image.merge("RGBA", channels + [glyph.getchannel("A")]))


def thumbs_up():
    # Light areas bright green, outlines dark green.
    return emoji("\N{THUMBS UP SIGN}", lambda v: (v * 0.25, 80 + v * 0.69, v * 0.30))


def memo():
    # Neutral: steel blue, paper light, lines dark.
    return emoji("\N{MEMO}", lambda v: (40 + v * 0.45, 90 + v * 0.55, 140 + v * 0.45))


def friends(rgb):
    # The light of the silhouettes in the friends list's name colour (FRIENDS_BNET_NAME_COLOR,
    # FRIENDS_WOW_NAME_COLOR), the outlines dark.
    # The glyph's greys are mid-tone, so they are lifted: its middle grey gets the full colour.
    return emoji("\N{BUSTS IN SILHOUETTE}", lambda v: tuple(c * min(1.0, 0.3 + 1.2 * v / 255) for c in rgb))


def cross():
    big = SIZE * 4
    image = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    margin = big * 0.18
    ends = [((margin, margin), (big - margin, big - margin)), ((big - margin, margin), (margin, big - margin))]
    # A light rim so the black cross reads on the dark chat background.
    for (a, b) in ends:
        draw.line([a, b], fill=(235, 235, 235, 255), width=int(big * 0.26))
    for (a, b) in ends:
        draw.line([a, b], fill=(10, 10, 10, 255), width=int(big * 0.16))
    return image.resize((SIZE, SIZE), Image.LANCZOS)


def fit(image):
    """Scales into a transparent SIZE x SIZE square, centred."""
    image.thumbnail((SIZE - 4, SIZE - 4), Image.LANCZOS)
    square = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    square.paste(image, ((SIZE - image.width) // 2, (SIZE - image.height) // 2), image)
    return square


def main():
    MEDIA.mkdir(parents=True, exist_ok=True)
    preview = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else None
    icons = (("Good", thumbs_up()), ("Black", cross()), ("Note", memo()),
             ("BNetFriend", friends((130, 197, 255))), ("Friend", friends((254, 225, 92))))
    for name, image in icons:
        image.save(MEDIA / f"{name}.tga", compression=None)
        if preview:
            image.resize((SIZE * 2, SIZE * 2), Image.NEAREST).save(preview / f"{name}.png")


if __name__ == "__main__":
    main()
