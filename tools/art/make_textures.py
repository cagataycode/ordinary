"""Paints the street kit's textures at 48 texels per meter, palette colors only.

Run from the project folder:
    python3 tools/art/make_textures.py

Writes PNGs to assets/textures/street/. Colors come from
assets/palette/pixel-rpg.gpl; shade steps mix toward `slate` (darker) or
`frame` (lighter), never toward black or white (see the design system's
"World and pixels" page). No outlines, AO or baked shadows: the post-process
and toon bands do that. Light is painted only where it is emissive.
Deterministic: the same seed gives the same textures.
"""
import struct
import zlib
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures" / "street"
TPM = 48  # texels per meter

# --- palette -----------------------------------------------------------------

PAL = {}
for line in (ROOT / "assets" / "palette" / "pixel-rpg.gpl").read_text().splitlines():
    parts = line.split()
    if len(parts) == 4 and parts[0].isdigit():
        PAL[parts[3]] = np.array([int(p) for p in parts[:3]], dtype=float) / 255


def c(name):
    return PAL[name].copy()


def mix(a, b, t):
    a = PAL[a] if isinstance(a, str) else a
    b = PAL[b] if isinstance(b, str) else b
    return a + (b - a) * t


def shade(col, k):
    """k < 0 darkens toward slate, k > 0 lightens toward frame."""
    return mix(col, "slate" if k < 0 else "frame", abs(k))


def lit(col, k):
    """Darkening for emissive art, where slate would read as a hole."""
    col = PAL[col] if isinstance(col, str) else col
    return col * (1 - k)


# --- canvas ------------------------------------------------------------------

class Canvas:
    def __init__(self, w, h, col):
        self.w, self.h = w, h
        self.px = np.zeros((h, w, 4))
        self.px[..., 3] = 1
        self.rect(0, 0, w, h, col)

    def _c(self, col):
        return PAL[col] if isinstance(col, str) else col

    def rect(self, x, y, w, h, col):
        x0, y0 = max(0, x), max(0, y)
        x1, y1 = min(self.w, x + w), min(self.h, y + h)
        if x1 > x0 and y1 > y0:
            self.px[y0:y1, x0:x1, :3] = self._c(col)

    def dot(self, x, y, col, wrap=False):
        if wrap:
            x, y = x % self.w, y % self.h
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[y, x, :3] = self._c(col)

    def get(self, x, y):
        return self.px[y % self.h, x % self.w, :3].copy()

    def frame(self, x, y, w, h, col, t=1):
        self.rect(x, y, w, t, col)
        self.rect(x, y + h - t, w, t, col)
        self.rect(x, y, t, h, col)
        self.rect(x + w - t, y, t, h, col)

    def disc(self, cx, cy, r, col):
        for y in range(int(cy - r), int(cy + r) + 1):
            for x in range(int(cx - r), int(cx + r) + 1):
                if (x - cx + 0.5) ** 2 + (y - cy + 0.5) ** 2 <= r * r:
                    self.dot(x, y, col)

    def save(self, name):
        OUT.mkdir(parents=True, exist_ok=True)
        data = (np.clip(self.px, 0, 1) * 255 + 0.5).astype(np.uint8)
        raw = b"".join(b"\x00" + data[y].tobytes() for y in range(self.h))

        def chunk(t, d):
            return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)

        png = (b"\x89PNG\r\n\x1a\n"
               + chunk(b"IHDR", struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0))
               + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))
        (OUT / f"{name}.png").write_bytes(png)
        print(f"  {name}.png  {self.w}x{self.h}")


rng = np.random.default_rng(1971)


def chance(p):
    return rng.random() < p


def pick(options, weights=None):
    i = rng.choice(len(options), p=weights)
    return options[i]


# --- 5x7 pixel font for signs ---------------------------------------------------

FONT = {
    "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
    "C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."],
    "D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
    "E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
    "F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
    "G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".###."],
    "H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "I": [".###.", "..#..", "..#..", "..#..", "..#..", "..#..", ".###."],
    "K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
    "L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
    "M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
    "N": ["#...#", "##..#", "#.#.#", "#.#.#", "#..##", "#...#", "#...#"],
    "O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
    "R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
    "S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
    "T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
    "U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "##.##", "#...#"],
    "Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
    "0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
    "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
    "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
    "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
    "7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
    "-": [".....", ".....", ".....", "#####", ".....", ".....", "....."],
    " ": [".....", ".....", ".....", ".....", ".....", ".....", "....."],
}


def text_width(text, scale=1, gap=1):
    return len(text) * (5 + gap) * scale - gap * scale


def draw_text(cv, text, x, y, col, scale=1, gap=1):
    for ch in text:
        glyph = FONT[ch]
        for gy, row in enumerate(glyph):
            for gx, bit in enumerate(row):
                if bit == "#":
                    cv.rect(x + gx * scale, y + gy * scale, scale, scale, col)
        x += (5 + gap) * scale


# --- tiling surfaces (UVs repeat in world meters) -------------------------------

def brick(name, base="brick", w=96, h=144):
    """2m x 3m. Stretcher bond, 12x4 texel bricks incl. joints."""
    cv = Canvas(w, h, base)
    joint = mix(base, "mortar", 0.4)
    tones = [c(base), shade(base, -0.12), shade(base, 0.07), mix(base, "brick-dark", 0.45), shade(base, -0.05)]
    for row in range(h // 4):
        y = row * 4
        cv.rect(0, y + 3, w, 1, joint)
        off = 6 if row % 2 else 0
        for b in range(w // 12 + 1):
            x = b * 12 + off
            tone = pick(tones, [0.4, 0.2, 0.15, 0.1, 0.15])
            for dx in range(11):
                for dy in range(3):
                    cv.dot(x + dx, y + dy, tone, wrap=True)
            cv.dot(x + 11, y, joint, wrap=True)
            cv.dot(x + 11, y + 1, joint, wrap=True)
            cv.dot(x + 11, y + 2, joint, wrap=True)
            if chance(0.12):  # chipped corner
                cv.dot(x + pick([0, 10]), y + pick([0, 2]), joint, wrap=True)
    cv.save(name)


def render_wall(name, base, w=96, h=144, cracks=2):
    cv = Canvas(w, h, base)
    for _ in range(int(w * h * 0.04)):
        cv.dot(int(rng.integers(w)), int(rng.integers(h)), shade(base, pick([-0.06, -0.1, 0.05])))
    # broad, soft patches of older paint
    for _ in range(3):
        px, py = int(rng.integers(w)), int(rng.integers(h))
        pw, ph = int(rng.integers(10, 30)), int(rng.integers(8, 24))
        tone = shade(base, pick([-0.04, 0.03]))
        for y in range(ph):
            for x in range(pw):
                if chance(0.7):
                    cv.dot(px + x, py + y, tone, wrap=True)
    for _ in range(cracks):
        x, y = int(rng.integers(w)), int(rng.integers(h))
        for _ in range(int(rng.integers(6, 14))):
            cv.dot(x, y, shade(base, -0.3), wrap=True)
            y += 1
            x += int(pick([-1, 0, 0, 1]))
    cv.save(name)


def pavement(name, w=96, h=96):
    """2m x 2m of 32-texel (0.67m) slabs."""
    base = "pavement"
    cv = Canvas(w, h, base)
    joint = shade(base, -0.28)
    for sy in range(h // 32):
        for sx in range(w // 32):
            tone = shade(base, pick([0.0, -0.05, 0.05, -0.08]))
            cv.rect(sx * 32 + 1, sy * 32 + 1, 31, 31, tone)
            for _ in range(18):
                cv.dot(sx * 32 + 1 + int(rng.integers(31)), sy * 32 + 1 + int(rng.integers(31)),
                       shade(tone, pick([-0.08, 0.06])))
            if chance(0.25):  # crack
                x, y = sx * 32 + int(rng.integers(4, 28)), sy * 32 + 1
                for _ in range(int(rng.integers(5, 16))):
                    cv.dot(x, y, joint)
                    y += 1
                    x += int(pick([-1, 0, 1]))
            if chance(0.4):  # chewing gum
                cv.dot(sx * 32 + int(rng.integers(3, 29)), sy * 32 + int(rng.integers(3, 29)), shade(base, 0.25))
        cv.rect(0, sy * 32, w, 1, joint)
    for sx in range(w // 32):
        cv.rect(sx * 32, 0, 1, h, joint)
    cv.save(name)


def asphalt(name, w=96, h=96):
    base = "asphalt"
    cv = Canvas(w, h, base)
    for _ in range(int(w * h * 0.12)):
        cv.dot(int(rng.integers(w)), int(rng.integers(h)), shade(base, pick([0.1, 0.16, -0.12])))
    # a repaired patch
    px, py = int(rng.integers(w)), int(rng.integers(h))
    for y in range(22):
        for x in range(30):
            if chance(0.85):
                cv.dot(px + x, py + y, shade(base, -0.08), wrap=True)
    cv.save(name)


def slate_roof(name, w=96, h=96):
    base = "slate"
    cv = Canvas(w, h, base)
    for row in range(h // 6):
        off = 4 if row % 2 else 0
        for t in range(w // 8 + 1):
            tone = shade(base, pick([0.0, 0.06, -0.08, 0.1]))
            cv.rect((t * 8 + off) % w, row * 6, 7, 5, tone)
            if (t * 8 + off) % w + 7 > w:
                cv.rect(0, row * 6, (t * 8 + off) % w + 7 - w, 5, tone)
        cv.rect(0, row * 6 + 5, w, 1, shade(base, -0.35))
    cv.save(name)


# --- single-use art (UVs fill the face 0..1) -------------------------------------

def window_dark(name, w=58, h=72, variant=0):
    cv = Canvas(w, h, "glass")
    bar = c("frame")
    # what's behind: a dim room, maybe net curtains
    if variant == 1:
        for x in range(w):
            for y in range(h):
                if (x + y) % 3 == 0:
                    cv.dot(x, y, shade("glass", 0.12))
    if variant == 2:  # a dark houseplant on the sill
        for y in range(h - 16, h):
            for x in range(6, 18):
                if chance(0.55):
                    cv.dot(x, y, mix("glass", "foliage", 0.5))
    # reflection streaks
    for k in range(3):
        x0 = 8 + k * 4 + int(rng.integers(0, 3))
        for i in range(10 - k * 3):
            cv.dot(x0 + i, 8 + i * 2 - k, shade("glass", 0.22))
    # sash window: meeting rail and glazing bars
    cv.rect(0, h // 2 - 1, w, 3, bar)
    cv.rect(w // 2 - 1, 0, 2, h, bar)
    cv.save(name)


def window_lit(name, w=58, h=72, variant=0):
    warm = c("window-warm")
    cv = Canvas(w, h, warm)
    back = lit("window-warm", 0.25)  # the far wall, lit
    cv.rect(0, 0, w, h * 2 // 3, back)
    if variant == 0:  # curtains open, lamp on a sideboard
        cur = mix("cloth-burgundy", "window-warm", 0.35)
        cv.rect(0, 0, 9, h, cur)
        cv.rect(w - 9, 0, 9, h, cur)
        for y in range(0, h, 3):
            cv.dot(4, y, lit(cur, 0.25))
            cv.dot(w - 5, y, lit(cur, 0.25))
        cv.rect(30, 44, 14, 3, lit("wood", 0.1))  # sideboard
        cv.rect(34, 34, 6, 6, c("lamp-sodium"))  # shade
        cv.rect(36, 40, 2, 4, lit("metal-dark", 0.0))
    elif variant == 1:  # blind half down
        blind = mix("render-cream", "window-warm", 0.4)
        cv.rect(0, 0, w, h // 2, blind)
        for y in range(0, h // 2, 3):
            cv.rect(0, y + 2, w, 1, lit(blind, 0.18))
        cv.rect(18, 50, 22, 10, lit("screen-cold", 0.0))  # a TV glow
        cv.rect(20, 52, 18, 6, mix("screen-cold", "window-warm", 0.4))
    else:  # bare bulb, bookshelf
        cv.rect(w // 2 - 1, 0, 2, 10, lit("metal-dark", 0.0))
        cv.disc(w // 2, 12, 3, c("frame"))
        for sy in (30, 44, 58):
            cv.rect(4, sy, 22, 1, lit("wood", 0.0))
            x = 5
            while x < 25:
                bw = int(rng.integers(1, 4))
                cv.rect(x, sy - int(rng.integers(5, 9)), bw, 9, pick(
                    [c("cloth-navy"), c("cloth-burgundy"), c("cloth-mustard"), c("cloth-olive"), c("frame")]))
                x += bw + int(pick([0, 0, 1]))
            cv.rect(4, sy, 22, 1, lit("wood", 0.0))
    bar = lit("frame", 0.55)  # glazing bars seen against the light
    cv.rect(0, h // 2 - 1, w, 3, bar)
    cv.rect(w // 2 - 1, 0, 2, h, bar)
    cv.save(name)


def door_panel(name, col, w=48, h=106):
    cv = Canvas(w, h, col)
    edge = shade(col, -0.25)
    hi = shade(col, 0.15)
    # fanlight
    cv.rect(0, 0, w, 16, "glass")
    cv.rect(0, 16, w, 2, "frame")
    for i in range(4):
        cv.rect(4 + i * 11, 0, 1, 16, "frame")
    # four panels
    for px, py, pw, ph in ((6, 24, 15, 32), (27, 24, 15, 32), (6, 64, 15, 34), (27, 64, 15, 34)):
        cv.frame(px, py, pw, ph, edge)
        cv.rect(px + 1, py + 1, pw - 2, 1, hi)
    cv.rect(18, 58, 12, 3, "metal-dark")  # letterbox
    cv.rect(18, 58, 12, 1, "mortar")
    cv.rect(40, 62, 2, 2, "lamp-sodium")  # brass knob
    cv.rect(22, 30, 4, 5, "lamp-sodium")  # number plate
    cv.save(name)


def shop_door(name, w=48, h=106):
    cv = Canvas(w, h, "paint-green")
    cv.rect(5, 5, w - 10, h - 24, "glass")
    cv.rect(5, h - 14, w - 10, 6, shade("paint-green", -0.2))
    cv.rect(w - 9, 50, 2, 14, "frame")  # handle
    # opening-hours sticker
    cv.rect(10, 12, 12, 9, "frame")
    for y in (14, 16, 18):
        cv.rect(12, y, 8, 1, "slate")
    cv.save(name)


def shop_interior_market(name, w=125, h=86):
    """Mini market window: fluorescent-lit shelves seen through glass. Emissive."""
    wall = mix("screen-cold", "frame", 0.6)
    cv = Canvas(w, h, wall)
    cv.rect(0, 0, w, 4, c("frame"))  # strip light
    products = [c("cloth-mustard"), c("neon-rose"), c("paint-green"), c("cloth-burgundy"), c("frame"),
                c("ember"), c("cloth-navy"), c("render-cream"), c("neon-cyan")]
    for sy in range(18, h - 6, 17):
        x = 2
        while x < w - 2:
            pw = int(rng.integers(2, 5))
            ph = int(rng.integers(5, 11))
            col = pick(products)
            cv.rect(x, sy - ph, pw, ph, col)
            cv.rect(x, sy - ph, pw, 1, mix(col, "frame", 0.4))
            x += pw + int(pick([0, 1, 1, 3]))
        cv.rect(0, sy, w, 2, lit("frame", 0.35))  # shelf edge
    # a fridge on the right
    cv.rect(w - 26, 6, 24, h - 6, mix("screen-cold", "frame", 0.3))
    for sy in range(16, h - 4, 14):
        for x in range(w - 24, w - 4, 3):
            cv.rect(x, sy - 6, 2, 6, pick(products))
    cv.rect(w - 27, 6, 1, h - 6, lit("metal-dark", 0.0))
    # window posters taped to the glass, from inside
    cv.rect(8, h - 30, 18, 24, c("cloth-mustard"))
    draw_text(cv, "2 4", 9, h - 26, c("paint-oxblood"))
    cv.rect(10, h - 16, 14, 1, c("paint-oxblood"))
    cv.rect(10, h - 13, 10, 1, c("paint-oxblood"))
    cv.save(name)


def shop_interior_laundry(name, w=125, h=86):
    wall = mix("screen-cold", "render-cream", 0.5)
    cv = Canvas(w, h, wall)
    cv.rect(0, 0, w, 3, c("frame"))
    cv.rect(0, 40, w, 2, lit("render-grey", 0.2))  # top of the machines
    for i in range(5):
        x = 3 + i * 24
        cv.rect(x, 42, 22, h - 42, c("frame"))
        cv.rect(x, 42, 22, 4, mix("frame", "metal-dark", 0.25))
        cv.disc(x + 11, 64, 8, lit("metal-dark", 0.0))
        cv.disc(x + 11, 64, 6, pick([c("glass"), mix("glass", "cloth-navy", 0.4), mix("glass", "cloth-burgundy", 0.4)]))
        cv.dot(x + 9, 61, shade("glass", 0.4))
        cv.rect(x + 3, 47, 3, 2, pick([c("neon-cyan"), c("ember")]))
    # dryers stacked on top
    for i in range(3):
        x = 4 + i * 40
        cv.rect(x, 8, 34, 30, mix("frame", "render-grey", 0.3))
        cv.disc(x + 17, 23, 10, lit("metal-dark", 0.0))
        cv.disc(x + 17, 23, 8, c("glass"))
    cv.save(name)


def shutter(name, w=288, h=120):
    """A closed roller shutter, 6m x 2.5m, with a tag."""
    base = mix("render-grey", "metal-dark", 0.35)
    cv = Canvas(w, h, base)
    for y in range(0, h, 4):
        cv.rect(0, y, w, 1, shade(base, 0.12))
        cv.rect(0, y + 3, w, 1, shade(base, -0.2))
    for _ in range(int(w * h * 0.02)):  # rust and grime
        cv.dot(int(rng.integers(w)), int(rng.integers(h)), mix(base, "rust", 0.5))
    cv.rect(0, h - 6, w, 6, shade(base, -0.3))  # bottom rail
    cv.rect(w // 2 - 6, h - 10, 12, 4, "metal-dark")  # lock
    # graffiti tag: a looping 2px line
    x, y = 60.0, 50.0
    ang = 0.0
    for i in range(140):
        ang += float(rng.normal(0, 0.5))
        x += np.cos(ang) * 1.6
        y += np.sin(ang) * 1.2
        y = min(max(y, 30), 80)
        cv.rect(int(x), int(y), 2, 2, "paint-oxblood")
    draw_text(cv, "TO LET", 180, 40, c("frame"), scale=2)
    cv.rect(176, 36, text_width("TO LET", 2) + 8, 1, c("frame"))
    cv.rect(176, 36 + 22, text_width("TO LET", 2) + 8, 1, c("frame"))
    cv.save(name)


def fascia(name, text, w, h, board, letter, emissive_mask=False):
    cv = Canvas(w, h, board)
    cv.rect(0, 0, w, 2, shade(board, 0.2))
    cv.rect(0, h - 2, w, 2, shade(board, -0.3))
    scale = 2
    tw = text_width(text, scale, 1)
    x0 = (w - tw) // 2
    y0 = (h - 7 * scale) // 2
    draw_text(cv, text, x0, y0, letter, scale)
    cv.save(name)
    if emissive_mask:
        mask = Canvas(w, h, np.zeros(3))
        draw_text(mask, text, x0, y0, letter, scale)
        mask.save(name + "_emit")


def poster(name, w, h, scheme):
    cv = Canvas(w, h, scheme[0])
    cv.rect(2, 2, w - 4, h // 2, scheme[1])
    cv.disc(w // 2, h // 4 + 2, min(w, h) // 6, scheme[2])
    for y in range(h // 2 + 6, h - 4, 4):
        cv.rect(3, y, int(rng.integers(w // 3, w - 6)), 2, scheme[3])
    cv.save(name)


def bus_sign(name, w=24, h=24):
    cv = Canvas(w, h, "frame")
    cv.disc(12, 12, 11, "paint-oxblood")
    cv.rect(2, 9, 20, 6, "cloth-navy")
    draw_text(cv, "BUS", 4, 8, c("frame"))
    cv.save(name)


def main():
    print("Street kit textures ->", OUT.relative_to(ROOT))
    brick("brick")
    brick("brick_dark", base="brick-dark")
    render_wall("render_cream", "render-cream")
    render_wall("render_grey", "render-grey", cracks=4)
    render_wall("concrete", "concrete", cracks=3)
    pavement("pavement")
    asphalt("asphalt")
    slate_roof("slate_roof")
    for v in range(3):
        window_dark(f"window_dark_{v}", variant=v)
        window_lit(f"window_lit_{v}", variant=v)
    door_panel("door_oxblood", "paint-oxblood")
    door_panel("door_green", "paint-green")
    shop_door("shop_door")
    shop_interior_market("shop_market")
    shop_interior_laundry("shop_laundry")
    shutter("shutter")
    fascia("sign_market", "MINI MARKET", 336, 29, "paint-green", c("render-cream"))
    fascia("sign_laundry", "LAUNDRETTE", 288, 29, "metal-dark", c("neon-rose"), emissive_mask=True)
    poster("poster_gig", 24, 34, [c("render-cream"), c("cloth-navy"), c("neon-rose"), c("slate")])
    poster("poster_lost", 20, 28, [c("frame"), c("render-grey"), c("cloth-mustard"), c("slate")])
    poster("ad_shelter", 58, 84, [c("cloth-navy"), c("neon-cyan"), c("frame"), c("frame")])
    bus_sign("bus_sign")


if __name__ == "__main__":
    main()
