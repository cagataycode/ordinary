"""What every character body shares: the rig, the body types and builds, the
palette and the export. tools/art/make_body.py builds the bodies with it.

Conventions:
- 1 unit = 1 m. The character stands on the origin facing -Y, which glTF turns
  into +Z, the Godot player's forward.
- Materials are named by palette token (assets/palette/pixel-rpg.gpl), so
  tools/art/kit_import.gd swaps in the shared toon materials on import.
- The bones follow Godot's humanoid profile one for one (hips, spine, chest,
  upper chest, neck, head; clavicle to hand; thigh to toes), so the
  animation library's clips play on the body without losing a joint
  (tools/art/library_import.gd, naming "rig").
"""

import os

import bpy
from mathutils import Vector

FPS = 24
SCENE_NAME = "Character"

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
        # As the collarbone, which has no thickness: a thicker arm must not
        # move the wrist further from the elbow.
        return warp(ref_joint(name), {"clavicle.L": 1.0})
    return warp(ref_joint(name), {JOINT_REGIONS.get(base, "torso"): 1.0})


def ramp(x, a, b):
    return min(1.0, max(0.0, (x - a) / (b - a)))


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


# --- Scene and rig ----------------------------------------------------------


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


# --- Export -----------------------------------------------------------------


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
