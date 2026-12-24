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

LOOKS = {
    "hero": {
        "body": "adult", "skin": "skin-2", "lips": "skin-3", "hair": "hair-brown", "eyes": "hair-black",
        "coat": "hero-coat", "trim": "cloth-navy", "scarf": "hero-scarf",
        "trousers": "hero-trousers", "shoes": "cloth-charcoal", "soles": "hair-grey",
    },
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


COAT = [  # height, half width, half depth, back
    (0.755, 0.176, 0.137, 0.004), (0.86, 0.167, 0.127, 0.004), (0.96, 0.154, 0.115, 0.002),
    (1.06, 0.146, 0.107, 0.000), (1.16, 0.152, 0.112, -0.004), (1.26, 0.160, 0.112, -0.002),
    (1.32, 0.146, 0.100, 0.002), (1.375, 0.100, 0.080, 0.006), (1.42, 0.066, 0.064, 0.008),
]


def sleeve(p, grow=0.0):
    q = mirrored(p)
    line = [SHOULDER + ARM * (UPPER_ARM * t) for t in (0.0, 0.3, 0.7, 1.0)] \
        + [ELBOW + FORE * (FOREARM * t) for t in (0.25, 0.6, 0.84, 0.86, 0.97)]
    radii = [0.056, 0.057, 0.051, 0.049, 0.050, 0.046, 0.043, 0.048, 0.047]
    d = tube(q, line, [r + grow for r in radii])
    # A soft crease either side of the elbow.
    along = (q - ELBOW) @ ARM
    d = d + 0.0022 * np.sin(along * 125.0) * np.exp(-(along / 0.055) ** 2)
    end = (q - (ELBOW + FORE * (FOREARM * 0.98))) @ FORE
    return both(d, end, 0.006)


def torso(p):
    return trunk(p, COAT)


def coat(p):
    # The slope from the neck to the shoulder.
    yoke = cone(mirrored(p), (0.030, 0.010, 1.392), (0.150, -0.002, 1.342), 0.036, 0.042)
    body = melt(melt(torso(p), yoke, 0.040), sleeve(p), 0.045)
    # Turned-up hem, and a fold where the coat closes over the waist.
    z = p[..., 2]
    return body - 0.004 * step(z, 0.80, 0.79) + 0.003 * np.exp(-((z - 1.045) / 0.014) ** 2)


def collar(p):
    # Two leaves standing open at the front.
    d = trunk(p, [(1.365, 0.098, 0.082, 0.004), (1.40, 0.088, 0.082, 0.004), (1.445, 0.090, 0.084, 0.008)], 2.0, 0.008)
    return d


def pockets(p):
    q = mirrored(p)
    tilt = q.copy()
    tilt[..., 2] = q[..., 2] - (q[..., 0] - 0.095) * 0.18
    flap = slab(tilt, (0.095, -0.12, 0.925), (0.042, 0.09, 0.021), 0.006)
    return both(coat(p) - 0.012, flap)


def placket(p):
    strip = slab(p, (0.0, -0.12, 1.06), (0.017, 0.10, 0.30), 0.004)
    return both(coat(p) - 0.006, strip)


def buttons(p):
    out = None
    for z in (0.90, 1.01, 1.12, 1.23):
        q = p - np.array((0.0, 0.0, z))
        disc = np.maximum(np.hypot(q[..., 0], q[..., 2]) - 0.0115, p[..., 1])
        out = disc if out is None else np.minimum(out, disc)
    return both(coat(p) - 0.013, out, 0.003)


def scarf(p):
    """Wrapped once and a half round the neck, one end down the front."""
    def loop(c, tilt, r, thick):
        q = p - np.asarray(c)
        q = np.stack((q[..., 0], q[..., 1], q[..., 2] - q[..., 1] * tilt), axis=-1)
        ring = np.hypot(q[..., 0], q[..., 1] * 1.02) - r
        return np.hypot(ring, q[..., 2] * 0.80) - thick
    d = melt(loop((0, -0.004, 1.402), 0.30, 0.081, 0.026), loop((0, -0.010, 1.432), 0.12, 0.072, 0.022), 0.008)
    # The end lies on the coat, a little off centre, widening down.
    z, x = p[..., 2], p[..., 0]
    middle = 0.042 + (1.38 - z) * 0.05
    half = 0.030 + (1.38 - z) * 0.03
    tail = np.maximum(np.abs(x - middle) - half, np.maximum(1.13 - z, z - 1.40))
    tail = np.maximum(tail, p[..., 1])
    return melt(d, both(coat(p) - 0.017, tail, 0.008), 0.012)


HEAD = np.array((0.0, 0.006, 1.568))


def head(p):
    d = ball(p, HEAD, (0.079, 0.096, 0.096))
    d = melt(d, ball(p, (0, -0.030, 1.508), (0.056, 0.060, 0.066)), 0.045)
    d = melt(d, ball(p, (0, -0.066, 1.463), (0.026, 0.022, 0.018)), 0.030)
    d = melt(d, cone(p, (0, -0.086, 1.556), (0, -0.104, 1.527), 0.0075, 0.0125), 0.014)
    q = mirrored(p)
    d = melt(d, ball(q, (0.079, 0.010, 1.543), (0.011, 0.021, 0.030)), 0.008)
    # Sockets under the brow.
    return d + 0.004 * np.exp(-(((q[..., 0] - 0.031) / 0.018) ** 2 + ((q[..., 2] - 1.553) / 0.014) ** 2)) * (p[..., 1] < 0)


def skin(p):
    return melt(head(p), cone(p, (0, 0.014, 1.36), (0, 0.010, 1.50), 0.051, 0.047), 0.020)


def on_face(p, x, z, half_x, half_z, out, slant=0.0):
    q = mirrored(p) if x else p
    dx = q[..., 0] - x
    r = np.hypot(dx / half_x, (q[..., 2] - z - dx * slant) / half_z)
    return both(head(p) - out, np.maximum((r - 1.0) * min(half_x, half_z), p[..., 1]), 0.0015)


def eyes(p):
    return on_face(p, 0.031, 1.552, 0.0085, 0.0115, 0.0025)


def brows(p):
    return on_face(p, 0.032, 1.577, 0.0175, 0.0050, 0.0045, -0.15)


def mouth(p):
    return on_face(p, 0.0, 1.494, 0.0190, 0.0042, 0.0025)


def hair(p):
    """Short, parted on the left, with weight on top."""
    d = ball(p, HEAD + np.array((0, 0.010, 0.014)), (0.092, 0.107, 0.100))
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    # Off the face, round the ears, and clear of the neck.
    d = carve(d, np.maximum(y + 0.046, z - 1.612), 0.010)
    d = carve(d, np.maximum(y - 0.026, z - 1.560), 0.008)
    d = carve(d, z - 1.488 - np.abs(x) * 0.12, 0.010)
    # The front swept over from the parting.
    d = melt(d, cone(p, (0.040, -0.066, 1.640), (-0.050, -0.074, 1.622), 0.022, 0.026), 0.022)
    d = melt(d, cone(p, (0.030, -0.030, 1.668), (-0.045, -0.034, 1.655), 0.020, 0.024), 0.026)
    d = d + 0.0065 * np.exp(-((x - 0.046 - (y + 0.05) * 0.10) / 0.0065) ** 2) * step(z, 1.61, 1.64) * step(y, 0.06, 0.02)
    # Locks, following the sweep.
    return d + 0.0020 * np.sin((x * 0.55 + y * 0.9) * 210.0) * step(z, 1.56, 1.62)


def hands(p):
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


def trousers(p):
    q = mirrored(p)
    line = [HIP + (KNEE - HIP) * t for t in (0.0, 0.35, 0.75, 1.0)] + [KNEE + (ANKLE - KNEE) * t for t in (0.35, 0.8, 0.95)]
    leg = tube(q, line, [0.080, 0.074, 0.062, 0.058, 0.056, 0.050, 0.053])
    z = p[..., 2]
    # Cloth gathers behind the knee and over the shoe.
    leg = leg + 0.0024 * np.sin((z + q[..., 1] * 0.5) * 120.0) * np.exp(-((z - 0.47) / 0.05) ** 2)
    leg = leg + 0.0030 * np.sin((z - q[..., 1] * 0.6) * 150.0) * step(z, 0.26, 0.15)
    leg = both(leg, 0.082 - z, 0.006)
    pelvis = trunk(p, [(0.815, 0.120, 0.090, 0.004), (0.88, 0.148, 0.106, 0.004), (0.98, 0.140, 0.100, 0.0)], 2.2, 0.03)
    # Slimmer where the coat covers them, so they can't come through it.
    return melt(leg, pelvis, 0.030) + 0.030 * step(z, 0.785, 0.875)


def _foot(p):
    """Points in a foot's own frame, toes turned out a little."""
    q = mirrored(p) - np.array((ANKLE[0], ANKLE[1], 0.0))
    a = math.radians(7.0)
    c, s = math.cos(a), math.sin(a)
    return np.stack((q[..., 0] * c + q[..., 1] * s, -q[..., 0] * s + q[..., 1] * c, q[..., 2]), axis=-1)


def shoes(p):
    q = _foot(p)
    d = cone(q, (0, 0.030, 0.050), (0, -0.030, 0.056), 0.041, 0.044)
    d = melt(d, cone(q, (0.002, -0.080, 0.036), (0.004, -0.128, 0.032), 0.044, 0.036), 0.040)
    d = melt(d, cone(q, (0, 0.004, 0.07), (0, 0.004, 0.115), 0.042, 0.043), 0.020)
    return both(d, 0.020 - q[..., 2], 0.004)


def soles(p):
    q = _foot(p)
    flat = q.copy()
    flat[..., 2] = 0.0
    d = cone(flat, (0, 0.030, 0), (0, -0.030, 0), 0.043, 0.042)
    d = melt(d, cone(flat, (0.002, -0.080, 0), (0.004, -0.128, 0), 0.049, 0.041), 0.05)
    return both(both(d, -q[..., 2], 0.004), q[..., 2] - 0.027, 0.003)


# --- Weights -----------------------------------------------------------------


def sided(weights, bone, amount, x, width=0.02):
    left = step(x, -width, width)
    weights[bone + ".L"] = weights.get(bone + ".L", 0.0) + amount * left
    weights[bone + ".R"] = weights.get(bone + ".R", 0.0) + amount * (1.0 - left)


def coat_weights(p):
    x, z = p[..., 0], p[..., 2]
    q = mirrored(p)
    along = (q - SHOULDER) @ ARM
    nearer = step(torso(p) - sleeve(p), -0.030, 0.034)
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


def scarf_weights(p):
    w = coat_weights(p)
    up = step(p[..., 2], 1.36, 1.43)
    w = {bone: amount * (1 - up) for bone, amount in w.items()}
    w["upper_chest"] = w["upper_chest"] + up * 0.55
    w["neck"] = up * 0.45
    return w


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


def shoe_weights(p):
    w = {}
    toes = step(-p[..., 1], -BALL[1] - 0.02, -BALL[1] + 0.03)
    sided(w, "toes", toes, p[..., 0])
    sided(w, "foot", 1.0 - toes, p[..., 0])
    return w


# --- Meshes ------------------------------------------------------------------

## part: (solid, weights, box low, box high, cell size, triangles)
## The coat comes first: the game recolors surface 0 for each resident.
PARTS = [
    ("coat", coat, coat_weights, (-0.62, -0.18, 0.72), (0.62, 0.18, 1.46), 0.006, 2400),
    ("collar", collar, coat_weights, (-0.12, -0.12, 1.34), (0.12, 0.12, 1.47), 0.004, 120),
    ("coat", pockets, coat_weights, (-0.17, -0.18, 0.88), (0.17, 0.02, 0.98), 0.003, 160),
    ("trim", placket, coat_weights, (-0.03, -0.18, 0.74), (0.03, 0.01, 1.38), 0.0035, 120),
    ("scarf", scarf, scarf_weights, (-0.14, -0.17, 1.10), (0.14, 0.14, 1.49), 0.004, 420),
    ("skin", skin, skin_weights, (-0.11, -0.14, 1.32), (0.11, 0.12, 1.69), 0.0035, 700),
    ("skin", hands, hand_weights, (-0.68, -0.14, 0.76), (0.68, 0.06, 1.03), 0.0032, 640),
    ("hair", hair, head_weights, (-0.12, -0.13, 1.44), (0.12, 0.15, 1.72), 0.0035, 520),
    ("hair", brows, head_weights, (-0.07, -0.13, 1.56), (0.07, 0.0, 1.60), 0.0018, 60),
    ("eyes", eyes, head_weights, (-0.05, -0.12, 1.53), (0.05, 0.0, 1.575), 0.0018, 60),
    ("lips", mouth, head_weights, (-0.03, -0.13, 1.48), (0.03, 0.0, 1.51), 0.0015, 40),
    ("eyes", buttons, coat_weights, (-0.02, -0.18, 0.88), (0.02, 0.01, 1.25), 0.0028, 110),
    ("trousers", trousers, trouser_weights, (-0.20, -0.14, 0.06), (0.20, 0.14, 1.00), 0.006, 1200),
    ("shoes", shoes, shoe_weights, (-0.20, -0.20, 0.0), (0.20, 0.12, 0.17), 0.004, 360),
    ("soles", soles, shoe_weights, (-0.20, -0.20, -0.02), (0.20, 0.12, 0.05), 0.003, 420),
]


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
    for slot, solid, weigh, low, high, cell, triangles in PARTS:
        token = look.get(slot)
        if not token:
            continue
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
    for point, w in zip(points, weights):
        total = sum(w.values())
        for bone in w:
            w[bone] /= total
        moved.append(rigging.warp(Vector(point), w))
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
    rigging.BODY = rigging.body_shape(look["body"], look.get("build", ()))
    rigging.BODY["head"] *= 1.05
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
