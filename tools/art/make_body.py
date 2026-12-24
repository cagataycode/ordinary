"""Builds a character body in Blender as smooth, whole garments, and exports it
as glTF for Godot.

Headless, from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/art/make_body.py -- --look hero

Each garment is a solid described by distances (a signed distance field):
rounded limbs and torsos melted together, so a sleeve runs into the shoulder
and a knee bends without a seam. Pockets, scarves and eyes are cut from the
surface under them, a few millimetres out, so they can't sink in. The solids
are turned into meshes, thinned, and weighted to the bones.

The rig, palette and body types come from make_character.py: same bone names,
so the shared clips and the import settings fit. The arms rest 45 degrees out
instead of hanging, so the shoulders keep their shape when the clips lower them.
"""

import math
import os
import sys

import bpy
import numpy as np
import openvdb
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_character as rigging  # noqa: E402

## Who wears what. The residents match their portraits (scripts/ui/portrait.gd,
## CAST): skin, hair, cut, coat and detail. tests/test_bodies.gd checks it.
##   body, build  the figure (make_character.py's BODIES and BUILDS)
##   soft         narrower shoulders and jaw, a waist and a bust
##   cut          part, crop, bald, bun, bob, long, curls, tuft
##   face         beard, moustache, glasses, freckles, hoops, stud
##   top          a garment in TOPS, in the coat color; shirt shows at its neck
##   lower        trousers, skirt or shorts; legs is what shows under the last two
LOOKS = {
    "hero": {"cut": "part", "skin": 2, "hair": "hair-brown", "top": "coat", "coat": "hero-coat", "trim": "cloth-navy",
             "scarf": "hero-scarf", "trousers": "hero-trousers", "shoes": "cloth-charcoal", "soles": "hair-grey"},

    # The residents.
    "edna": {"body": "older", "soft": True, "cut": "bun", "face": ["glasses"], "skin": 2, "hair": "hair-white",
             "top": "long", "coat": "cloth-burgundy", "trim": "hair-black", "lower": "skirt", "trousers": "stone",
             "legs": "cloth-charcoal", "shoes": "hair-black"},
    "dev": {"build": ["thin"], "cut": "part", "face": ["beard"], "skin": 4, "hair": "hair-black",
            "top": "hoodie", "coat": "paint-green", "shirt": "cloth-cream", "trousers": "cloth-denim",
            "shoes": "cloth-charcoal", "soles": "cloth-cream"},
    "kez": {"build": ["short"], "soft": True, "cut": "bob", "cap": True, "skin": 3, "hair": "hair-plum",
            "top": "jacket", "coat": "cloth-denim", "shirt": "cloth-charcoal", "trousers": "cloth-charcoal", "shoes": "hair-black"},
    "leon": {"body": "teen", "cut": "curls", "face": ["stud"], "skin": 5, "hair": "hair-black",
             "top": "hoodie", "coat": "cloth-burgundy", "shirt": "cloth-cream", "trousers": "cloth-charcoal",
             "shoes": "cloth-cream", "soles": "hair-grey"},
    "ball": {"body": "child", "cut": "tuft", "face": ["freckles"], "skin": 1, "hair": "hair-ginger",
             "top": "jumper", "coat": "cloth-mustard", "shirt": "cloth-cream", "lower": "shorts", "trousers": "cloth-navy",
             "legs": "skin-1", "shoes": "cloth-charcoal", "soles": "cloth-cream"},
    "fiona": {"build": ["heavy"], "soft": True, "cut": "bun", "band": "cloth-red", "skin": 3, "hair": "hair-plum",
              "top": "coat", "coat": "cloth-cream", "trim": "stone", "shirt": "paint-green", "trousers": "cloth-charcoal",
              "shoes": "hair-black"},
    "gary": {"build": ["broad"], "cut": "crop", "face": ["beard"], "skin": 5, "hair": "hair-black",
             "top": "coat", "coat": "cloth-mustard", "trim": "wood", "shirt": "cloth-cream", "trousers": "cloth-charcoal",
             "shoes": "wood"},
    "winston": {"body": "older", "cut": "bald", "face": ["moustache"], "skin": 3, "hair": "hair-silver",
                "top": "cardigan", "coat": "cloth-olive", "trim": "bark", "shirt": "cloth-cream", "trousers": "cloth-charcoal",
                "shoes": "bark"},
    "nadia": {"build": ["short"], "soft": True, "cut": "long", "face": ["hoops"], "skin": 4, "hair": "hair-black",
              "top": "cardigan", "coat": "cloth-burgundy", "trim": "hair-black", "shirt": "cloth-cream",
              "trousers": "cloth-navy", "shoes": "hair-black"},
    "train": {"build": ["thin"], "cut": "bald", "face": ["glasses"], "skin": 4, "hair": "hair-smoke",
              "top": "long", "coat": "cloth-charcoal", "trim": "hair-black", "shirt": "cloth-denim", "trousers": "cloth-navy",
              "shoes": "hair-black"},
    "iris": {"build": ["tall", "thin"], "soft": True, "cut": "long", "face": ["freckles"], "skin": 1, "hair": "hair-ginger",
             "top": "cardigan", "coat": "cloth-mustard", "trim": "wood", "shirt": "cloth-charcoal", "lower": "skirt",
             "trousers": "cloth-olive", "legs": "cloth-charcoal", "shoes": "bark"},
    "pete": {"body": "older", "build": ["heavy"], "cut": "bald", "face": ["beard"], "skin": 2, "hair": "hair-silver",
             "top": "coat", "coat": "cloth-navy", "trim": "hair-black", "shirt": "cloth-olive", "trousers": "bark",
             "shoes": "hair-black"},
    "ruth": {"body": "older", "soft": True, "cut": "curls", "face": ["glasses"], "skin": 5, "hair": "hair-smoke",
             "top": "cardigan", "coat": "paint-green", "trim": "hero-scarf", "shirt": "cloth-cream", "lower": "skirt",
             "trousers": "cloth-navy", "legs": "cloth-charcoal", "shoes": "hair-black"},
    "malcolm": {"build": ["thin"], "cut": "part", "skin": 2, "hair": "hair-brown", "top": "suit", "coat": "cloth-navy",
                "trim": "hair-black", "shirt": "cloth-cream", "tie": "cloth-red", "trousers": "cloth-navy", "shoes": "hair-black"},
    "book": {"build": ["short"], "soft": True, "cut": "bob", "face": ["glasses"], "skin": 4, "hair": "hair-brown",
             "top": "long", "coat": "cloth-olive", "trim": "bark", "scarf": "cloth-cream", "trousers": "cloth-charcoal", "shoes": "bark"},
    "priya": {"build": ["short"], "soft": True, "cut": "bun", "face": ["hoops"], "skin": 4, "hair": "hair-black",
              "top": "jacket", "coat": "cloth-denim", "shirt": "cloth-mustard", "lower": "skirt", "trousers": "cloth-burgundy",
              "legs": "cloth-charcoal", "shoes": "hair-black"},
    "hamid": {"build": ["tall", "thin"], "cut": "part", "face": ["moustache"], "skin": 3, "hair": "hair-black",
              "top": "jacket", "coat": "paint-green", "shirt": "cloth-charcoal", "trousers": "cloth-charcoal", "shoes": "bark"},
    "callum": {"build": ["broad"], "cut": "crop", "cap": True, "skin": 2, "hair": "hair-brown",
               "top": "jacket", "coat": "cloth-denim", "shirt": "cloth-cream", "trousers": "cloth-olive", "shoes": "bark"},
    "sofia": {"build": ["heavy"], "soft": True, "cut": "curls", "face": ["hoops"], "skin": 3, "hair": "hair-plum",
              "top": "jumper", "coat": "paint-oxblood", "shirt": "paint-oxblood", "apron": "cloth-cream",
              "trousers": "cloth-charcoal", "shoes": "hair-black"},
    "trolley": {"body": "teen", "cut": "tuft", "cap": True, "skin": 5, "hair": "hair-black",
                "top": "hoodie", "coat": "cloth-cream", "shirt": "cloth-burgundy", "trousers": "cloth-denim",
                "shoes": "cloth-burgundy", "soles": "cloth-cream"},

    # The passers-by: one of each build.
    "older": {"body": "older", "soft": True, "cut": "curls", "skin": 1, "hair": "hair-silver", "top": "coat",
              "coat": "cloth-olive", "trim": "bark", "scarf": "cloth-cream", "trousers": "cloth-charcoal", "shoes": "bark"},
    "teen": {"body": "teen", "soft": True, "cut": "long", "skin": 4, "hair": "hair-black", "top": "hoodie",
             "coat": "cloth-mustard", "shirt": "cloth-cream", "trousers": "cloth-denim", "shoes": "cloth-cream", "soles": "hair-grey"},
    "child": {"body": "child", "soft": True, "cut": "bob", "skin": 3, "hair": "hair-brown", "top": "jumper",
              "coat": "cloth-burgundy", "shirt": "cloth-cream", "lower": "skirt", "trousers": "cloth-navy",
              "legs": "cloth-cream", "shoes": "hair-black"},
    "thin": {"build": ["thin"], "cut": "crop", "skin": 1, "hair": "hair-blond", "top": "jacket", "coat": "cloth-charcoal",
             "shirt": "cloth-cream", "trousers": "cloth-denim", "shoes": "hair-black", "soles": "cloth-cream"},
    "heavy": {"build": ["heavy"], "soft": True, "cut": "bob", "skin": 2, "hair": "hair-auburn", "top": "cardigan",
              "coat": "cloth-denim", "trim": "cloth-cream", "shirt": "cloth-cream", "trousers": "cloth-charcoal", "shoes": "bark"},
    "broad": {"build": ["broad"], "cut": "crop", "face": ["beard"], "skin": 1, "hair": "hair-auburn", "top": "jacket",
              "coat": "cloth-navy", "shirt": "cloth-mustard", "trousers": "cloth-denim", "shoes": "bark"},
    "tall": {"build": ["tall", "thin"], "cut": "curls", "skin": 5, "hair": "hair-black", "top": "coat", "coat": "paint-oxblood",
             "trim": "hair-black", "scarf": "stone", "trousers": "cloth-charcoal", "shoes": "hair-black"},
    "short": {"build": ["short"], "soft": True, "cut": "bun", "skin": 4, "hair": "hair-black", "top": "coat",
              "coat": "cloth-burgundy", "trim": "hair-black", "shirt": "cloth-cream", "trousers": "cloth-navy", "shoes": "hair-black"},
    "older-heavy": {"body": "older", "build": ["heavy"], "cut": "crop", "cap": True, "face": ["moustache"], "skin": 1,
                    "hair": "hair-grey", "top": "coat", "coat": "wood", "trim": "bark", "shirt": "cloth-cream",
                    "trousers": "cloth-navy", "shoes": "hair-black"},
}

## Garments for the upper body.
##   hem      height of its lower edge on the adult
##   opening  lowest point of the V that shows the shirt; None: closed to the neck
TOPS = {
    "coat": {"hem": 0.755, "opening": 1.25, "placket": True, "pockets": 0.925, "collar": True},
    "long": {"hem": 0.620, "opening": 1.28, "placket": True, "pockets": 0.900, "collar": True},
    "jacket": {"hem": 0.865, "opening": 1.14, "zip": True, "collar": True, "band": True},
    "suit": {"hem": 0.800, "opening": 1.09, "pockets": 0.930, "collar": True},
    "cardigan": {"hem": 0.805, "opening": 1.13, "placket": True, "pockets": 0.915, "band": True},
    "hoodie": {"hem": 0.855, "opening": 1.36, "hood": True, "pouch": True, "band": True},
    "jumper": {"hem": 0.860, "opening": 1.365, "band": True},
}

## Degrees the arms rest away from hanging straight down.
ARM_OUT = 45.0
UPPER_ARM, FOREARM, HAND = 0.262, 0.235, 0.09

SHOULDER = np.array((0.158, -0.010, 1.328))
ARM = np.array((math.sin(math.radians(ARM_OUT)), 0.0, -math.cos(math.radians(ARM_OUT))))
FORE = np.array((ARM[0], -0.10, ARM[2]))
FORE = FORE / np.linalg.norm(FORE)
ELBOW = SHOULDER + ARM * UPPER_ARM
WRIST = ELBOW + FORE * FOREARM
FINGERS = WRIST + FORE * HAND

rigging.JOINTS.update({
    "sternum.L": (0.028, -0.055, 1.335),
    "shoulder.L": tuple(SHOULDER), "elbow.L": tuple(ELBOW), "wrist.L": tuple(WRIST), "fingers.L": tuple(FINGERS),
    "hip.L": (0.086, 0.0, 0.88), "knee.L": (0.090, -0.008, 0.48), "ankle.L": (0.094, 0.018, 0.085),
    "ball.L": (0.098, -0.085, 0.03), "toe.L": (0.100, -0.15, 0.025),
})
for _bone, _head, _tail, _parent, _connected in rigging.bone_list():
    if _bone in rigging.LIMB_SEGMENTS:
        rigging.LIMB_SEGMENTS[_bone] = (rigging.ref_joint(_head), rigging.ref_joint(_tail))
HIP, KNEE, ANKLE, BALL = (np.array(rigging.JOINTS[n + ".L"]) for n in ("hip", "knee", "ankle", "ball"))


# --- Distances ---------------------------------------------------------------
# Points are arrays of shape (..., 3). Every solid returns metres to its
# surface, negative inside.


def step(x, a, b):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def melt(a, b, k):
    """The two solids joined, with a fillet about k wide."""
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b * (1.0 - h) + a * h - k * h * (1.0 - h)


def carve(a, b, k):
    """a without b, the cut's edge rounded by k."""
    return -melt(-a, b, k)


def both(a, b, k=0.004):
    return -melt(-a, -b, k)


def ball(p, c, r):
    q = (p - np.asarray(c)) / np.asarray(r)
    k0 = np.linalg.norm(q, axis=-1)
    k1 = np.linalg.norm(q / np.asarray(r), axis=-1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)


def cone(p, a, b, ra, rb, flat=None):
    """A rounded limb from a to b. flat: (axis, factor) squashes it along an axis."""
    a, b = np.asarray(a), np.asarray(b)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0.0, 1.0)
    q = p - (a + t[..., None] * ab)
    if flat:
        axis, factor = np.asarray(flat[0]), flat[1]
        along = q @ axis
        q = q + axis * (along * (1.0 / factor - 1.0))[..., None]
    return np.linalg.norm(q, axis=-1) - (ra + (rb - ra) * t)


def tube(p, line, radii, flat=None):
    """A limb through several points, the radius easing between them."""
    out = None
    for i in range(len(line) - 1):
        a, b = np.asarray(line[i]), np.asarray(line[i + 1])
        d = cone(p, a, b, radii[i], radii[i + 1], flat)
        out = d if out is None else np.minimum(out, d)
    return out


def _smooth_rows(rows, z):
    """Each column of rows (z first) read at z along a smooth monotone curve."""
    rows = np.asarray(rows, dtype=float)
    x = rows[:, 0]
    h = np.diff(x)
    out = []
    for c in range(1, rows.shape[1]):
        y = rows[:, c]
        s = np.diff(y) / h
        m = np.zeros_like(y)
        m[0], m[-1] = s[0], s[-1]
        for i in range(1, len(y) - 1):
            if s[i - 1] * s[i] > 0:
                w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
                m[i] = (w1 + w2) / (w1 / s[i - 1] + w2 / s[i])
        zc = np.clip(z, x[0], x[-1])
        i = np.clip(np.searchsorted(x, zc) - 1, 0, len(h) - 1)
        t = (zc - x[i]) / h[i]
        out.append((2 * t**3 - 3 * t**2 + 1) * y[i] + (t**3 - 2 * t**2 + t) * h[i] * m[i]
                   + (-2 * t**3 + 3 * t**2) * y[i + 1] + (t**3 - t**2) * h[i] * m[i + 1])
    return out


def trunk(p, rows, power=2.3, edge=0.012):
    """A torso, skirt or collar: rows of (height, half width, half depth, back)."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    rx, ry, back = _smooth_rows(rows, z)
    q = (np.abs(x / rx) ** power + np.abs((y - back) / ry) ** power) ** (1.0 / power)
    d = (q - 1.0) * np.minimum(rx, ry)
    return both(both(d, rows[0][0] - z, edge), z - rows[-1][0], edge)


def slab(p, c, half, r=0.004):
    q = np.abs(p - np.asarray(c)) - (np.asarray(half) - r)
    return np.linalg.norm(np.maximum(q, 0.0), axis=-1) + np.minimum(q.max(axis=-1), 0.0) - r


def mirrored(p):
    """Points folded onto the character's left, for parts that come in pairs."""
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    return q


# --- The figure --------------------------------------------------------------


TORSO = [  # height, half width, half depth, back
    (0.60, 0.188, 0.150, 0.006), (0.68, 0.182, 0.144, 0.005), (0.755, 0.176, 0.137, 0.004), (0.86, 0.167, 0.127, 0.004),
    (0.96, 0.154, 0.115, 0.002), (1.06, 0.146, 0.107, 0.000), (1.16, 0.152, 0.112, -0.004), (1.26, 0.160, 0.112, -0.002),
    (1.32, 0.146, 0.100, 0.002), (1.375, 0.100, 0.080, 0.006), (1.42, 0.066, 0.064, 0.008),
]
HEAD = np.array((0.0, 0.006, 1.568))


def hill(x, middle, width):
    return np.exp(-(((x - middle) / width) ** 2))


def front(p):
    return p[..., 1]


def locks(p, turns=9.0):
    """-1 to 1 over the head, in strands that swirl out from the crown."""
    x, y = p[..., 0] - 0.012, p[..., 1] - 0.040
    angle, out = np.arctan2(x, y), np.hypot(x, y)
    return 0.6 * np.sin(turns * angle + 42.0 * out) + 0.4 * np.sin((turns * 2 - 1) * angle + 1.3 - 26.0 * out + p[..., 2] * 30.0)


class Figure:
    """The solids of one look, on the adult figure."""

    def __init__(self, look):
        self.look = look
        self.soft = look.get("soft", False)
        self.top = TOPS[look["top"]]
        self.hem = self.top["hem"]
        rows = np.asarray(TORSO)
        if self.soft:
            z = rows[:, 0]
            rows = rows.copy()
            rows[:, 1] *= 1.0 + 0.05 * hill(z, 0.86, 0.10) - 0.10 * hill(z, 1.07, 0.07) - 0.05 * hill(z, 1.24, 0.09)
            rows[:, 2] *= 1.0 - 0.07 * hill(z, 1.07, 0.07)
        self.rows = [tuple(r) for r in rows]
        edge = [float(v) for v in _smooth_rows(rows, np.array(self.hem))]
        self.cut_rows = [(self.hem, *edge)] + [r for r in self.rows if r[0] > self.hem + 0.03]

    # Clothes above the waist.

    def sleeve(self, p):
        q = mirrored(p)
        grow = -0.004 if self.soft else 0.0
        line = [SHOULDER + ARM * (UPPER_ARM * t) for t in (0.0, 0.3, 0.7, 1.0)] \
            + [ELBOW + FORE * (FOREARM * t) for t in (0.25, 0.6, 0.84, 0.86, 0.97)]
        radii = [0.056, 0.057, 0.051, 0.049, 0.050, 0.046, 0.043, 0.048, 0.047]
        d = tube(q, line, [r + grow for r in radii])
        # A soft crease either side of the elbow.
        along = (q - ELBOW) @ ARM
        d = d + 0.0022 * np.sin(along * 125.0) * np.exp(-(along / 0.055) ** 2)
        end = (q - (ELBOW + FORE * (FOREARM * 0.98))) @ FORE
        return both(d, end, 0.006)

    def torso(self, p, full=False):
        d = trunk(p, self.rows if full else self.cut_rows)
        if self.soft:
            d = melt(d, ball(mirrored(p), (0.062, -0.078, 1.222), (0.056, 0.048, 0.056)), 0.050)
        return d

    def coat(self, p):
        # The slope from the neck to the shoulder.
        yoke = cone(mirrored(p), (0.030, 0.010, 1.392), (0.150, -0.002, 1.342), 0.036, 0.042)
        d = melt(melt(self.torso(p), yoke, 0.040), self.sleeve(p), 0.045)
        z = p[..., 2]
        if self.top.get("band"):
            # Gathered into a band, the cloth a little full above it.
            d = d + 0.006 * step(z, self.hem + 0.050, self.hem + 0.040) - 0.007 * hill(z, self.hem + 0.075, 0.028)
        else:
            d = d - 0.004 * step(z, self.hem + 0.045, self.hem + 0.035) + 0.003 * hill(z, 1.045, 0.014)
        if self.top.get("hood"):
            bag = ball(p, (0, 0.088, 1.372), (0.094, 0.050, 0.058))
            q = np.stack((p[..., 0], p[..., 1] - 0.010, p[..., 2] - 1.398 - p[..., 1] * 0.12), axis=-1)
            ring = np.hypot(np.hypot(q[..., 0], q[..., 1]) - 0.080, q[..., 2] * 0.85) - 0.024
            d = melt(d, melt(bag, ring, 0.030), 0.014)
        return d

    def on_coat(self, p, shape, out, edge=0.003):
        """The part of the coat's surface inside shape, out by that much."""
        return both(self.coat(p) - out, shape, edge)

    def collar(self, p):
        """Turned down round the neck, open at the throat."""
        rows = [(1.360, 0.100, 0.086, 0.004), (1.395, 0.086, 0.080, 0.006), (1.440, 0.080, 0.077, 0.010)]
        d = trunk(p, rows, 2.0, 0.008)
        d = carve(d, trunk(p, [(z - 0.02 + i * 0.02, rx - 0.014, ry - 0.014, b) for i, (z, rx, ry, b) in enumerate(rows)], 2.0, 0.004), 0.003)
        return carve(d, np.maximum(np.abs(p[..., 0]) - (p[..., 2] - 1.352) * 0.62, p[..., 1]), 0.006)

    def panel(self, p, out=0.007, widest=0.060):
        """The shirt in the opening of the coat."""
        low, x, z = self.top["opening"], np.abs(p[..., 0]), p[..., 2]
        wide = widest * np.clip((z - low) / (1.40 - low), 0.0, 1.0)
        return self.on_coat(p, np.maximum(np.maximum(x - wide, z - 1.424), p[..., 1]), out)

    def tie(self, p):
        x, z = np.abs(p[..., 0]), p[..., 2]
        wide = 0.013 + 0.010 * step(z, 1.34, 1.12)
        blade = np.maximum(np.maximum(x - wide, 1.095 - z), z - 1.365)
        knot = np.maximum(x - 0.017, np.abs(z - 1.375) - 0.016)
        return self.on_coat(p, np.maximum(np.minimum(blade, knot), p[..., 1]), 0.012)

    def pockets(self, p):
        q = mirrored(p)
        q[..., 2] = q[..., 2] - (q[..., 0] - 0.095) * 0.18
        return self.on_coat(p, slab(q, (0.095, -0.12, self.top["pockets"]), (0.042, 0.09, 0.021), 0.006), 0.012)

    def pouch(self, p):
        x, z = np.abs(p[..., 0]), p[..., 2]
        shape = np.maximum(np.maximum(x - 0.105 + (z - 0.93) * 0.45, np.abs(z - 0.985) - 0.058), p[..., 1])
        return self.on_coat(p, shape, 0.010, 0.005)

    def cords(self, p):
        q = mirrored(p)
        shape = np.maximum(np.maximum(np.abs(q[..., 0] - 0.030) - 0.0055, np.abs(p[..., 2] - 1.300) - 0.060), p[..., 1])
        return self.on_coat(p, shape, 0.009)

    def placket(self, p):
        high = self.top["opening"] + (0.12 if self.look.get("scarf") else 0.01)
        low = self.hem
        return self.on_coat(p, slab(p, (0.0, -0.12, (low + high) / 2), (0.017, 0.10, (high - low) / 2), 0.004), 0.008)

    def zip(self, p):
        low, high = self.hem + 0.01, self.top["opening"] + 0.005
        return self.on_coat(p, slab(p, (0.0, -0.12, (low + high) / 2), (0.0080, 0.10, (high - low) / 2), 0.003), 0.0075)

    def buttons(self, p):
        out = None
        high = self.top["opening"] - 0.02
        for t in range(4):
            z = high - t * min(0.11, (high - self.hem - 0.05) / 3.0)
            disc = np.maximum(np.hypot(p[..., 0], p[..., 2] - z) - 0.0115, p[..., 1])
            out = disc if out is None else np.minimum(out, disc)
        return self.on_coat(p, out, 0.014)

    def scarf(self, p):
        """Wrapped once and a half round the neck, one end down the front."""
        def loop(c, tilt, r, thick):
            q = p - np.asarray(c)
            ring = np.hypot(q[..., 0], q[..., 1] * 1.02) - r
            return np.hypot(ring, (q[..., 2] - q[..., 1] * tilt) * 0.80) - thick
        d = melt(loop((0, -0.004, 1.402), 0.30, 0.081, 0.026), loop((0, -0.010, 1.432), 0.12, 0.072, 0.022), 0.008)
        # The end lies on the coat, a little off centre, widening down.
        z, x = p[..., 2], p[..., 0]
        middle = 0.042 + (1.38 - z) * 0.05
        half = 0.030 + (1.38 - z) * 0.03
        tail = np.maximum(np.abs(x - middle) - half, np.maximum(1.13 - z, z - 1.40))
        return melt(d, self.on_coat(p, np.maximum(tail, p[..., 1]), 0.017, 0.008), 0.012)

    def _apron_base(self, p):
        return np.minimum(self.torso(p, full=True), self.coat(p) + 0.002)

    def apron(self, p):
        x, z = np.abs(p[..., 0]), p[..., 2]
        half = 0.088 + 0.050 * step(z, 1.02, 0.97)
        sheet = np.maximum(np.maximum(x - half, np.maximum(0.615 - z, z - 1.235)), p[..., 1] - 0.01)
        return both(self._apron_base(p) - 0.013, sheet, 0.004)

    def apron_strap(self, p):
        x, z = np.abs(p[..., 0]), p[..., 2]
        strap = np.maximum(np.maximum(np.maximum(np.abs(x - 0.078 + (z - 1.225) * 0.14) - 0.0095, 1.215 - z), z - 1.415), p[..., 1])
        return self.on_coat(p, strap, 0.010)

    def apron_tie(self, p):
        belt = np.maximum(np.abs(p[..., 2] - 0.995) - 0.011, np.abs(p[..., 0]) - 0.24)
        return both(self._apron_base(p) - 0.009, belt, 0.003)

    # Clothes below it.

    def _hidden(self, z):
        """Slimmer where the top covers it, so it can't come through."""
        return 0.030 * step(z, self.hem + 0.030, self.hem + 0.120)

    def _tucked(self, z):
        return 0.016 * step(z, self.hem - 0.060, self.hem - 0.005) + 0.034 * step(z, self.hem + 0.005, self.hem + 0.080)

    def trousers(self, p):
        q = mirrored(p)
        line = [HIP + (KNEE - HIP) * t for t in (0.0, 0.35, 0.75, 1.0)] + [KNEE + (ANKLE - KNEE) * t for t in (0.35, 0.8, 0.95)]
        leg = tube(q, line, [0.080, 0.074, 0.062, 0.058, 0.056, 0.050, 0.053])
        z = p[..., 2]
        if self.look.get("lower") == "shorts":
            leg = both(leg - 0.012 * step(z, 0.70, 0.52), 0.525 - z, 0.006)
        else:
            # Cloth gathers behind the knee and over the shoe.
            leg = leg + 0.0024 * np.sin((z + q[..., 1] * 0.5) * 120.0) * np.exp(-((z - 0.47) / 0.05) ** 2)
            leg = leg + 0.0030 * np.sin((z - q[..., 1] * 0.6) * 150.0) * step(z, 0.26, 0.15)
            leg = both(leg, 0.082 - z, 0.006)
        wide = 1.06 if self.soft else 1.0
        pelvis = trunk(p, [(0.815, 0.120, 0.090, 0.004), (0.88, 0.148 * wide, 0.106, 0.004), (0.98, 0.140, 0.100, 0.0)], 2.2, 0.03)
        return melt(leg, pelvis, 0.030) + self._hidden(z)

    def skirt(self, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        rows = [(0.415, 0.194, 0.128, 0.014), (0.55, 0.184, 0.124, 0.012), (0.70, 0.172, 0.120, 0.008),
                (0.86, 0.156, 0.114, 0.004), (0.99, 0.128, 0.094, 0.0)]
        folds = 0.006 * np.sin(np.arctan2(x, y) * 11.0) * step(z, 0.78, 0.45)
        d = trunk(p, rows, 2.1) + folds + self._tucked(z)
        # Hollow, so the hem hangs open round the legs.
        return carve(d, np.maximum(d + 0.011, z - 0.76), 0.003)

    def legs(self, p):
        q = mirrored(p)
        line = [HIP, HIP + (KNEE - HIP) * 0.6, KNEE, KNEE + (ANKLE - KNEE) * 0.3, KNEE + (ANKLE - KNEE) * 0.8, ANKLE]
        return both(tube(q, line, [0.066, 0.056, 0.047, 0.050, 0.036, 0.037]), p[..., 2] - 0.80, 0.01)

    def _foot(self, p):
        """Points in a foot's own frame, toes turned out a little."""
        q = mirrored(p) - np.array((ANKLE[0], ANKLE[1], 0.0))
        a = math.radians(7.0)
        c, s = math.cos(a), math.sin(a)
        return np.stack((q[..., 0] * c + q[..., 1] * s, -q[..., 0] * s + q[..., 1] * c, q[..., 2]), axis=-1)

    def shoes(self, p):
        q = self._foot(p)
        d = cone(q, (0, 0.030, 0.050), (0, -0.030, 0.056), 0.041, 0.044)
        d = melt(d, cone(q, (0.002, -0.080, 0.036), (0.004, -0.128, 0.032), 0.044, 0.036), 0.040)
        # Ankle high, or low enough to stay inside a trouser leg.
        high = 0.076 if self.look.get("lower", "trousers") == "trousers" else 0.115
        d = melt(d, cone(q, (0, 0.004, 0.065), (0, 0.004, high), 0.041, 0.041), 0.020)
        return both(d, 0.020 - q[..., 2], 0.004)

    def soles(self, p):
        q = self._foot(p)
        flat = q.copy()
        flat[..., 2] = 0.0
        d = cone(flat, (0, 0.030, 0), (0, -0.030, 0), 0.043, 0.042)
        d = melt(d, cone(flat, (0.002, -0.080, 0), (0.004, -0.128, 0), 0.049, 0.041), 0.05)
        return both(both(d, -q[..., 2], 0.004), q[..., 2] - 0.027, 0.003)

    # Head and hands.

    def head(self, p):
        slim = 0.92 if self.soft else 1.0
        d = ball(p, HEAD, (0.079, 0.096, 0.096))
        d = melt(d, ball(p, (0, -0.030, 1.508), (0.056 * slim, 0.060, 0.066)), 0.045)
        d = melt(d, ball(p, (0, -0.066, 1.463 + 0.004 * self.soft), (0.026 * slim * slim, 0.022, 0.018)), 0.030)
        d = melt(d, cone(p, (0, -0.086, 1.556), (0, -0.104 + 0.003 * self.soft, 1.527), 0.0075, 0.0125 * slim), 0.014)
        q = mirrored(p)
        d = melt(d, ball(q, (0.079, 0.010, 1.543), (0.011, 0.021, 0.030)), 0.008)
        # Sockets under the brow.
        return d + 0.004 * hill(q[..., 0], 0.031, 0.018) * hill(q[..., 2], 1.553, 0.014) * (p[..., 1] < 0)

    def skin(self, p):
        neck = 0.045 if self.soft else 0.050
        return melt(self.head(p), cone(p, (0, 0.014, 1.36), (0, 0.010, 1.50), neck, neck - 0.003), 0.020)

    def on_face(self, p, x, z, half_x, half_z, out, slant=0.0):
        q = mirrored(p) if x else p
        dx = q[..., 0] - x
        r = np.hypot(dx / half_x, (q[..., 2] - z - dx * slant) / half_z)
        return both(self.head(p) - out, np.maximum((r - 1.0) * min(half_x, half_z), p[..., 1]), 0.0015)

    def eyes(self, p):
        return self.on_face(p, 0.031, 1.552, 0.0085, 0.0115, 0.0025)

    def brows(self, p):
        return self.on_face(p, 0.032, 1.577, 0.0165, 0.0038 if self.soft else 0.0050, 0.0045, -0.15)

    def mouth(self, p):
        return self.on_face(p, 0.0, 1.494, 0.0175 if self.soft else 0.0190, 0.0055 if self.soft else 0.0042, 0.0025)

    def freckles(self, p):
        dots = [self.on_face(p, x, z, 0.0042, 0.0042, 0.0016) for x, z in ((0.030, 1.522), (0.041, 1.530), (0.050, 1.520))]
        return np.minimum(np.minimum(dots[0], dots[1]), dots[2])

    def moustache(self, p):
        x = np.abs(p[..., 0])
        r = np.hypot(x / 0.029, (p[..., 2] - 1.5095 + x * 0.22) / 0.0085)
        return both(self.head(p) - 0.009, np.maximum((r - 1.0) * 0.0085, p[..., 1]), 0.003)

    def beard(self, p):
        x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
        # Up to the ears at the sides, clear of the mouth.
        shape = np.maximum(np.maximum(z - 1.502 - np.maximum(x - 0.026, 0.0) * 1.05, y - 0.014), 1.436 - z)
        d = both(self.head(p) - 0.011 - 0.0018 * np.sin(x * 260.0 + z * 90.0), shape, 0.006)
        d = carve(d, np.maximum((np.hypot(x / 0.021, (z - 1.4935) / 0.0075) - 1.0) * 0.0075, y + 0.05), 0.002)
        return np.minimum(d, self.moustache(p))

    def glasses(self, p):
        q = mirrored(p)
        ring = np.hypot(q[..., 0] - 0.0315, (q[..., 2] - 1.5505) * 1.08) - 0.0205
        d = np.hypot(ring, p[..., 1] + 0.0965) - 0.0036
        d = np.minimum(d, cone(p, (-0.012, -0.100, 1.554), (0.012, -0.100, 1.554), 0.0032, 0.0032))
        return np.minimum(d, cone(q, (0.052, -0.094, 1.555), (0.084, 0.004, 1.556), 0.0034, 0.0030))

    def hoops(self, p):
        q = mirrored(p) - np.array((0.084, 0.006, 1.498))
        return np.hypot(np.hypot(q[..., 1], q[..., 2]) - 0.0150, q[..., 0]) - 0.0036

    def stud(self, p):
        return ball(mirrored(p), (0.089, 0.004, 1.521), (0.0065, 0.0065, 0.0065))

    # Hair.

    def _hairline(self, d, p, brow=1.612, side=1.560, nape=1.488, ragged=0.004):
        """Off the face, round the ears and clear of the neck."""
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        edge = ragged * locks(p, 13.0)
        d = carve(d, np.maximum(y + 0.046, z - brow - edge), 0.008)
        d = carve(d, np.maximum(y - 0.026, z - side - edge), 0.008)
        return carve(d, z - nape - np.abs(x) * 0.12 - edge * 1.6, 0.008)

    def _cut_part(self, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        d = ball(p, HEAD + np.array((0, 0.010, 0.014)), (0.091, 0.106, 0.099)) + 0.0042 * locks(p) * step(z, 1.52, 1.60)
        d = self._hairline(d, p)
        # The front swept over from the parting, ends standing off it.
        d = melt(d, cone(p, (0.040, -0.066, 1.640), (-0.050, -0.078, 1.624), 0.021, 0.026), 0.018)
        d = melt(d, cone(p, (0.030, -0.030, 1.668), (-0.048, -0.034, 1.656), 0.020, 0.024), 0.022)
        d = melt(d, cone(p, (-0.030, -0.075, 1.632), (-0.076, -0.082, 1.606), 0.016, 0.007), 0.010)
        d = melt(d, cone(p, (0.010, 0.050, 1.668), (0.026, 0.074, 1.665), 0.018, 0.012), 0.016)
        d = melt(d, cone(p, (-0.030, 0.045, 1.664), (-0.040, 0.076, 1.655), 0.018, 0.012), 0.016)
        return d + 0.0085 * hill(x, 0.046 + (y + 0.05) * 0.10, 0.0070) * step(z, 1.61, 1.64) * step(y, 0.06, 0.02)

    def _cut_crop(self, p):
        """Clipped short at the sides, a little longer and brushed up on top."""
        z = p[..., 2]
        d = ball(p, HEAD + np.array((0, 0.007, 0.007)), (0.0850, 0.1010, 0.0970)) + 0.0014 * locks(p, 14.0)
        d = self._hairline(d, p, 1.607, 1.564, 1.494, 0.005)
        top = ball(p, HEAD + np.array((0, -0.002, 0.030)), (0.0740, 0.0960, 0.0860)) + 0.0055 * locks(p, 8.0) * step(z, 1.60, 1.63)
        top = carve(top, np.maximum(p[..., 1] + 0.050, z - 1.622 - 0.006 * locks(p, 13.0)), 0.006)
        return melt(d, both(top, 1.600 - z, 0.010), 0.008)

    def _cut_bald(self, p):
        """Hair left only round the sides and back."""
        d = ball(p, HEAD + np.array((0, 0.009, 0.0)), (0.0880, 0.1030, 0.0960)) + 0.0022 * locks(p, 14.0)
        d = both(d, p[..., 2] - 1.578 - 0.004 * locks(p, 13.0), 0.010)
        d = both(d, -0.012 - p[..., 1], 0.008)
        return self._hairline(d, p, 1.70, 1.556, 1.492, 0.003)

    def _cut_bun(self, p):
        d = ball(p, HEAD + np.array((0, 0.008, 0.010)), (0.0885, 0.1035, 0.0985))
        d = self._hairline(d, p, 1.617, 1.558, 1.500, 0.002) + 0.0024 * np.sin(p[..., 0] * 190.0) * step(p[..., 2], 1.56, 1.62)
        c = np.array((0.0, 0.078, 1.668))
        q = p - c
        knot = ball(p, c, (0.049, 0.045, 0.044)) + 0.0035 * np.sin(np.arctan2(q[..., 0], q[..., 2]) * 3.0 + np.linalg.norm(q, axis=-1) * 150.0)
        return melt(d, knot, 0.010)

    def _face_window(self, d, p, half, brow):
        """Opens hair that hangs past the ears, leaving a fringe."""
        x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
        edge = 0.004 * locks(p, 13.0)
        return carve(d, np.maximum(np.maximum(x - half + (1.60 - z) * 0.06, y + 0.026), z - brow - edge - x * 0.10), 0.010)

    def _cut_bob(self, p):
        z = p[..., 2]
        d = ball(p, HEAD + np.array((0, 0.012, 0.014)), (0.099, 0.111, 0.101))
        d = melt(d, trunk(p, [(1.462, 0.098, 0.088, 0.020), (1.52, 0.102, 0.098, 0.016), (1.60, 0.094, 0.098, 0.014)], 2.2, 0.014), 0.03)
        d = d + 0.0032 * locks(p, 11.0) + 0.0022 * np.sin(np.arctan2(p[..., 0], p[..., 1]) * 17.0) * step(z, 1.58, 1.48)
        return self._face_window(d, p, 0.075, 1.611)

    def _cut_long(self, p):
        z = p[..., 2]
        d = ball(p, HEAD + np.array((0, 0.012, 0.013)), (0.097, 0.110, 0.101))
        back = [(1.255, 0.066, 0.022, 0.128), (1.33, 0.086, 0.030, 0.118), (1.42, 0.094, 0.052, 0.075), (1.52, 0.099, 0.090, 0.024), (1.60, 0.092, 0.096, 0.014)]
        d = melt(d, trunk(p, back, 2.2, 0.014), 0.03)
        # One lock forward over each shoulder.
        d = melt(d, tube(mirrored(p), [(0.082, -0.012, 1.55), (0.090, -0.040, 1.45), (0.088, -0.092, 1.36), (0.084, -0.108, 1.305)],
                         [0.020, 0.023, 0.023, 0.017]), 0.022)
        d = d + 0.0030 * locks(p, 11.0) * step(z, 1.50, 1.56) + 0.0030 * np.sin(p[..., 0] * 230.0 + z * 18.0) * step(z, 1.56, 1.48)
        return self._face_window(d, p, 0.072, 1.614)

    def _cut_curls(self, p):
        d = ball(p, HEAD + np.array((0, 0.012, 0.016)), (0.090, 0.104, 0.099))
        d = self._hairline(d, p, 1.612, 1.560, 1.490, 0.0)
        for i in range(64):
            up = 1.0 - 1.35 * (i + 0.5) / 64
            turn = i * 2.39996
            flat = math.sqrt(max(0.0, 1.0 - up * up))
            c = HEAD + np.array((0.0, 0.012, 0.016)) + np.array((0.094 * flat * math.sin(turn), 0.107 * flat * math.cos(turn), 0.103 * up))
            bare = (c[1] < -0.045 and c[2] < 1.618) or (c[1] < 0.022 and c[2] < 1.560) or c[2] < 1.495
            if not bare:
                r = 0.0215 + 0.0045 * math.sin(i * 1.7)
                d = melt(d, np.linalg.norm(p - c, axis=-1) - r, 0.0045)
        return d

    def _cut_tuft(self, p):
        d = ball(p, HEAD + np.array((0, 0.008, 0.009)), (0.0875, 0.1030, 0.0980)) + 0.0034 * locks(p)
        d = self._hairline(d, p, 1.610, 1.560, 1.490)
        for a, b, r in (((0.0, -0.055, 1.650), (0.030, -0.092, 1.695), 0.024), ((-0.025, -0.045, 1.655), (-0.030, -0.080, 1.700), 0.022),
                        ((0.030, -0.040, 1.652), (0.062, -0.060, 1.688), 0.020), ((0.0, 0.0, 1.662), (0.010, -0.018, 1.708), 0.024),
                        ((0.010, 0.050, 1.655), (0.022, 0.086, 1.686), 0.020)):
            d = melt(d, cone(p, a, b, r, 0.005), 0.012)
        return d

    def bare_hair(self, p):
        return getattr(self, "_cut_" + self.look["cut"])(p)

    def hair(self, p):
        d = self.bare_hair(p)
        if self.look.get("cap"):
            d = both(d, p[..., 2] - self._brim(p) - 0.008, 0.004)
        return d

    def _brim(self, p):
        """The height of a cap's lower edge, a little lower at the back."""
        return 1.606 - p[..., 1] * 0.10

    def _dome(self, p):
        return ball(p, HEAD + np.array((0, 0.009, 0.020)), (0.0935, 0.1080, 0.0880))

    def cap(self, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        d = both(self._dome(p), self._brim(p) - z, 0.004)
        # A short peak, curved down at its sides.
        q = np.stack((x, y, z - (y + 0.09) * 0.10 + 2.2 * x ** 2), axis=-1)
        peak = both(ball(q, (0, -0.092, 1.6165), (0.066, 0.060, 0.0080)), y + 0.060, 0.004)
        return melt(d, peak, 0.005)

    def cap_band(self, p):
        return both(self._dome(p) - 0.0030, np.abs(p[..., 2] - self._brim(p) - 0.0135) - 0.0065, 0.002)

    def band(self, p):
        y, z = p[..., 1], p[..., 2]
        strip = np.maximum(np.abs(y + 0.040 - (z - 1.60) * 0.25) - 0.0125, 1.545 - z)
        return both(self.bare_hair(p) - 0.006, strip, 0.003)

    def hands(self, p):
        q = mirrored(p)
        side = np.array((0.0, -1.0, 0.0))
        side = side - FORE * (side @ FORE)
        side = side / np.linalg.norm(side)
        palm_out = np.cross(FORE, side)  # The back of the hand.
        if palm_out[0] < 0:
            palm_out = -palm_out

        def at(along, across, out=0.0):
            return WRIST + FORE * along + side * across + palm_out * out
        d = cone(q, at(-0.03, 0), at(0.025, 0), 0.024, 0.027, (palm_out, 0.78))
        d = melt(d, cone(q, at(0.03, 0.016), at(0.070, 0.018), 0.022, 0.018, (palm_out, 0.62)), 0.018)
        d = melt(d, cone(q, at(0.03, -0.014), at(0.066, -0.018), 0.022, 0.018, (palm_out, 0.62)), 0.018)
        for across, reach in ((0.028, 0.062), (0.0095, 0.070), (-0.009, 0.066), (-0.026, 0.052)):
            knuckle, middle, tip = at(0.075, across), at(0.075 + reach * 0.55, across, -0.006), at(0.075 + reach, across * 0.94, -0.020)
            finger = np.minimum(cone(q, knuckle, middle, 0.0098, 0.0092), cone(q, middle, tip, 0.0092, 0.0080))
            d = melt(d, finger, 0.006)
        thumb = np.minimum(cone(q, at(0.018, 0.024), at(0.052, 0.046, -0.010), 0.0135, 0.0110),
                           cone(q, at(0.052, 0.046, -0.010), at(0.082, 0.050, -0.018), 0.0110, 0.0088))
        return melt(d, thumb, 0.012)

    # Weights that depend on the clothes.

    def coat_weights(self, p):
        x, z = p[..., 0], p[..., 2]
        q = mirrored(p)
        along = (q - SHOULDER) @ ARM
        nearer = step(self.torso(p, full=True) - self.sleeve(p), -0.030, 0.034)
        arm = nearer * step(along, -0.030, 0.085)
        fore = step((q - ELBOW) @ ARM, -0.040, 0.040)
        rest = 1.0 - arm
        clavicle = 0.65 * step(q[..., 0], 0.07, 0.15) * step(z, 1.24, 1.33) * rest
        rest = rest - clavicle
        thigh = 0.80 * step(z, 0.93, 0.77) * rest
        rest = rest - thigh
        s, c, u = step(z, 0.93, 1.07), step(z, 1.11, 1.24), step(z, 1.21, 1.33)
        w = {"hips": rest * (1 - s), "spine": rest * s * (1 - c), "chest": rest * s * c * (1 - u), "upper_chest": rest * s * c * u}
        sided(w, "upper_arm", arm * (1 - fore), x)
        sided(w, "forearm", arm * fore, x)
        sided(w, "clavicle", clavicle, x)
        sided(w, "thigh", thigh, x, 0.085)
        return w

    def scarf_weights(self, p):
        w = self.coat_weights(p)
        up = step(p[..., 2], 1.36, 1.43)
        w = {bone: amount * (1 - up) for bone, amount in w.items()}
        w["upper_chest"] = w["upper_chest"] + up * 0.55
        w["neck"] = up * 0.45
        return w

    def hair_weights(self, p):
        """Long hair rests on the back and shoulders; the rest is the head's."""
        down = 0.85 * step(p[..., 2], 1.47, 1.36) if self.look["cut"] == "long" else np.zeros(p.shape[:-1])
        return {"head": 1.0 - down, "upper_chest": down}

    # What this look is made of.

    def parts(self):
        """(token, solid, weights, box low, box high, cell size, triangles).
        The coat comes first."""
        look, top = self.look, self.top
        face = look.get("face", [])
        skin = f"skin-{look['skin']}"
        lips = f"skin-{min(look['skin'] + 1, 5)}" if look["skin"] < 5 else "bark"
        trim = look.get("trim", look["coat"])
        coat, brass = look["coat"], "hero-scarf"
        body = self.coat_weights
        out = [(coat, self.coat, body, (-0.62, -0.18, self.hem - 0.03), (0.62, 0.19, 1.46), 0.006, 3000 if look["top"] == "long" else 2400)]
        if top.get("collar") and not look.get("scarf"):
            own = look["shirt"] if look["top"] == "suit" else coat
            out.append((own, self.collar, body, (-0.12, -0.12, 1.34), (0.12, 0.12, 1.46), 0.0035, 320))
        if look.get("shirt") and not look.get("scarf"):
            out.append((look["shirt"], self.panel, body, (-0.08, -0.18, top["opening"] - 0.01), (0.08, 0.01, 1.44), 0.0035, 180))
        if look.get("tie"):
            out.append((look["tie"], self.tie, body, (-0.04, -0.18, 1.08), (0.04, 0.01, 1.40), 0.003, 120))
        if top.get("pockets"):
            z = top["pockets"]
            out.append((coat, self.pockets, body, (-0.17, -0.18, z - 0.045), (0.17, 0.02, z + 0.055), 0.003, 160))
        if top.get("pouch"):
            out.append((coat, self.pouch, body, (-0.15, -0.18, 0.91), (0.15, 0.02, 1.06), 0.0035, 160))
            out.append((look["shirt"], self.cords, body, (-0.05, -0.18, 1.23), (0.05, 0.01, 1.37), 0.0028, 80))
        if top.get("placket"):
            out.append((trim, self.placket, body, (-0.03, -0.18, self.hem - 0.01), (0.03, 0.01, 1.40), 0.0035, 200))
            out.append(("hair-black" if trim != "hair-black" else coat, self.buttons, body, (-0.02, -0.18, self.hem), (0.02, 0.01, 1.30), 0.0028, 110))
        if top.get("zip"):
            out.append(("hair-grey", self.zip, body, (-0.02, -0.18, self.hem - 0.01), (0.02, 0.01, 1.20), 0.0025, 60))
        if look.get("scarf"):
            out.append((look["scarf"], self.scarf, self.scarf_weights, (-0.14, -0.17, 1.10), (0.14, 0.14, 1.49), 0.004, 420))
        if look.get("apron"):
            out.append((look["apron"], self.apron, body, (-0.17, -0.20, 0.59), (0.17, 0.05, 1.26), 0.0045, 420))
            out.append((look["apron"], self.apron_strap, body, (-0.11, -0.18, 1.20), (0.11, 0.01, 1.43), 0.003, 200))
            out.append((look["apron"], self.apron_tie, body, (-0.23, -0.17, 0.97), (0.23, 0.17, 1.02), 0.0035, 320))

        lower = look.get("lower", "trousers")
        if lower == "skirt":
            out.append((look["trousers"], self.skirt, skirt_weights, (-0.23, -0.18, 0.39), (0.23, 0.19, 1.01), 0.005, 1500))
        else:
            out.append((look["trousers"], self.trousers, trouser_weights, (-0.20, -0.14, 0.06), (0.20, 0.14, 1.00), 0.006, 1200))
        if lower != "trousers":
            out.append((look["legs"], self.legs, trouser_weights, (-0.18, -0.10, 0.03), (0.18, 0.12, 0.83), 0.005, 420))
        out.append((look["shoes"], self.shoes, shoe_weights, (-0.20, -0.20, 0.0), (0.20, 0.12, 0.17), 0.004, 360))
        out.append((look.get("soles", look["shoes"]), self.soles, shoe_weights, (-0.20, -0.20, -0.02), (0.20, 0.12, 0.05), 0.003, 420))

        out.append((skin, self.skin, skin_weights, (-0.11, -0.14, 1.32), (0.11, 0.12, 1.69), 0.0035, 700))
        out.append((skin, self.hands, hand_weights, (-0.68, -0.14, 0.76), (0.68, 0.06, 1.03), 0.0032, 640))
        busy = {"curls": 1500, "long": 900, "bob": 700, "bun": 760}.get(look["cut"], 640)
        out.append((look["hair"], self.hair, self.hair_weights, (-0.14, -0.16, 1.23), (0.14, 0.18, 1.74), 0.0038, busy))
        out.append((look["hair"], self.brows, head_weights, (-0.07, -0.13, 1.56), (0.07, 0.0, 1.60), 0.0018, 60))
        out.append(("hair-black", self.eyes, head_weights, (-0.05, -0.12, 1.53), (0.05, 0.0, 1.575), 0.0018, 60))
        out.append((lips, self.mouth, head_weights, (-0.03, -0.13, 1.48), (0.03, 0.0, 1.51), 0.0015, 40))
        if look.get("cap"):
            out.append((coat, self.cap, head_weights, (-0.13, -0.20, 1.57), (0.13, 0.15, 1.71), 0.0035, 480))
            out.append((brass, self.cap_band, head_weights, (-0.12, -0.13, 1.59), (0.12, 0.15, 1.65), 0.003, 200))
        if look.get("band"):
            out.append((look["band"], self.band, head_weights, (-0.12, -0.14, 1.53), (0.12, 0.05, 1.71), 0.003, 220))
        extra = {
            "beard": (look["hair"], self.beard, (-0.10, -0.14, 1.42), (0.10, 0.04, 1.58), 0.0028, 420),
            "moustache": (look["hair"], self.moustache, (-0.05, -0.14, 1.48), (0.05, 0.0, 1.53), 0.002, 120),
            "glasses": ("hair-black", self.glasses, (-0.10, -0.11, 1.52), (0.10, 0.02, 1.58), 0.0022, 420),
            "freckles": (lips, self.freckles, (-0.07, -0.12, 1.51), (0.07, 0.0, 1.54), 0.0016, 90),
            "hoops": (brass, self.hoops, (-0.10, -0.02, 1.47), (0.10, 0.03, 1.525), 0.0022, 200),
            "stud": (brass, self.stud, (-0.10, -0.01, 1.51), (0.10, 0.02, 1.535), 0.002, 48),
        }
        for detail in face:
            token, solid, low, high, cell, triangles = extra[detail]
            out.append((token, solid, head_weights, low, high, cell, triangles))
        return out


# --- Weights -----------------------------------------------------------------


def sided(weights, bone, amount, x, width=0.02):
    left = step(x, -width, width)
    weights[bone + ".L"] = weights.get(bone + ".L", 0.0) + amount * left
    weights[bone + ".R"] = weights.get(bone + ".R", 0.0) + amount * (1.0 - left)


def skin_weights(p):
    up = step(p[..., 2] + p[..., 1] * 0.35, 1.435, 1.485)
    return {"neck": 1.0 - up, "head": up}


def head_weights(p):
    return {"head": np.ones(p.shape[:-1])}


def hand_weights(p):
    w = {}
    hand = step((mirrored(p) - WRIST) @ FORE, -0.02, 0.012)
    sided(w, "hand", hand, p[..., 0])
    sided(w, "forearm", 1.0 - hand, p[..., 0])
    return w


def trouser_weights(p):
    z, x = p[..., 2], p[..., 0]
    shin = step(z, 0.535, 0.425)
    hips = step(z + np.abs(x) * 0.25, 0.86, 0.955)
    w = {"hips": hips}
    sided(w, "shin", shin, x)
    sided(w, "thigh", (1.0 - shin) * (1.0 - hips), x, 0.022)
    return w


def skirt_weights(p):
    """Each side swings with its thigh, meeting in the middle, and gives a
    little to the shin at the hem."""
    x, z = p[..., 0], p[..., 2]
    hips = step(z, 0.72, 0.93)
    shin = 0.55 * step(z, 0.55, 0.43)
    w = {"hips": hips}
    sided(w, "thigh", (1.0 - hips) * (1.0 - shin), x, 0.095)
    sided(w, "shin", (1.0 - hips) * shin, x, 0.095)
    return w


def shoe_weights(p):
    w = {}
    toes = step(-p[..., 1], -BALL[1] - 0.02, -BALL[1] + 0.03)
    sided(w, "toes", toes, p[..., 0])
    sided(w, "foot", 1.0 - toes, p[..., 0])
    return w


# --- Meshes ------------------------------------------------------------------

def surface(solid, low, high, cell):
    """The solid's surface: (points, triangles)."""
    low, high = np.asarray(low), np.asarray(high)
    counts = np.ceil((high - low) / cell).astype(int) + 1
    axes = [low[i] + np.arange(counts[i]) * cell for i in range(3)]
    p = np.stack(np.meshgrid(*axes, indexing="ij"), axis=-1)
    d = np.clip(solid(p), -4 * cell, 4 * cell).astype(np.float32)
    grid = openvdb.FloatGrid(float(4 * cell))
    grid.copyFromArray(d)
    points, triangles, quads = grid.convertToPolygons(isovalue=0.0, adaptivity=0.0)
    points = points * cell + low
    faces = [tuple(int(i) for i in t) for t in triangles] + [tuple(int(i) for i in q) for q in quads]
    return points, faces


def thinned(points, faces, triangles):
    """The mesh collapsed to about that many triangles."""
    me = bpy.data.meshes.new("part")
    me.from_pydata([tuple(v) for v in points], [], faces)
    obj = bpy.data.objects.new("part", me)
    bpy.context.scene.collection.objects.link(obj)
    now = sum(len(f) - 2 for f in faces)
    if now > triangles:
        mod = obj.modifiers.new("thin", "DECIMATE")
        mod.ratio = triangles / now
        mod.use_symmetry = True
    out = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(obj)
    points = np.array([v.co for v in out.vertices])
    faces = [tuple(f.vertices) for f in out.polygons]
    bpy.data.meshes.remove(out)
    return points, faces


def outward(solid, points):
    """The surface's true direction at each point, from the solid itself."""
    e = 0.002
    n = np.stack([solid(points + d) - solid(points - d) for d in np.eye(3) * e], axis=-1)
    return n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)


def build_mesh(scene, name, rig, look, palette):
    points, faces, tokens, slots, normals, weights = [], [], [], [], [], []
    for token, solid, weigh, low, high, cell, triangles in Figure(look).parts():
        pts, fcs = thinned(*surface(solid, low, high, cell), triangles)
        nrm = outward(solid, pts)
        # Face the triangles the way the solid does.
        a, b, c = (pts[[f[i] for f in fcs]] for i in range(3))
        flip = np.einsum("ij,ij->i", np.cross(b - a, c - a), nrm[[f[0] for f in fcs]]) < 0
        if token not in tokens:
            tokens.append(token)
        first = len(points)
        w = weigh(pts)
        for i, point in enumerate(pts):
            points.append(point)
            normals.append(nrm[i])
            weights.append({bone: float(amount[i]) for bone, amount in w.items() if amount[i] > 0.004})
        for f, back in zip(fcs, flip):
            faces.append(tuple(first + i for i in (reversed(f) if back else f)))
            slots.append(tokens.index(token))

    me = bpy.data.meshes.new(name)
    moved = []
    for i, (point, w) in enumerate(zip(points, weights)):
        total = sum(w.values())
        for bone in w:
            w[bone] /= total
        moved.append(rigging.warp(Vector(point), w))
        # The build stretches the surface, so its direction there changes too.
        n = Vector(normals[i])
        across = n.orthogonal().normalized() * 0.002
        up = n.cross(across)
        here = moved[-1]
        n2 = (rigging.warp(Vector(point) + across, w) - here).cross(rigging.warp(Vector(point) + up, w) - here)
        normals[i] = tuple(n2.normalized() if n2.dot(n) > 0 else -n2.normalized())
    me.from_pydata(moved, [], faces)
    for token in tokens:
        me.materials.append(rigging.material(token, palette))
    me.polygons.foreach_set("material_index", slots)
    me.polygons.foreach_set("use_smooth", [True] * len(faces))
    me.validate()  # Thinning can leave a doubled face.
    me.normals_split_custom_set_from_vertices([tuple(n) for n in normals])
    me.update()
    obj = bpy.data.objects.new(name, me)
    scene.collection.objects.link(obj)
    for bone, *_ in rigging.bone_list():
        obj.vertex_groups.new(name=bone)
    for i, w in enumerate(weights):
        for bone, amount in w.items():
            obj.vertex_groups[bone].add([i], amount, "REPLACE")
    obj.parent = rig
    obj.modifiers.new("Armature", "ARMATURE").object = rig
    print(f"make_body: {name}, {sum(len(f) - 2 for f in faces)} triangles, {len(tokens)} materials")
    return obj


def main(argv):
    args = argv[argv.index("--") + 1:] if "--" in argv else []
    opts = dict(zip(args[::2], args[1::2]))
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    name = opts.get("--look", "hero")
    look = LOOKS[name]
    rigging.BODY = rigging.body_shape(look.get("body", "adult"), look.get("build", ()))
    rigging.BODY["head"] *= 1.05
    if look.get("soft"):
        rigging.BODY["shoulders_in"] += 0.014
    palette = rigging.read_palette(root)
    scene = rigging.prepare_scene()
    rig = rigging.build_rig(scene, name)
    body = build_mesh(scene, name, rig, look, palette)
    # The game plays the shared clips; the file only needs a player to put them in.
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions.new("rest")
    for pose in rig.pose.bones:
        pose.keyframe_insert("rotation_euler", frame=0)
        pose.keyframe_insert("rotation_euler", frame=2)
    rigging.export(rig, body, os.path.join(root, opts.get("--glb", f"assets/characters/{name}/{name}.glb")))
    if "--blend" in opts:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(root, opts["--blend"]), copy=True)


if __name__ == "__main__":
    main(sys.argv)
