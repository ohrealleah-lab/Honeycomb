"""Draws the WoW addon's card pictures into wow/Honeycomb/Media/ as 32-bit .tga files
(WoW needs .tga or .blp with power-of-two sizes).

The app's own suit and star symbols are Apple SF Symbols, which can't ship outside Apple
platforms, so the suits and star are drawn from Noto Sans Symbols 2 (a free font, SIL Open
Font License, in tools/fonts/; only the pictures ship). The bee art is our own: the SoliBee
card back and window watermark (mac/images/backgrounds/Solibee.png), the board bee
(mac/images/backgrounds/hcblack.png), the Rainbow Bee back (tools/art/rainbow_bee.png) and
the Mac's Vulpera and Moogle backs (mac/images/backgrounds/priest.png, moogle.jpg).

It also makes the card-number font: a bold copy of Nunito (free, SIL Open Font License)
in Media/Fonts/, with its licence beside it.

Run from anywhere:  python3 wow/tools/make_textures.py   (needs Pillow and fontTools)
"""
import os
import shutil
from PIL import ImageChops, Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "wow", "Honeycomb", "Media")
SOLIBEE = os.path.join(ROOT, "mac", "images", "backgrounds", "Solibee.png")
BOARD_BEE = os.path.join(ROOT, "mac", "images", "backgrounds", "hcblack.png")
RAINBOW_BEE = os.path.join(ROOT, "wow", "tools", "art", "rainbow_bee.png")
VULPERA = os.path.join(ROOT, "mac", "images", "backgrounds", "priest.png")   # the Mac's Vulpera back
MOOGLE = os.path.join(ROOT, "mac", "images", "backgrounds", "moogle.jpg")
FONTS = os.path.join(ROOT, "wow", "tools", "fonts")
SYMBOLS_FONT = os.path.join(FONTS, "notosanssymbols2", "NotoSansSymbols2-Regular.ttf")
NUMBER_FONT = os.path.join(FONTS, "nunito", "Nunito[wght].ttf")
NUMBER_WEIGHT = 800  # ExtraBold: solid like the app's bold numbers
NUMBER_FONT_FILE = os.path.join(OUT, "Fonts", "Nunito-ExtraBold.ttf")  # made by number_font()

# Leah's cream card colour (#FDF8E6, from her Mac's Custom Card Colors): every card face
# and the card under each back. A WoW-only look; the app's default cards are white.
CREAM = (250, 240, 214, 255)  # a little warmer (Leah, 2026-11-29; was 253, 248, 230)

SS = 4  # supersampling factor for smooth edges

# Cards are drawn 256 x 362 (the app's 128:181 shape) in the top of a 256 x 512 texture;
# the addon shows only that part (texture coordinates 0..1 x 0..362/512).
CARD_W, CARD_H = 256, 362
TEX_W, TEX_H = 256, 512
RADIUS = 20  # the app's 10pt corner at 128 wide


def save(img, name):
    path = os.path.join(OUT, name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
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
    """Cream card with a thin dark outline (the app's face, in Leah's cream)."""
    outer = rounded_mask(CARD_W, CARD_H, RADIUS)
    inner = rounded_mask(CARD_W, CARD_H, RADIUS - 1.5, inset=1.5)
    img = Image.new("RGBA", (CARD_W, CARD_H), (0, 0, 0, 0))
    outline = Image.new("RGBA", (CARD_W, CARD_H), (20, 20, 20, 255))
    img.paste(outline, (0, 0), outer)
    face = Image.new("RGBA", (CARD_W, CARD_H), CREAM)
    img.paste(face, (0, 0), inner)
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
    """A card-sized picture on the cream card with the face's thin dark outline."""
    outer = rounded_mask(CARD_W, CARD_H, RADIUS)
    inner = rounded_mask(CARD_W, CARD_H, RADIUS - 1.5, inset=1.5)
    card = Image.new("RGBA", (CARD_W, CARD_H), CREAM)
    card = Image.alpha_composite(card, art)          # the picture over the cream card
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


def fitted_back(src, margin=0.08):
    """A picture with a see-through background, trimmed to its real edges (ignoring the
    faint near-clear pixels around it) and centred on the cream card so it fills most of it."""
    box = src.split()[3].point(lambda v: 255 if v > 40 else 0).getbbox()
    pic = src.crop(box)
    scale = min(CARD_W * (1 - 2 * margin) / pic.width, CARD_H * (1 - 2 * margin) / pic.height)
    pic = pic.resize((round(pic.width * scale), round(pic.height * scale)), Image.LANCZOS)
    art = Image.new("RGBA", (CARD_W, CARD_H), (0, 0, 0, 0))
    art.paste(pic, ((CARD_W - pic.width) // 2, (CARD_H - pic.height) // 2), pic)
    return card_with_art(art)


def card_back_rainbow():
    """Rainbow Bee: Leah's rainbow heart bee (tools/art/rainbow_bee.png) drawn like the
    SoliBee back. The empty space around the heart is trimmed so it fills most of the card."""
    return fitted_back(Image.open(RAINBOW_BEE).convert("RGBA"))


def card_back_vulpera():
    """Vulpera (roadmap feature 13): the Mac's Vulpera back (its priest.png sticker, which
    already has a see-through background), trimmed to fill most of the cream card."""
    return fitted_back(Image.open(VULPERA).convert("RGBA"))


def card_back_moogle():
    """Moogle (roadmap feature 13): the Mac's black-on-white line drawing. The white becomes
    see-through so the Moogle is the card's cream all over, as it matches the Mac's white
    card (Leah, 2026-11-26): each pixel keeps only its darkness, as black ink."""
    grey = Image.open(MOOGLE).convert("L")
    ink = grey.point(lambda v: 255 - v)
    src = Image.new("RGBA", grey.size, (0, 0, 0, 0))
    src.putalpha(ink)
    return fitted_back(src)


# The coloured window on creature and crest backs (Leah's pick "D", 2026-11-27): the cream
# card keeps its edge, with a window inside framed by a thin gold line. Two pictures, so WoW
# can tint the window any colour (class colours, Alliance blue, Horde red, creature navy).
WINDOW_INSET, WINDOW_RADIUS, GOLD = 15, 10, (176, 140, 60, 255)


def card_window_frame():
    """The cream card with its outline and a gold-lined hole where the window shows through."""
    outer = rounded_mask(CARD_W, CARD_H, RADIUS)
    inner = rounded_mask(CARD_W, CARD_H, RADIUS - 1.5, inset=1.5)
    gold = rounded_mask(CARD_W, CARD_H, WINDOW_RADIUS + 2, inset=WINDOW_INSET - 2)
    hole = rounded_mask(CARD_W, CARD_H, WINDOW_RADIUS, inset=WINDOW_INSET)
    img = Image.new("RGBA", (CARD_W, CARD_H), (0, 0, 0, 0))
    img.paste(Image.new("RGBA", (CARD_W, CARD_H), (20, 20, 20, 255)), (0, 0), outer)
    img.paste(Image.new("RGBA", (CARD_W, CARD_H), CREAM), (0, 0), inner)
    img.paste(Image.new("RGBA", (CARD_W, CARD_H), GOLD), (0, 0), gold)
    clear = Image.new("RGBA", (CARD_W, CARD_H), (0, 0, 0, 0))
    img.paste(clear, (0, 0), hole)
    return on_tall_texture(img)


def card_window_fill():
    """The window: light in the middle, dark at the edges, in greys so WoW can tint it."""
    w, h = CARD_W, CARD_H
    glow = Image.new("L", (w, h), 30)
    ImageDraw.Draw(glow).ellipse((w * 0.12, h * 0.16, w * 0.88, h * 0.84), fill=200)
    glow = glow.filter(ImageFilter.GaussianBlur(w * 0.16))
    rgb = Image.merge("RGB", (glow, glow, glow))
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    img.paste(rgb.convert("RGBA"), (0, 0), rounded_mask(w, h, WINDOW_RADIUS + 2, inset=WINDOW_INSET - 2))
    return on_tall_texture(img)


def card_window_fill_edge():
    """The class crests' window (Leah, 2026-11-28): the other way round, black in the middle
    with the colour glowing round the edges, in greys so WoW tints it. Softened (Leah's pick
    "I", 2026-11-29): a smaller dark middle that fades out slowly, and a dimmer colour (150,
    was 220) so the class colour is less bright."""
    w, h = CARD_W, CARD_H
    glow = Image.new("L", (w, h), 150)
    ImageDraw.Draw(glow).ellipse((w * 0.09, h * 0.12, w * 0.91, h * 0.88), fill=8)
    glow = glow.filter(ImageFilter.GaussianBlur(w * 0.11))
    rgb = Image.merge("RGB", (glow, glow, glow))
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    img.paste(rgb.convert("RGBA"), (0, 0), rounded_mask(w, h, WINDOW_RADIUS + 2, inset=WINDOW_INSET - 2))
    return on_tall_texture(img)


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


def font_glyph(char, size, fill_w=1.0, height=None):
    """A white symbol from the free symbols font on transparent, `size` wide and `height`
    tall (square if not given), trimmed to the symbol's own edges and centred. Its width
    fills `fill_w` of the picture, unless that would make it too tall. Drawn big and shrunk
    for smooth edges."""
    height = height or size
    big = size * SS * 2
    font = ImageFont.truetype(SYMBOLS_FONT, big)
    canvas = Image.new("L", (big * 2, big * 2), 0)
    ImageDraw.Draw(canvas).text((big // 2, big // 2), char, font=font, fill=255)
    shape = canvas.crop(canvas.getbbox())
    tw, th = size * SS, height * SS
    scale = min(tw * fill_w / shape.width, th / shape.height)
    shape = shape.resize((max(1, round(shape.width * scale)), max(1, round(shape.height * scale))), Image.LANCZOS)
    mask = Image.new("L", (tw, th), 0)
    mask.paste(shape, ((tw - shape.width) // 2, (th - shape.height) // 2))
    mask = mask.resize((size, height), Image.LANCZOS)
    img = Image.new("RGBA", (size, height), (255, 255, 255, 0))
    img.putalpha(mask)
    return img


SUITS = {"S": "\u2660", "H": "\u2665", "D": "\u2666", "C": "\u2663"}


def suit(letter):
    """A suit symbol, tinted in game: 128 x 256 with the symbol's width filling the picture,
    centred top to bottom. The addon draws it 40% of the card wide (and twice that tall),
    so every suit is as wide as the app's (its suit frame is 40% wide, height to fit)."""
    return font_glyph(SUITS[letter], 128, 1.0, 256)


def star():
    """White star with a soft dark shadow (the app's star.fill with its shadow), trimmed
    tight so the addon can draw it a little bigger than before."""
    size = 32
    shape = font_glyph("\u2605", size, 0.9).split()[3]
    shadow = Image.new("L", (size, size), 0)
    shadow.paste(shape.point(lambda v: v * 90 // 255), (0, 1))
    shadow = shadow.filter(ImageFilter.GaussianBlur(0.8))
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    img.paste(Image.new("RGBA", (size, size), (0, 0, 0, 255)), (0, 0), shadow)
    img.paste(Image.new("RGBA", (size, size), (255, 255, 255, 255)), (0, 0), shape)
    return img


# The card shadow's picture: the card shape inset by SHADOW_PAD pixels on each side of the
# 256 x 362 area, blurred. The addon draws it that much bigger than the card.
SHADOW_PAD = 12


def card_shadow():
    """A soft dark card-shaped shadow under every card (the app's .shadow(black 15%,
    radius 1.5, y 1.5), a little stronger so the cards lift off WoW's felt)."""
    big = Image.new("L", (CARD_W, CARD_H), 0)
    inner = rounded_mask(CARD_W - 2 * SHADOW_PAD, CARD_H - 2 * SHADOW_PAD, RADIUS)
    big.paste(inner, (SHADOW_PAD, SHADOW_PAD))
    big = big.filter(ImageFilter.GaussianBlur(SHADOW_PAD / 2.5)).point(lambda v: v * 110 // 255)
    img = Image.new("RGBA", (CARD_W, CARD_H), (0, 0, 0, 0))
    img.putalpha(big)
    return on_tall_texture(img)


def badge_glow():
    """A soft white dot, tinted by the addon: the glow behind a Pollination/Smoked Out badge."""
    dot = Image.new("L", (64, 64), 0)
    ImageDraw.Draw(dot).ellipse((16, 16, 47, 47), fill=255)
    img = Image.new("RGBA", (64, 64), (255, 255, 255, 0))
    img.putalpha(dot.filter(ImageFilter.GaussianBlur(8)))
    return img


def box_glow():
    """A soft white light around a rounded box, nothing inside it, tinted gold by the
    addon: the glow round a winning result box."""
    box = Image.new("L", (64 * SS, 64 * SS), 0)
    ImageDraw.Draw(box).rounded_rectangle((16 * SS, 16 * SS, 48 * SS - 1, 48 * SS - 1), radius=10 * SS, fill=255)
    box = box.resize((64, 64), Image.LANCZOS)
    soft = box.filter(ImageFilter.GaussianBlur(6)).point(lambda v: min(255, v * 7 // 4))
    img = Image.new("RGBA", (64, 64), (255, 255, 255, 0))
    img.putalpha(ImageChops.subtract(soft, box))
    return img


# Playing cards (Solitaire, Beecell): the Mac's CardView drawn at runtime from these.
FACE_FONT = os.path.join(ROOT, "windows", "src", "SoliBee.Desktop", "Assets", "Apple Chancery.ttf")
RANKS = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]


def corner(rank, letter):
    """A playing card's corner index: rank and small suit side by side (the Mac's
    HStack of rank + suit), white for tinting, left-aligned in 64 x 32. The bottom-right
    corner shows it turned round (flipped texture coordinates)."""
    w, h = 64 * SS, 32 * SS
    img = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(img)
    rank_font = ImageFont.truetype(NUMBER_FONT_FILE, 30 * SS)
    box = d.textbbox((0, 0), rank, font=rank_font, anchor="ls")
    cap = d.textbbox((0, 0), "8", font=rank_font, anchor="ls")
    base_y = h // 2 + (cap[3] - cap[1]) // 2
    d.text((2 * SS - box[0], base_y), rank, font=rank_font, fill=255, anchor="ls")
    suit_w = 18 * SS
    glyph = font_glyph(SUITS[letter], 18 * SS // SS, 1.0, 18).split()[3].resize((suit_w, suit_w), Image.LANCZOS)
    x = 2 * SS + (box[2] - box[0]) + 2 * SS
    img.paste(255, (x, h // 2 - suit_w // 2), glyph)
    img = img.resize((64, 32), Image.LANCZOS)
    out = Image.new("RGBA", (64, 32), (255, 255, 255, 0))
    out.putalpha(img)
    return out


# Where the Mac puts J, Q and K (mac/src/Views/CardView.swift, CardCenterSuitView). It
# centres each letter's text box (its advance width, and the font's line height) on the
# card's centre, then nudges it by these points. So the Q's round part sits in the middle
# and its tail hangs right. (Windows nudges its J 4 points further left; the Mac wins.)
MAC_FACE_SIZE = 90                                       # DebugSettings.faceCardFontSize
MAC_FACE_OFFSETS = {"J": (0, -10), "Q": (-5, 0), "K": (-6, 0)}
FACE_TEX = 256         # square picture, shown card-wide (w x w) in UI/PlayingCard.lua
FACE_Q_WIDTH = 0.475   # the Q's ink is this share of the card's width (WoW's letter size)


def face_letter(letter):
    """J, Q or K in a script letter (the Mac's Apple Chancery face cards), white for tinting,
    placed exactly as the Mac places it and scaled to WoW's letter size. The picture's
    centre is the card's centre."""
    from fontTools.ttLib import TTFont
    tt = TTFont(FACE_FONT)
    upm = tt["head"].unitsPerEm
    hhea = tt["hhea"]
    advance = tt["hmtx"][tt.getBestCmap()[ord(letter)]][0]

    # One shared scale for all three, from the Q's ink width at the Mac's size.
    probe = ImageFont.truetype(FACE_FONT, MAC_FACE_SIZE * 8)
    canvas = Image.new("L", (MAC_FACE_SIZE * 24, MAC_FACE_SIZE * 24), 0)
    ImageDraw.Draw(canvas).text((MAC_FACE_SIZE * 8, MAC_FACE_SIZE * 8), "Q", font=probe, fill=255)
    box = canvas.getbbox()
    q_width = (box[2] - box[0]) / 8                      # in Mac points
    size = FACE_TEX * SS
    f = size * FACE_Q_WIDTH / q_width                    # picture pixels per Mac point

    k = MAC_FACE_SIZE / upm                              # Mac points per font unit
    line_h = (hhea.ascent - hhea.descent) * k
    ox, oy = MAC_FACE_OFFSETS[letter]
    left = size / 2 + (-advance * k / 2 + ox) * f
    baseline = size / 2 + (-line_h / 2 + hhea.ascent * k + oy) * f
    font = ImageFont.truetype(FACE_FONT, round(MAC_FACE_SIZE * f))
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).text((left, baseline), letter, font=font, fill=255, anchor="ls")
    mask = mask.resize((FACE_TEX, FACE_TEX), Image.LANCZOS)
    out = Image.new("RGBA", (FACE_TEX, FACE_TEX), (255, 255, 255, 0))
    out.putalpha(mask)
    return out


def number_font():
    """A bold (ExtraBold) copy of Nunito for the card numbers, plus its licence, into
    Media/Fonts/. WoW's own fonts have no bold."""
    from fontTools.ttLib import TTFont
    from fontTools.varLib import instancer
    out_dir = os.path.join(OUT, "Fonts")
    os.makedirs(out_dir, exist_ok=True)
    font = instancer.instantiateVariableFont(TTFont(NUMBER_FONT, recalcTimestamp=False), {"wght": NUMBER_WEIGHT})
    path = os.path.join(out_dir, "Nunito-ExtraBold.ttf")
    font.save(path)
    shutil.copy(os.path.join(FONTS, "nunito", "OFL.txt"), os.path.join(out_dir, "Nunito-OFL.txt"))
    print("wrote", os.path.relpath(path, ROOT))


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
    number_font()   # first: the card corners are drawn with it
    save(vignette(), "felt_vignette.tga")
    save(rules_box(), "rules_box.tga")
    save(card_face(), "card_face.tga")
    save(card_mask(), "card_mask.tga")
    save(card_ring(10), "card_ring.tga")
    save(card_ring(18), "card_ring_thick.tga")  # the app's 14pt Hierarchy/Frenzy border
    save(card_back(), "card_back.tga")
    save(card_back_rainbow(), "card_back_rainbow.tga")
    save(card_back_vulpera(), "card_back_vulpera.tga")
    save(card_back_moogle(), "card_back_moogle.tga")
    save(card_window_frame(), "card_window.tga")
    save(card_window_fill(), "card_window_fill.tga")
    save(card_window_fill_edge(), "card_window_fill_edge.tga")
    save(watermark(), "solibee_watermark.tga")
    save(board_bee(), "board_bee.tga")
    for letter in SUITS:
        save(suit(letter), "suit_%s.tga" % letter)
    # Square heart and club for small icons (favourite marker, Manage Decks' search card,
    # the inline heart in text), where the tall suit pictures would be squashed.
    save(font_glyph(SUITS["H"], 128), "icon_heart.tga")
    save(font_glyph(SUITS["C"], 128), "icon_club.tga")
    for letter in SUITS:
        for rank in RANKS:
            save(corner(rank, letter), os.path.join("Cards", "corner_%s%s.tga" % (letter, rank)))
    for letter in ("J", "Q", "K"):
        save(face_letter(letter), os.path.join("Cards", "face_%s.tga" % letter))
    save(card_shadow(), "card_shadow.tga")
    save(star(), "star.tga")
    save(badge_glow(), "badge_glow.tga")
    save(box_glow(), "box_glow.tga")
    save(icon(), "icon.tga")


if __name__ == "__main__":
    main()
