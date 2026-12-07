"""Builds a low-poly character in Blender (body, rig, animations) and exports
it as glTF for Godot.

Headless, from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/art/make_character.py -- \
        [--look hero] [--blend art/characters/hero.blend] [--glb assets/characters/hero/hero.glb]

In a running Blender (Scripting tab, or MCP), exec this file and call
build_and_export(project_root, "hero"). It builds into its own scene,
"Character", and leaves other scenes alone.

Conventions:
- 1 unit = 1 m. The character stands on the origin facing -Y, which glTF turns
  into +Z, the Godot player's forward.
- Materials are named by palette token (assets/palette/pixel-rpg.gpl), so
  tools/art/kit_import.gd swaps in the shared toon materials on import.
- The bones follow Godot's humanoid profile one for one (hips, spine, chest,
  upper chest, neck, head; clavicle to hand; thigh to toes), so the
  animation library's clips play on the body without losing a joint
  (tools/art/library_import.gd, naming "rig").
- Every bone's local Z axis points forward, so X is the swing axis: a positive
  X rotation moves a bone's tip forward (a knee bends with negative X, an
  elbow with positive X, toes lift with positive X). Right-side poses are the
  left-side ones with Y and Z negated (see mirror()).
- Every action keys every bone, so switching animations in Godot leaves
  nothing behind from the previous one. Actions loop over their frame range.
"""

import math
import os
import sys

import bmesh
import bpy
from bpy_extras import anim_utils
from mathutils import Vector

FPS = 24
SCENE_NAME = "Character"

## A look is a body type and colors by palette token. One look per
## character; residents get their own. "scarf" is optional.
LOOKS = {
    "hero": {
        "body": "adult",
        "skin": "skin-2",
        "hair": "hair-brown",
        "eyes": "hair-black",
        "coat": "hero-coat",
        "scarf": "hero-scarf",
        "trousers": "hero-trousers",
        "shoes": "cloth-charcoal",
    },
    # A test look for the older adult body, until the first older resident
    # (Winston, the laundrette) is designed.
    "older": {
        "body": "older",
        "skin": "skin-3",
        "hair": "hair-grey",
        "eyes": "hair-black",
        "coat": "cloth-olive",
        "trousers": "cloth-charcoal",
        "shoes": "hair-black",
    },
    # Test looks for the teen and child bodies, until their residents are designed.
    "teen": {
        "body": "teen",
        "skin": "skin-5",
        "hair": "hair-black",
        "eyes": "hair-black",
        "coat": "cloth-burgundy",
        "trousers": "cloth-denim",
        "shoes": "cloth-cream",
    },
    "child": {
        "body": "child",
        "skin": "skin-1",
        "hair": "hair-auburn",
        "eyes": "hair-black",
        "coat": "cloth-mustard",
        "trousers": "cloth-navy",
        "shoes": "cloth-charcoal",
    },    # Test looks for the builds, and one build on another age.
    "thin": {"body": "adult", "build": ["thin"], "skin": "skin-4", "hair": "hair-black", "eyes": "hair-black",
             "coat": "cloth-charcoal", "trousers": "cloth-denim", "shoes": "hair-black"},
    "heavy": {"body": "adult", "build": ["heavy"], "skin": "skin-3", "hair": "hair-brown", "eyes": "hair-black",
              "coat": "cloth-cream", "trousers": "cloth-charcoal", "shoes": "hair-black"},
    "broad": {"body": "adult", "build": ["broad"], "skin": "skin-5", "hair": "hair-black", "eyes": "hair-black",
              "coat": "cloth-navy", "trousers": "cloth-denim", "shoes": "cloth-charcoal"},
    "tall": {"body": "adult", "build": ["tall", "thin"], "skin": "skin-1", "hair": "hair-auburn", "eyes": "hair-black",
             "coat": "cloth-mustard", "trousers": "cloth-charcoal", "shoes": "hair-black"},
    "short": {"body": "adult", "build": ["short"], "skin": "skin-4", "hair": "hair-brown", "eyes": "hair-black",
              "coat": "cloth-burgundy", "trousers": "cloth-navy", "shoes": "hair-black"},
    "older-heavy": {"body": "older", "build": ["heavy"], "skin": "skin-2", "hair": "hair-grey", "eyes": "hair-black",
                    "coat": "cloth-navy", "trousers": "cloth-charcoal", "shoes": "hair-black"},
}

## Body types, as changes to the adult figure that JOINTS describes. The mesh
## is built on the adult figure, then every vertex is moved by its bone
## weights and every joint by its limb, so the garments fit every body and
## the rig matches the mesh. Carriage (an older person's stoop) is not here:
## animation would override it, so it's a layer at runtime
## (scripts/characters/posture.gd).
##   legs          length of the legs (below the hips)
##   torso         length of the torso, hips to neck, and of the arms with it
##   head          size of the head and neck, every way
##   width         every width and depth below the neck
##   shoulders_in  arms and shoulders move this far toward the middle (m)
##   girth         width of the torso (hips to chest)
##   belly         the front of the waist moves this far forward (m)
##   back          the upper back rounds out this far (m)
BODIES = {
    "adult": {"legs": 1.0, "torso": 1.0, "head": 1.0, "width": 1.0,
              "shoulders_in": 0.0, "girth": 1.0, "belly": 0.0, "back": 0.0},
    # 1.62 m: a little shorter, narrower at the shoulders, fuller at the waist.
    "older": {"legs": 0.97, "torso": 0.97, "head": 1.0, "width": 1.0,
              "shoulders_in": 0.012, "girth": 1.07, "belly": 0.03, "back": 0.022},
    # 1.61 m, about 16: long legs, slim, narrow at the shoulders.
    "teen": {"legs": 0.98, "torso": 0.95, "head": 0.97, "width": 0.88,
             "shoulders_in": 0.005, "girth": 0.96, "belly": 0.0, "back": 0.0},
    # 1.32 m, about 9: shorter legs and a big head for the body, slim.
    "child": {"legs": 0.74, "torso": 0.82, "head": 0.92, "width": 0.78,
              "shoulders_in": 0.0, "girth": 1.0, "belly": 0.0, "back": 0.0},
}

## Builds, which combine with any body type ("build" in a look, a list):
## scales multiply the body type's, distances add to it.
##   depth   front-to-back depth of the torso
##   limbs   thickness of arms and legs
## A heavy build also wants its arms carried out from the body at runtime
## (CharacterModel.arms_out), or the animations put the arms through it.
BUILDS = {
    "thin": {"girth": 0.86, "depth": 0.86, "limbs": 0.8},
    "heavy": {"girth": 1.34, "depth": 1.3, "limbs": 1.3, "belly": 0.07, "shoulders_in": -0.02},
    "broad": {"girth": 1.08, "depth": 1.06, "limbs": 1.14, "shoulders_in": -0.022},
    "tall": {"legs": 1.06, "torso": 1.04},
    "short": {"legs": 0.93, "torso": 0.95},
}
SCALES = ("legs", "torso", "head", "width", "girth", "depth", "limbs")


def body_shape(body_type, builds=()):
    """A body type with builds applied."""
    shape = {key: 1.0 for key in SCALES}
    shape.update(BODIES[body_type])
    for build in builds:
        for key, value in BUILDS[build].items():
            if key in SCALES:
                shape[key] *= value
            else:
                shape[key] = shape.get(key, 0.0) + value
    return shape


BODY = body_shape("adult")

## Joints of a 1.66 m figure (top of the hair), facing -Y. Right side mirrors.
JOINTS = {
    "pelvis": (0.0, 0.0, 0.90),
    "waist": (0.0, 0.0, 1.03),
    "chest": (0.0, 0.0, 1.19),
    "upper_chest": (0.0, 0.0, 1.28),
    "neck": (0.0, 0.005, 1.37),
    "skull": (0.0, 0.0, 1.45),
    "crown": (0.0, 0.0, 1.66),
    "sternum.L": (0.03, -0.07, 1.33),
    "shoulder.L": (0.192, -0.03, 1.33),
    "elbow.L": (0.222, -0.01, 1.07),
    "wrist.L": (0.234, -0.035, 0.83),
    "fingers.L": (0.24, -0.045, 0.735),
    "hip.L": (0.1, 0.0, 0.88),
    "knee.L": (0.106, -0.01, 0.48),
    "ankle.L": (0.11, 0.02, 0.085),
    "ball.L": (0.113, -0.075, 0.03),
    "toe.L": (0.115, -0.13, 0.025),
}

SIDES = ("L", "R")


def ref_joint(name):
    """A joint of the adult figure."""
    if name.endswith(".R"):
        x, y, z = JOINTS[name[:-2] + ".L"]
        return Vector((-x, y, z))
    return Vector(JOINTS[name])


ARM_BONES = ("clavicle", "upper_arm", "forearm", "hand")
TORSO_BONES = ("hips", "spine", "chest", "upper_chest")
## Which part of the body each bone scales with. The arms hang from the
## shoulders and scale with the torso.
REGIONS = {
    "hips": "torso", "spine": "torso", "chest": "torso", "upper_chest": "torso",
    "clavicle": "torso", "upper_arm": "torso", "forearm": "torso", "hand": "torso",
    "neck": "head", "head": "head",
    "thigh": "legs", "shin": "legs", "foot": "legs", "toes": "legs",
}
JOINT_REGIONS = {
    "skull": "head", "crown": "head",
    "hip": "legs", "knee": "legs", "ankle": "legs", "ball": "legs", "toe": "legs",
}
ARM_JOINTS = ("shoulder", "elbow", "wrist", "fingers")


def joint(name):
    """A joint of the current body type."""
    base = name.split(".")[0]
    if base in ARM_JOINTS:
        return warp(ref_joint(name), {"upper_arm.L": 1.0})
    return warp(ref_joint(name), {JOINT_REGIONS.get(base, "torso"): 1.0})


def bump(x, a, peak, b):
    """0 outside a..b, rising to 1 at peak."""
    return ramp(x, a, peak) if x < peak else 1.0 - ramp(x, peak, b)


def _torso_z(z):
    """Height on the current body of a height on the adult's torso."""
    hips = JOINTS["pelvis"][2]
    return z * BODY["torso"] + hips * (BODY["legs"] - BODY["torso"])


def _region_shift(region, co):
    """How far a point of the adult figure moves when its region scales.
    Written so the adult moves by exactly zero."""
    w = BODY["width"]
    if region == "legs":
        return Vector((co.x * w - co.x, co.y * w - co.y, co.z * BODY["legs"] - co.z))
    if region == "torso":
        return Vector((co.x * w - co.x, co.y * w - co.y, _torso_z(co.z) - co.z))
    # The head scales about the base of the neck, which moves with the torso.
    neck = ref_joint("neck")
    moved = Vector((neck.x * w, neck.y * w, _torso_z(neck.z)))
    return co * BODY["head"] + (moved - neck * BODY["head"]) - co


def warp(co, weights):
    """Where a point of the adult figure lands on the current body type.
    weights: its bone weights; a joint passes a region name or its limb."""
    regions = {"legs": 0.0, "torso": 0.0, "head": 0.0}
    for key, amount in weights.items():
        regions[REGIONS.get(key.split(".")[0], key)] += amount
    total = sum(regions.values())
    p = Vector(co)
    for region, amount in regions.items():
        if amount > 0.0:
            p += _region_shift(region, Vector(co)) * (amount / total)
    side = 1.0 if co.x >= 0.0 else -1.0
    arm = sum(w for bone, w in weights.items() if bone.split(".")[0] in ARM_BONES)
    torso = sum(weights.get(bone, 0.0) for bone in TORSO_BONES)
    p.x -= side * BODY["shoulders_in"] * min(arm, 1.0)
    if BODY["limbs"] != 1.0:
        for bone, amount in weights.items():
            if bone in LIMB_SEGMENTS:
                a, b = LIMB_SEGMENTS[bone]
                t = min(1.0, max(0.0, (co - a).dot(b - a) / (b - a).length_squared))
                p += (co - a.lerp(b, t)) * ((BODY["limbs"] - 1.0) * amount)
    if torso > 0.0:
        p.x *= 1.0 + (BODY["girth"] - 1.0) * torso
        p.y *= 1.0 + (BODY["depth"] - 1.0) * torso
        if co.y < 0.0:
            p.y -= BODY["belly"] * torso * bump(co.z, 0.82, 1.0, 1.2) * ramp(-co.y, 0.0, 0.09)
        else:
            p.y += BODY["back"] * torso * bump(co.z, 1.1, 1.27, 1.42) * ramp(co.y, 0.0, 0.08)
    return p


def bone_list():
    """(name, head joint, tail joint, parent, connected)."""
    bones = [
        ("root", None, None, None, False),
        ("hips", "pelvis", "waist", "root", False),
        ("spine", "waist", "chest", "hips", True),
        ("chest", "chest", "upper_chest", "spine", True),
        ("upper_chest", "upper_chest", "neck", "chest", True),
        ("neck", "neck", "skull", "upper_chest", True),
        ("head", "skull", "crown", "neck", True),
    ]
    for s in SIDES:
        bones += [
            (f"clavicle.{s}", f"sternum.{s}", f"shoulder.{s}", "upper_chest", False),
            (f"upper_arm.{s}", f"shoulder.{s}", f"elbow.{s}", f"clavicle.{s}", True),
            (f"forearm.{s}", f"elbow.{s}", f"wrist.{s}", f"upper_arm.{s}", True),
            (f"hand.{s}", f"wrist.{s}", f"fingers.{s}", f"forearm.{s}", True),
            (f"thigh.{s}", f"hip.{s}", f"knee.{s}", "hips", False),
            (f"shin.{s}", f"knee.{s}", f"ankle.{s}", f"thigh.{s}", True),
            (f"foot.{s}", f"ankle.{s}", f"ball.{s}", f"shin.{s}", True),
            (f"toes.{s}", f"ball.{s}", f"toe.{s}", f"foot.{s}", True),
        ]
    return bones


## Arm and leg bones as segments of the adult figure, for limb thickness.
LIMB_SEGMENTS = {
    bone: (ref_joint(head), ref_joint(tail))
    for bone, head, tail, _parent, _connected in bone_list()
    if bone.split(".")[0] in ("upper_arm", "forearm", "hand", "thigh", "shin")
}


# --- Palette and materials -------------------------------------------------


def read_palette(root):
    colors = {}
    with open(os.path.join(root, "assets/palette/pixel-rpg.gpl")) as f:
        for line in f:
            parts = line.rstrip("\n").split("\t")
            rgb = parts[0].split()
            if len(parts) == 2 and len(rgb) == 3 and rgb[0].isdigit():
                colors[parts[1].strip()] = tuple(int(c) for c in rgb)
    return colors


def srgb_to_linear(c):
    c /= 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material(token, palette):
    """A plain material named by token, colored for the viewport and glTF.
    Godot replaces it with the toon material of the same name."""
    mat = bpy.data.materials.get(token) or bpy.data.materials.new(token)
    rgb = [srgb_to_linear(c) for c in palette[token]]
    mat.diffuse_color = (*rgb, 1.0)
    if mat.node_tree is None:
        mat.use_nodes = True
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
        bsdf.inputs["Roughness"].default_value = 1.0
    return mat


# --- Mesh ------------------------------------------------------------------


def ramp(x, a, b):
    return min(1.0, max(0.0, (x - a) / (b - a)))


def frame_for(direction):
    """Section axes for a limb: v faces forward (or up, for a foot), u to the side."""
    d = direction.normalized()
    ref = Vector((0, -1, 0))
    if abs(d.dot(ref)) > 0.9:
        ref = Vector((0, 0, 1))
    v = (ref - d * ref.dot(d)).normalized()
    u = d.cross(v).normalized()
    return u, v


class BodyBuilder:
    """Collects lofted parts into one bmesh with materials and bone weights."""

    def __init__(self, bone_names):
        self.bm = bmesh.new()
        self.deform = self.bm.verts.layers.deform.verify()
        self.groups = {name: i for i, name in enumerate(bone_names)}
        self.tokens = []

    def mat_index(self, token):
        if token not in self.tokens:
            self.tokens.append(token)
        return self.tokens.index(token)

    def _weigh(self, verts, weights):
        for v in verts:
            w = weights(v.co) if callable(weights) else weights
            total = sum(w.values())
            for bone, amount in w.items():
                if amount > 0.0:
                    v[self.deform][self.groups[bone]] = amount / total

    def loft(self, sections, n, token, weights, caps=(True, True), smooth=True):
        """sections: (center, u, v, ru, rv) rings, joined in order.
        The front (+v) lands on a face, not an edge, when n is 6, 8 or 10."""
        phase = math.pi / n if n % 4 == 0 else 0.0
        rings = []
        for center, u, v, ru, rv in sections:
            ring = []
            for i in range(n):
                a = phase + 2.0 * math.pi * i / n
                ring.append(self.bm.verts.new(center + u * (math.cos(a) * ru) + v * (math.sin(a) * rv)))
            rings.append(ring)
        faces = []
        for r0, r1 in zip(rings, rings[1:]):
            for i in range(n):
                j = (i + 1) % n
                faces.append(self.bm.faces.new((r0[i], r0[j], r1[j], r1[i])))
        if caps[0]:
            faces.append(self.bm.faces.new(list(reversed(rings[0]))))
        if caps[1]:
            faces.append(self.bm.faces.new(rings[-1]))
        mi = self.mat_index(token)
        for f in faces:
            f.material_index = mi
            f.smooth = smooth
        verts = [v for r in rings for v in r]
        self._weigh(verts, weights)
        return verts, faces

    def limb(self, a, b, radii, n, token, weights, caps=(True, True)):
        """A tapered tube from a to b; radii: (t, side radius, front radius)."""
        u, v = frame_for(b - a)
        sections = [(a.lerp(b, t), u, v, ru, rv) for t, ru, rv in radii]
        return self.loft(sections, n, token, weights, caps)

    def ellipsoid(self, center, rx, ry, rz, lats, n, token, weights):
        u, v = Vector((1, 0, 0)), Vector((0, -1, 0))
        sections = []
        for lat in lats:
            t = math.radians(lat)
            sections.append((center + Vector((0, 0, rz * math.sin(t))), u, v, rx * math.cos(t), ry * math.cos(t)))
        return self.loft(sections, n, token, weights)

    def box(self, center, size, token, weights):
        mat = bmesh.ops.create_cube(self.bm, size=1.0)
        verts = mat["verts"]
        for v in verts:
            v.co = center + Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        mi = self.mat_index(token)
        for f in {f for v in verts for f in v.link_faces}:
            f.material_index = mi
        self._weigh(verts, weights)
        return verts


def build_body(look, palette, bone_names):
    b = BodyBuilder(bone_names)
    X, F, UP = Vector((1, 0, 0)), Vector((0, -1, 0)), Vector((0, 0, 1))

    # Coat: one loft from hem to collar, weighted up the spine. The hem follows
    # the thighs a little, and the shoulders follow the clavicles.
    def coat_weights(co):
        s = ramp(co.z, 0.94, 1.06)
        c = ramp(co.z, 1.12, 1.24)
        u = ramp(co.z, 1.22, 1.32)
        w = {"hips": 1.0 - s, "spine": s * (1.0 - c), "chest": s * c * (1.0 - u), "upper_chest": s * c * u}
        side = "L" if co.x > 0 else "R"
        k = 0.6 * ramp(abs(co.x), 0.12, 0.19) * ramp(co.z, 1.25, 1.32)
        if k > 0.0:
            w["chest"] *= 1.0 - k
            w["upper_chest"] *= 1.0 - k
            w[f"clavicle.{side}"] = k
        k = 0.45 * ramp(0.86 - co.z, 0.0, 0.10) * ramp(abs(co.x), 0.0, 0.10)
        if k > 0.0:
            w["hips"] *= 1.0 - k
            w[f"thigh.{side}"] = k
        return w

    coat = [  # z, half width, half depth, forward offset
        (0.74, 0.192, 0.138, 0.005),
        (0.86, 0.186, 0.128, 0.0),
        (1.00, 0.176, 0.120, 0.0),
        (1.16, 0.192, 0.130, 0.008),
        (1.28, 0.206, 0.118, 0.004),
        (1.345, 0.184, 0.100, 0.0),
        (1.385, 0.084, 0.072, -0.005),
    ]
    b.loft([(Vector((0, -fwd, z)), X, F, rx, ry) for z, rx, ry, fwd in coat], 10, look["coat"], coat_weights)

    # Head, neck, hair and face.
    b.limb(Vector((0, 0.005, 1.34)), Vector((0, 0.0, 1.47)), [(0, 0.054, 0.055), (1, 0.05, 0.052)], 8, look["skin"], {"neck": 1.0})
    head_c = Vector((0, -0.008, 1.545))
    b.ellipsoid(head_c, 0.088, 0.100, 0.118, (-75, -45, -15, 15, 45, 75), 8, look["skin"], {"head": 1.0})
    hair_verts, hair_faces = b.ellipsoid(head_c + Vector((0, 0.008, 0.008)), 0.097, 0.110, 0.124, (-80, -55, -30, -5, 20, 45, 70, 85), 10, look["hair"], {"head": 1.0})
    # Cut the hair shell along a plane from the forehead down to the nape.
    forehead, nape = Vector((0, -0.11, 1.585)), Vector((0, 0.12, 1.465))
    along = nape - forehead
    normal = Vector((0, -along.z, along.y)).normalized()
    if normal.z < 0:
        normal = -normal
    edges = list({e for f in hair_faces for e in f.edges})
    bmesh.ops.bisect_plane(b.bm, geom=hair_verts + edges + hair_faces, plane_co=forehead, plane_no=normal, clear_inner=True)
    for s in (1, -1):
        b.box(Vector((0.034 * s, -0.098, 1.548)), (0.016, 0.01, 0.022), look["eyes"], {"head": 1.0})
    b.box(Vector((0, -0.105, 1.515)), (0.018, 0.02, 0.03), look["skin"], {"head": 1.0})

    # Scarf: a band round the collar and one hanging end.
    if look.get("scarf"):
        b.loft([(Vector((0, 0.003, z)), X, F, rx, ry) for z, rx, ry in ((1.345, 0.088, 0.080), (1.43, 0.074, 0.068))],
               10, look["scarf"], {"neck": 0.4, "upper_chest": 0.6}, caps=(False, False))
        b.limb(Vector((0.045, -0.078, 1.37)), Vector((0.062, -0.118, 1.14)), [(0, 0.032, 0.012), (1, 0.03, 0.012)], 4, look["scarf"], {"upper_chest": 1.0})

    for s, sx in (("L", 1.0), ("R", -1.0)):
        shoulder, elbow, wrist, fingers = (ref_joint(f"{n}.{s}") for n in ("shoulder", "elbow", "wrist", "fingers"))
        hip, knee, ankle, toe = (ref_joint(f"{n}.{s}") for n in ("hip", "knee", "ankle", "toe"))
        # Sleeves, starting inside the coat's shoulder.
        # A small first ring rounds the top into a shoulder.
        top = shoulder + Vector((-0.015 * sx, 0, 0.035))
        b.limb(top, elbow, [(0, 0.036, 0.042), (0.1, 0.068, 0.072), (0.5, 0.066, 0.069), (1, 0.060, 0.062)], 6, look["coat"], {f"upper_arm.{s}": 1.0})
        down = (wrist - elbow).normalized()
        b.limb(elbow - down * 0.03, wrist, [(0, 0.060, 0.062), (0.85, 0.053, 0.055), (0.9, 0.058, 0.060), (1, 0.056, 0.058)], 6, look["coat"], {f"forearm.{s}": 1.0})
        # Hands: flat side to the thigh.
        b.limb(wrist + down * 0.01, fingers, [(0, 0.025, 0.036), (0.5, 0.027, 0.042), (1, 0.021, 0.032)], 6, look["skin"], {f"hand.{s}": 1.0})
        # Trousers.
        b.limb(hip + UP * 0.03, knee, [(0, 0.081, 0.090), (0.5, 0.078, 0.083), (1, 0.067, 0.069)], 6, look["trousers"], {f"thigh.{s}": 1.0})
        b.limb(knee + UP * 0.03, ankle + UP * 0.02, [(0, 0.068, 0.070), (0.8, 0.059, 0.059), (1, 0.062, 0.064)], 6, look["trousers"], {f"shin.{s}": 1.0})
        # Shoes: sections from heel to toe, side by up.
        shoe = [  # forward offset from the ankle, height, half width, half height
            (-0.065, 0.045, 0.042, 0.045),
            (-0.000, 0.060, 0.051, 0.060),
            (0.080, 0.040, 0.053, 0.040),
            (0.150, 0.028, 0.044, 0.028),
        ]
        # The front of the shoe bends with the toes.
        ball = ref_joint(f"ball.{s}")

        def shoe_weights(co, s=s, ball=ball):
            t = ramp(ball.y + 0.02 - co.y, 0.0, 0.04)
            return {f"foot.{s}": 1.0 - t, f"toes.{s}": t}

        b.loft([(Vector((ankle.x, ankle.y - fwd, z)), X, UP, rx, rz) for fwd, z, rx, rz in shoe], 6, look["shoes"], shoe_weights)

    # Fit the adult figure to the body type.
    bones = {i: name for name, i in b.groups.items()}
    for v in b.bm.verts:
        weights = {bones[i]: w for i, w in v[b.deform].items()}
        v.co = warp(v.co, weights)
    bmesh.ops.recalc_face_normals(b.bm, faces=b.bm.faces)
    return b


# --- Scene, rig, mesh object -------------------------------------------------


def prepare_scene():
    scene = bpy.data.scenes.get(SCENE_NAME) or bpy.data.scenes.new(SCENE_NAME)
    for obj in list(scene.objects):
        data = obj.data
        bpy.data.objects.remove(obj)
        if data is not None and data.users == 0:
            if isinstance(data, bpy.types.Mesh):
                bpy.data.meshes.remove(data)
            elif isinstance(data, bpy.types.Armature):
                bpy.data.armatures.remove(data)
    scene.render.fps = FPS
    if bpy.context.window:
        bpy.context.window.scene = scene
    return scene


def build_rig(scene, name):
    arm = bpy.data.armatures.new(name + "_rig")
    rig = bpy.data.objects.new(name + "_rig", arm)
    scene.collection.objects.link(rig)
    rig.show_in_front = True
    view_layer = scene.view_layers[0]
    view_layer.objects.active = rig
    with bpy.context.temp_override(scene=scene, view_layer=view_layer, active_object=rig, object=rig):
        bpy.ops.object.mode_set(mode="EDIT")
        edit = {}
        for bone, head, tail, parent, connected in bone_list():
            eb = arm.edit_bones.new(bone)
            eb.head = joint(head) if head else Vector((0, 0, 0))
            eb.tail = joint(tail) if tail else Vector((0, 0, 0.25))
            if parent:
                eb.parent = edit[parent]
                eb.use_connect = connected
            direction = (eb.tail - eb.head).normalized()
            eb.align_roll(Vector((0, 0, 1)) if abs(direction.y) > 0.7 else Vector((0, -1, 0)))
            eb.use_deform = bone != "root"
            edit[bone] = eb
        bpy.ops.object.mode_set(mode="OBJECT")
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
    return rig


def build_mesh(scene, name, rig, look, palette):
    names = [b[0] for b in bone_list()]
    body = build_body(look, palette, names)
    me = bpy.data.meshes.new(name)
    body.bm.to_mesh(me)
    body.bm.free()
    for token in body.tokens:
        me.materials.append(material(token, palette))
    obj = bpy.data.objects.new(name, me)
    scene.collection.objects.link(obj)
    for bone in names:
        obj.vertex_groups.new(name=bone)
    obj.parent = rig
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    return obj


# --- Poses and animation ---------------------------------------------------


## A pose maps bone names to XYZ rotations in degrees, plus two kinds of
## special entry:
##   "hips_loc": (x, y, z) moves the hips (y is up); solve() adds to it.
##   "reach.L": (x, y, z) a point for the left wrist; solve() bends the arm to it.
## ".S" entries, expanded by both(), apply to both sides.


def _mirrored(bone, value):
    if bone == "hips_loc" or bone.startswith("reach."):
        return (-value[0], value[1], value[2])
    return (value[0], -value[1], -value[2])


def _other_side(bone):
    if bone.endswith(".L"):
        return bone[:-2] + ".R"
    if bone.endswith(".R"):
        return bone[:-2] + ".L"
    return bone


def mirror(pose):
    """The same pose with left and right swapped."""
    return {_other_side(bone): _mirrored(bone, value) for bone, value in pose.items()}


def both(pose):
    """Expands ".S" entries to both sides, mirroring the right one."""
    out = {}
    for bone, value in pose.items():
        if bone.endswith(".S"):
            out[bone[:-2] + ".L"] = value
            out[bone[:-2] + ".R"] = _mirrored(bone, value)
        else:
            out[bone] = value
    return out


## Neutral idle, breathing in at the middle frame.
IDLE = [
    both({"chest": (-1, 0, 0), "upper_arm.S": (2, 0, 4), "forearm.S": (8, 0, 0), "thigh.S": (0, 0, 2)}),
    both({"chest": (-3, 0, 0), "clavicle.S": (0, 0, 1.5), "head": (-1, 0, 0),
          "upper_arm.S": (2, 0, 5), "forearm.S": (9, 0, 0), "thigh.S": (0, 0, 2)}),
]

## Open: chest up, shoulders back and down, arms loose, looking around.
OPEN = [
    both({"spine": (-3, 0, 0), "chest": (-6, 0, 0), "head": (-5, 0, 0),
          "clavicle.S": (-8, 0, -3), "upper_arm.S": (4, 0, 9), "forearm.S": (14, 0, 0), "thigh.S": (0, 0, 4)}),
    both({"spine": (-3, 0, 0), "chest": (-8, 0, 0), "head": (-6, 9, 0),
          "clavicle.S": (-8, 0, -1.5), "upper_arm.S": (4, 0, 10), "forearm.S": (15, 0, 0), "thigh.S": (0, 0, 4)}),
]

## Slumped: pelvis tucked, back rounded, shoulders forward, head down,
## hands in the coat pockets, knees soft.
POCKET = (0.125, -0.085, 0.885)
SLUMPED = [
    both({"hips": (-6, 0, 0), "spine": (8, 0, 0), "chest": (10, 0, 0), "neck": (6, 0, 0), "head": (16, 0, 0),
          "clavicle.S": (10, 0, -3), "upper_arm.S": (-6, -6, -6), "forearm.S": (56, 0, 0), "hand.S": (-20, 0, 0),
          "reach.S": POCKET, "thigh.S": (8, 0, 1), "shin.S": (-14, 0, 0)}),
    both({"hips": (-6, 0, 0), "spine": (8, 0, 0), "chest": (13, 0, 0), "neck": (7, 0, 0), "head": (18, 0, 0),
          "clavicle.S": (11, 0, -4), "upper_arm.S": (-6, -6, -6), "forearm.S": (56, 0, 0), "hand.S": (-20, 0, 0),
          "reach.S": POCKET, "thigh.S": (8, 0, 1), "shin.S": (-14, 0, 0)}),
]

## Walk, left foot down (contact) and the left leg carrying the body
## (passing). solve() sets the hips' height from the feet.
WALK_CONTACT = {
    "hips": (0, -5, 0), "spine": (4, 0, 0), "chest": (0, 7, 0), "head": (-3, -2, 0),
    "thigh.L": (26, 0, 0), "shin.L": (-4, 0, 0), "foot.L": (0, 0, 0),
    "thigh.R": (-22, 0, 0), "shin.R": (-12, 0, 0), "foot.R": (-4, 0, 0),
    "clavicle.L": (-3, 0, 0), "clavicle.R": (3, 0, 0),
    "upper_arm.L": (-18, 0, 5), "forearm.L": (8, 0, 0),
    "upper_arm.R": (20, 0, -5), "forearm.R": (24, 0, 0),
}
WALK_PASSING = {
    "spine": (4, 0, 0), "head": (-3, 0, 0),
    "thigh.L": (-2, 0, 0), "shin.L": (-3, 0, 0), "foot.L": (5, 0, 0),
    "thigh.R": (12, 0, 0), "shin.R": (-55, 0, 0), "foot.R": (30, 0, 0),
    "upper_arm.L": (-2, 0, 4), "forearm.L": (12, 0, 0),
    "upper_arm.R": (4, 0, -4), "forearm.R": (14, 0, 0),
}
WALK_FRAMES = 16

## name: (frame count, standing still?, [(frame, pose), ...]); the last pose
## repeats the first. Standing poses get their feet flattened.
ACTIONS = {
    "idle": (48, True, [(0, IDLE[0]), (24, IDLE[1]), (48, IDLE[0])]),
    "idle_open": (72, True, [(0, OPEN[0]), (36, OPEN[1]), (72, OPEN[0])]),
    "idle_slumped": (72, True, [(0, SLUMPED[0]), (36, SLUMPED[1]), (72, SLUMPED[0])]),
    "walk": (WALK_FRAMES, False, [
        (0, WALK_CONTACT),
        (WALK_FRAMES // 4, WALK_PASSING),
        (WALK_FRAMES // 2, mirror(WALK_CONTACT)),
        (3 * WALK_FRAMES // 4, mirror(WALK_PASSING)),
        (WALK_FRAMES, WALK_CONTACT),
    ]),
}


def set_pose(rig, pose):
    for pb in rig.pose.bones:
        pb.location = (0, 0, 0)
        pb.rotation_euler = [math.radians(a) for a in pose.get(pb.name, (0, 0, 0))]
    rig.pose.bones["hips"].location = pose.get("hips_loc", (0, 0, 0))


def _evaluate(rig, pose):
    set_pose(rig, pose)
    rig.users_scene[0].view_layers[0].update()


def _shoe_points(rig, side):
    """Heel and toe of the shoe's sole, posed, in armature space."""
    bone = rig.data.bones[f"foot.{side}"]
    ankle = joint(f"ankle.{side}")
    inverse = bone.matrix_local.inverted()
    pb = rig.pose.bones[f"foot.{side}"]
    return [pb.matrix @ (inverse @ Vector((ankle.x, ankle.y + dy * BODY["width"], 0.0))) for dy in (0.065, -0.15)]


def _reach(rig, pose, side, target):
    """Bends the arm so the wrist lands on target: coordinate descent over
    the upper arm's three angles and the elbow."""
    target = Vector(target)
    upper, fore = f"upper_arm.{side}", f"forearm.{side}"
    params = list(pose.get(upper, (0, 0, 0))) + [pose.get(fore, (0, 0, 0))[0]]
    limits = [(-80, 90), (-40, 40), (-40, 40), (0, 140)]

    def error(p):
        trial = dict(pose)
        trial[upper] = tuple(p[:3])
        trial[fore] = (p[3], 0, 0)
        _evaluate(rig, trial)
        return (rig.pose.bones[f"hand.{side}"].head - target).length

    best = error(params)
    for step in (16, 8, 4, 2, 1, 0.5):
        improved = True
        while improved:
            improved = False
            for i, (lo, hi) in enumerate(limits):
                for d in (step, -step):
                    q = list(params)
                    q[i] = min(hi, max(lo, q[i] + d))
                    e = error(q)
                    if e < best - 1e-6:
                        best, params, improved = e, q, True
    pose[upper] = tuple(params[:3])
    pose[fore] = (params[3], 0, 0)
    return best


def solve(rig, pose, standing):
    """Turns an authored pose into the keyed one: arms reach their targets,
    standing feet lie flat, and the lowest point of either sole touches the
    ground. Prints anything it can't satisfy."""
    pose = dict(pose)
    for key in [k for k in pose if k.startswith("reach.")]:
        side = key[-1]
        # Targets are authored on the adult; move them with the hand.
        miss = _reach(rig, pose, side, warp(Vector(pose.pop(key)), {f"hand.{side}": 1.0}))
        if miss > 0.02:
            print(f"make_character: {side} wrist misses its target by {miss:.3f} m")
    if standing:
        for side in SIDES:
            bone = f"foot.{side}"
            x, y, z = pose.get(bone, (0, 0, 0))
            lo, hi = -80.0, 80.0
            for _ in range(24):
                mid = (lo + hi) / 2.0
                pose[bone] = (mid, y, z)
                _evaluate(rig, pose)
                heel, toe = _shoe_points(rig, side)
                lo, hi = (lo, mid) if toe.z > heel.z else (mid, hi)
    _evaluate(rig, pose)
    low = min(p.z for side in SIDES for p in _shoe_points(rig, side))
    x, y, z = pose.get("hips_loc", (0, 0, 0))
    pose["hips_loc"] = (x, y - low, z)
    return pose


def build_actions(rig):
    rig.animation_data_create()
    for name, (length, standing, keys) in ACTIONS.items():
        old = bpy.data.actions.get(name)
        if old:
            bpy.data.actions.remove(old)
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        rig.animation_data.action = action
        for frame, pose in keys:
            _evaluate(rig, solve(rig, pose, standing))
            for pb in rig.pose.bones:
                pb.keyframe_insert("rotation_euler", frame=frame, group=pb.name)
                pb.keyframe_insert("location", frame=frame, group=pb.name)
        action.use_frame_range = True
        action.frame_start, action.frame_end = 0, length
        action.use_cyclic = True
        # Cycles modifiers make the auto handles wrap, so the loop has no hitch.
        bag = anim_utils.action_get_channelbag_for_slot(action, rig.animation_data.action_slot)
        for fc in bag.fcurves:
            fc.modifiers.new("CYCLES")
            fc.update()
    rig.animation_data.action = bpy.data.actions["idle"]


def walk_speed(rig):
    """Ground speed (m/s) at which the walk's planted foot doesn't slide:
    two steps per cycle, each the distance between the ankles at contact."""
    _evaluate(rig, solve(rig, WALK_CONTACT, False))
    step = abs(rig.pose.bones["foot.L"].head.y - rig.pose.bones["foot.R"].head.y)
    return 2.0 * step / (WALK_FRAMES / FPS)


# --- Entry points ----------------------------------------------------------


def build(root, look_name="hero"):
    global BODY
    palette = read_palette(root)
    look = LOOKS[look_name]
    BODY = body_shape(look["body"], look.get("build", ()))
    scene = prepare_scene()
    rig = build_rig(scene, look_name)
    body = build_mesh(scene, look_name, rig, look, palette)
    build_actions(rig)
    scene.frame_start, scene.frame_end = 0, ACTIONS["idle"][0]
    return rig, body


def export(rig, body, glb_path):
    os.makedirs(os.path.dirname(glb_path), exist_ok=True)
    scene = rig.users_scene[0]
    # Export from the active scene. Overriding the context's scene instead
    # (bpy.context.temp_override) crashes Blender 5.3 while the exporter
    # samples the animations.
    if bpy.context.window:
        bpy.context.window.scene = scene
    if bpy.context.scene != scene:
        raise RuntimeError(f"make_character: export needs '{scene.name}' as the active scene")
    # The exporter also takes objects selected in other scenes (the startup
    # file's cube), so clear the selection everywhere.
    for other in bpy.data.scenes:
        for layer in other.view_layers:
            for obj in other.objects:
                obj.select_set(other == scene and obj in (rig, body), view_layer=layer)
    view_layer = bpy.context.view_layer
    view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_materials="EXPORT",
        export_image_format="NONE",
        export_skins=True,
        export_def_bones=False,
        export_animations=True,
        export_animation_mode="ACTIONS",
        export_force_sampling=True,
        export_frame_range=False,
        export_anim_slide_to_zero=True,
        export_reset_pose_bones=True,
        export_optimize_animation_size=False,
    )


def build_and_export(root, look_name="hero", blend_path=None, glb_path=None):
    rig, body = build(root, look_name)
    glb_path = glb_path or os.path.join(root, f"assets/characters/{look_name}/{look_name}.glb")
    export(rig, body, glb_path)
    if blend_path:
        os.makedirs(os.path.dirname(blend_path), exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=blend_path, copy=True)
    return rig, body


def _main(argv):
    args = argv[argv.index("--") + 1:] if "--" in argv else []
    opts = dict(zip(args[::2], args[1::2]))
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    look = opts.get("--look", "hero")
    blend = opts.get("--blend", f"art/characters/{look}.blend")
    glb = opts.get("--glb", f"assets/characters/{look}/{look}.glb")
    rig, _ = build_and_export(root, look, os.path.join(root, blend), os.path.join(root, glb))
    print(f"make_character: built {look} -> {glb}, {blend}; walk speed {walk_speed(rig):.2f} m/s")


if __name__ == "__main__":
    _main(sys.argv)
