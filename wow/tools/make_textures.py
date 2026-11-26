"""Draws the WoW addon's card pictures into wow/Honeycomb/Media/ as 32-bit .tga files
(WoW needs .tga or .blp with power-of-two sizes).

Everything is drawn from shapes here: the app's own suit and star symbols are Apple SF
Symbols, which can't ship outside Apple platforms. The exceptions are our own bee art:
the SoliBee card back and window watermark (mac/images/backgrounds/Solibee.png) and the
board bee (mac/images/backgrounds/hcblack.png).

Run from anywhere:  python3 wow/tools/make_textures.py   (needs Pillow)
"""
import os
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "wow", "Honeycomb", "Media")
SOLIBEE = os.path.join(ROOT, "mac", "images", "backgrounds", "Solibee.png")
BOARD_BEE = os.path.join(ROOT, "mac", "images", "backgrounds", "hcblack.png")
RAINBOW_BEE = os.path.join(ROOT, "wow", "tools", "art", "rainbow_bee.png")

SS = 4  # supersampling factor for smooth edges

# Cards are drawn 256 x 362 (the app's 128:181 shape) in the top of a 256 x 512 texture;
# the addon shows only that part (texture coordinates 0..1 x 0..362/512).
CARD_W, CARD_H = 256, 362
TEX_W, TEX_H = 256, 512
RADIUS = 20  # the app's 10pt corner at 128 wide


def save(img, name):
    path = os.path.join(OUT, name)
    img.save(path)
    print("wrote", os.path.relpath(path, ROOT), img.size)


def rounded_mask(w, h, radius, inset=0):
    big = Image.new("L", (w * SS, h * SS), 0)
    d = ImageDraw.Draw(big)
    d.rounded_rectangle(
        (inset * SS, inset * SS, (w - inset) * SS - 1, (h - inset) * SS - 1),
        radius=radius * SS, fill=255)
    return big.resize((w, h), Image.LANCZOS)


def on_tall_texture(card_img):
    tex = Image.new("RGBA", (TEX_W, TEX_H), (0, 0, 0, 0))
    tex.paste(card_img, (0, 0))
    return tex


def card_face():
    """White card with a thin dark outline (the app's face)."""
    outer = rounded_mask(CARD_W, CARD_H, RADIUS)
    inner = rounded_mask(CARD_W, CARD_H, RADIUS - 1.5, inset=1.5)
    img = Image.new("RGBA", (CARD_W, CARD_H), (0, 0, 0, 0))
    outline = Image.new("RGBA", (CARD_W, CARD_H), (20, 20, 20, 255))
    img.paste(outline, (0, 0), outer)
    white = Image.new("RGBA", (CARD_W, CARD_H), (255, 255, 255, 255))
    img.paste(white, (0, 0), inner)
    return on_tall_texture(img)


def card_mask():
    """Plain white card shape, tinted in game (empty board cells, shadows)."""
    img = Image.new("RGBA", (CARD_W, CARD_H), (255, 255, 255, 0))
    img.putalpha(rounded_mask(CARD_W, CARD_H, RADIUS))
    return on_tall_texture(img)


def card_ring(width):
    """White ring around the card shape, tinted in game (selection, hints)."""
    outer = rounded_mask(CARD_W, CARD_H, RADIUS)
    inner = rounded_mask(CARD_W, CARD_H, max(RADIUS - width, 2), inset=width)
    ring = Image.composite(Image.new("L", outer.size, 0), outer, inner)
    img = Image.new("RGBA", (CARD_W, CARD_H), (255, 255, 255, 0))
    img.putalpha(ring)
    return on_tall_texture(img)


def card_with_art(art):
    """A card-sized picture on a white card with the face's thin dark outline."""
    outer = rounded_mask(CARD_W, CARD_H, RADIUS)
    inner = rounded_mask(CARD_W, CARD_H, RADIUS - 1.5, inset=1.5)
    card = Image.new("RGBA", (CARD_W, CARD_H), (255, 255, 255, 255))
    card = Image.alpha_composite(card, art)          # the picture over white
    img = Image.new("RGBA", (CARD_W, CARD_H), (0, 0, 0, 0))
    img.paste(Image.new("RGBA", (CARD_W, CARD_H), (20, 20, 20, 255)), (0, 0), outer)
    img.paste(card, (0, 0), inner)
    return on_tall_texture(img)


def card_back():
    """The SoliBee picture on a white card with the face's thin dark outline: the Mac's
    HoneycombCardView puts its white background and border under the back as well as
    the face (the picture itself has a transparent background)."""
    src = Image.open(SOLIBEE).convert("RGBA")
    # Fill the card shape, cropping the picture's overflow evenly.
    scale = max(CARD_W / src.width, CARD_H / src.height)
    resized = src.resize((round(src.width * scale), round(src.height * scale)), Image.LANCZOS)
    left = (resized.width - CARD_W) // 2
    top = (resized.height - CARD_H) // 2
    return card_with_art(resized.crop((left, top, left + CARD_W, top + CARD_H)))


def card_back_rainbow():
    """Rainbow Bee: Leah's rainbow heart bee (tools/art/rainbow_bee.png) drawn like the
    SoliBee back. The empty space around the heart is trimmed so it fills most of the card."""
    src = Image.open(RAINBOW_BEE).convert("RGBA")
    # The heart's real edges (ignoring the faint near-clear pixels around it).
    box = src.split()[3].point(lambda v: 255 if v > 40 else 0).getbbox()
    heart = src.crop(box)
    margin = 0.08
    scale = min(CARD_W * (1 - 2 * margin) / heart.width, CARD_H * (1 - 2 * margin) / heart.height)
    heart = heart.resize((round(heart.width * scale), round(heart.height * scale)), Image.LANCZOS)
    art = Image.new("RGBA", (CARD_W, CARD_H), (0, 0, 0, 0))
    art.paste(heart, ((CARD_W - heart.width) // 2, (CARD_H - heart.height) // 2), heart)
    return card_with_art(art)


def watermark():
    """The whole SoliBee picture, fitted into 512 x 512, for faint window backgrounds
    (the app shows it at 15% behind Manage Decks and Stats; Hide the Bee turns it off).
    WoW's windows are nearly black, so the bee's black lines are turned cream here (the
    gold heart keeps its colour); black ones couldn't be seen."""
    src = Image.open(SOLIBEE).convert("RGBA")
    cream = (255, 246, 220)
    pixels = []
    for r, g, b, a in src.getdata():
        t = r / 255  # 0 on the black bee, 1 on the gold heart, between on their edges
        pixels.append(tuple(round(c + (v - c) * t) for c, v in zip(cream, (r, g, b))) + (a,))
    src.putdata(pixels)
    scale = min(512 / src.width, 512 / src.height)
    art = src.resize((round(src.width * scale), round(src.height * scale)), Image.LANCZOS)
    img = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    img.paste(art, ((512 - art.width) // 2, (512 - art.height) // 2), art)
    return img


def board_bee():
    """The black bee and heart behind the game board (the Mac's GameWatermarkView, shown
    at 15%), cropped to a 480-pixel square around the drawing and fitted into 512 x 512."""
    src = Image.open(BOARD_BEE).convert("RGBA")
    return src.crop((286, 272, 766, 752)).resize((512, 512), Image.LANCZOS)


def glyph(draw_fn, size=128):
    """A white symbol on transparent, drawn big and shrunk for smooth edges."""
    big = Image.new("L", (size * SS, size * SS), 0)
    draw_fn(ImageDraw.Draw(big), size * SS)
    mask = big.resize((size, size), Image.LANCZOS)
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    img.putalpha(mask)
    return img


def heart(d, s):
    r = s * 0.24
    cy = s * 0.36
    d.ellipse((s * 0.5 - 2 * r + s * 0.02, cy - r, s * 0.5 + s * 0.02, cy + r), fill=255)
    d.ellipse((s * 0.5 - s * 0.02, cy - r, s * 0.5 + 2 * r - s * 0.02, cy + r), fill=255)
    d.polygon([(s * 0.5 - 2 * r + s * 0.035, cy + r * 0.35), (s * 0.5 + 2 * r - s * 0.035, cy + r * 0.35),
               (s * 0.5, s * 0.9)], fill=255)


def diamond(d, s):
    d.polygon([(s * 0.5, s * 0.06), (s * 0.84, s * 0.5), (s * 0.5, s * 0.94), (s * 0.16, s * 0.5)], fill=255)


def stem(d, s):
    d.polygon([(s * 0.5, s * 0.58), (s * 0.66, s * 0.94), (s * 0.34, s * 0.94)], fill=255)


def spade(d, s):
    r = s * 0.2
    cy = s * 0.56
    d.ellipse((s * 0.5 - 2 * r + s * 0.02, cy - r, s * 0.5 + s * 0.02, cy + r), fill=255)
    d.ellipse((s * 0.5 - s * 0.02, cy - r, s * 0.5 + 2 * r - s * 0.02, cy + r), fill=255)
    d.polygon([(s * 0.5 - 2 * r + s * 0.03, cy - r * 0.3), (s * 0.5 + 2 * r - s * 0.03, cy - r * 0.3),
               (s * 0.5, s * 0.06)], fill=255)
    stem(d, s)


def club(d, s):
    r = s * 0.17
    d.ellipse((s * 0.5 - r, s * 0.1, s * 0.5 + r, s * 0.1 + 2 * r), fill=255)
    d.ellipse((s * 0.2, s * 0.38, s * 0.2 + 2 * r, s * 0.38 + 2 * r), fill=255)
    d.ellipse((s * 0.8 - 2 * r, s * 0.38, s * 0.8, s * 0.38 + 2 * r), fill=255)
    d.rectangle((s * 0.45, s * 0.3, s * 0.55, s * 0.62), fill=255)
    stem(d, s)


def star_points(cx, cy, outer, inner):
    import math
    pts = []
    for k in range(10):
        a = math.pi / 2 + k * math.pi / 5
        r = outer if k % 2 == 0 else inner
        pts.append((cx + r * math.cos(a), cy - r * math.sin(a)))
    return pts


def star():
    """White star with a soft dark shadow (the app's star.fill with a shadow)."""
    size = 32
    big = size * SS
    shape = Image.new("L", (big, big), 0)
    ImageDraw.Draw(shape).polygon(star_points(big / 2, big / 2 - SS, big * 0.42, big * 0.18), fill=255)
    shadow = Image.new("L", (big, big), 0)
    ImageDraw.Draw(shadow).polygon(star_points(big / 2, big / 2 + SS, big * 0.42, big * 0.18), fill=90)
    shadow = shadow.filter(ImageFilter.GaussianBlur(SS))
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    img.paste(Image.new("RGBA", (big, big), (0, 0, 0, 255)), (0, 0), shadow)
    img.paste(Image.new("RGBA", (big, big), (255, 255, 255, 255)), (0, 0), shape)
    return img.resize((size, size), Image.LANCZOS)


def icon():
    """Addon-menu icon: a honey-gold hexagon with a darker rim."""
    import math
    size = 64
    big = size * SS
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    def hexagon(r):
        return [(big / 2 + r * math.cos(math.pi / 6 + k * math.pi / 3),
                 big / 2 + r * math.sin(math.pi / 6 + k * math.pi / 3)) for k in range(6)]
    d.polygon(hexagon(big * 0.48), fill=(140, 85, 10, 255))
    d.polygon(hexagon(big * 0.40), fill=(245, 180, 40, 255))
    d.polygon(hexagon(big * 0.20), fill=(255, 215, 90, 255))
    return img.resize((size, size), Image.LANCZOS)


def rules_box():
    """A white rounded box (64 x 32, corner radius 10), tinted dark in game. The addon
    draws it in three pieces (left end, stretchy middle, right end) so the rules bar can be
    any width while its corners stay round, like the app's rules box (cornerRadius 16)."""
    w, h = 64, 32
    img = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    img.putalpha(rounded_mask(w, h, 10))
    return img


def vignette():
    """Felt Vignette: the app's FeltVignetteView, a radial gradient from clear to 45% black
    (startRadius 100, endRadius 680 in a Mac window about 1100 x 750). Scaled to the WoW
    window's 600 x 430 felt and drawn in its shape, so it stays round when stretched over
    the felt."""
    import math
    size, felt_w, felt_h = 512, 600.0, 430.0
    mac_half_diag = math.hypot(550, 375)
    half_diag = math.hypot(felt_w / 2, felt_h / 2)
    start = 100 / mac_half_diag * half_diag
    end = 680 / mac_half_diag * half_diag
    img = Image.new("RGBA", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            dx = (x + 0.5) / size * felt_w - felt_w / 2
            dy = (y + 0.5) / size * felt_h - felt_h / 2
            t = (math.hypot(dx, dy) - start) / (end - start)
            t = max(0.0, min(1.0, t))
            px[x, y] = (0, 0, 0, int(round(0.45 * t * 255)))
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    save(vignette(), "felt_vignette.tga")
    save(rules_box(), "rules_box.tga")
    save(card_face(), "card_face.tga")
    save(card_mask(), "card_mask.tga")
    save(card_ring(10), "card_ring.tga")
    save(card_ring(18), "card_ring_thick.tga")  # the app's 14pt Hierarchy/Frenzy border
    save(card_back(), "card_back.tga")
    save(card_back_rainbow(), "card_back_rainbow.tga")
    save(watermark(), "solibee_watermark.tga")
    save(board_bee(), "board_bee.tga")
    for name, fn in (("S", spade), ("H", heart), ("D", diamond), ("C", club)):
        save(glyph(fn), "suit_%s.tga" % name)
    save(star(), "star.tga")
    save(icon(), "icon.tga")


if __name__ == "__main__":
    main()
