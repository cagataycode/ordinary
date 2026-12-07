"""Converts a mobility aid from Kenney's Mini Characters (CC0, unpacked in
art/library/kenney-mini-characters/) into a prop for our pipeline, and
exports it as glTF for Godot.

Headless, from the project folder:
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P tools/art/kenney_aid.py -- \
        [--model wheelchair]

Then, the first time only, set the model's import script to
res://tools/art/kit_import.gd (Godot writes the .import file on first import).

What changes:
- Size. Kenney's figures are about a third of real size. Each aid is scaled
  to real size, piece by piece, so wheels stay round.
- Colour. Kenney colours everything from one gradient texture. Each piece
  gets plain materials named by palette token instead, so
  tools/art/kit_import.gd swaps in the shared toon materials on import.
- Wheels. The wheels become their own objects with the origin on the hub and
  the axle along X, so scripts/characters/wheelchair.gd can turn them.

Kenney's models face -Y in Blender like ours, which glTF turns into +Z.
"""

import os
import sys

import bmesh
import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SOURCE = os.path.join(ROOT, "art/library/kenney-mini-characters/pack/Models/GLB format")

## The manual wheelchair, at real size: 0.65 m wide, about 1 m long,
## seat 0.44 m up, push handles 1 m, 0.6 m rear wheels and 0.18 m casters.
## Kenney's is 0.5 x 0.58 x 0.5 m with a seat 0.18 m up: lengths scale by
## LENGTH, widths by WIDTH, and heights below Kenney's seat base (SEAT_BASE)
## stretch to SEAT_BASE_TO so the seat sits at a real height. Kenney's push
## handles reach far back; behind HANDLES_FROM they shorten by HANDLES, so
## at game scale they don't read as arms raised behind the rider.
WHEELCHAIR = {
    "source": "wheelchair",
    "out": "assets/props/wheelchair/wheelchair.glb",
    "WIDTH": 1.3,
    "LENGTH": 1.82,
    "SEAT_BASE": 0.098,
    "SEAT_BASE_TO": 0.30,
    "HANDLES_FROM": 0.245,
    "HANDLES": 0.35,
    "WHEEL_RADIUS": 0.30,
    "CASTER_RADIUS": 0.09,
    "tokens": {
        "seat": "cloth-charcoal",
        "frame": "concrete",
        "tyre": "hair-black",
        "hub": "stone",
    },
}

MODELS = {"wheelchair": WHEELCHAIR}


# --- Palette ---------------------------------------------------------------


def read_palette():
    colors = {}
    with open(os.path.join(ROOT, "assets/palette/pixel-rpg.gpl")) as f:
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
    """A plain material named by token, coloured for the viewport and glTF."""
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


# --- Reading Kenney's model ------------------------------------------------


def load(name):
    """Kenney's mesh as one bmesh, vertices merged (the export splits every
    face), with the texture colour of each face as a face attribute."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SOURCE, name + ".glb"))
    obj = next(o for o in bpy.data.objects if o not in before and o.type == "MESH")
    image = next(i for i in bpy.data.images if i.size[0] > 0)
    width, height = image.size
    pixels = image.pixels[:]
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.transform(obj.matrix_world)
    uv = bm.loops.layers.uv.active
    shade = {}
    for face in bm.faces:
        u = sum(loop[uv].uv.x for loop in face.loops) / len(face.loops)
        v = sum(loop[uv].uv.y for loop in face.loops) / len(face.loops)
        x = min(width - 1, max(0, int(u * width)))
        y = min(height - 1, max(0, int(v * height)))
        i = (y * width + x) * 4
        shade[face] = pixels[i]  # red channel: enough to tell light from dark
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0003)
    shade = {f: s for f, s in shade.items() if f.is_valid}
    for o in [o for o in bpy.data.objects if o not in before]:
        bpy.data.objects.remove(o)
    return bm, shade


def pieces(bm):
    """Connected pieces, as lists of faces."""
    seen, result = set(), []
    for face in bm.faces:
        if face in seen:
            continue
        stack, piece = [face], []
        seen.add(face)
        while stack:
            f = stack.pop()
            piece.append(f)
            for edge in f.edges:
                for g in edge.link_faces:
                    if g not in seen:
                        seen.add(g)
                        stack.append(g)
        result.append(piece)
    return result


def bounds(faces):
    verts = {v for f in faces for v in f.verts}
    lo = Vector([min(v.co[k] for v in verts) for k in range(3)])
    hi = Vector([max(v.co[k] for v in verts) for k in range(3)])
    return lo, hi


# --- Building ours ---------------------------------------------------------


def make_object(name, faces, place, tokens, palette, origin=Vector()):
    """A new mesh object from Kenney faces. place(co) gives each vertex's new
    position; tokens(face) its palette token. The object sits at origin."""
    mesh = bpy.data.meshes.new(name)
    out = bmesh.new()
    index = {}
    slots = []
    for face in faces:
        verts = []
        for v in face.verts:
            if v not in index:
                index[v] = out.verts.new(place(v.co) - origin)
            verts.append(index[v])
        new = out.faces.new(verts)
        token = tokens(face)
        if token not in slots:
            slots.append(token)
        new.material_index = slots.index(token)
        new.smooth = False
    out.normal_update()
    out.to_mesh(mesh)
    out.free()
    for token in slots:
        mesh.materials.append(material(token, palette))
    obj = bpy.data.objects.new(name, mesh)
    obj.location = origin
    bpy.context.scene.collection.objects.link(obj)
    return obj


def wheelchair(spec, palette):
    bm, shade = load(spec["source"])
    width, length = spec["WIDTH"], spec["LENGTH"]
    base, base_to = spec["SEAT_BASE"], spec["SEAT_BASE_TO"]
    tokens = spec["tokens"]

    handles_from, handles = spec["HANDLES_FROM"], spec["HANDLES"]

    def frame_place(co):
        z = co.z * base_to / base if co.z <= base else base_to + (co.z - base) * length
        y = co.y if co.y <= handles_from else handles_from + (co.y - handles_from) * handles
        return Vector((co.x * width, y * length, z))

    def light_or_dark(face):
        return tokens["hub"] if shade[face] > 0.49 else tokens["tyre"]

    made = []
    frame_faces = []
    for piece in pieces(bm):
        lo, hi = bounds(piece)
        if min(abs(lo.x), abs(hi.x)) < 0.195:
            frame_faces.append(piece)
            continue
        # A wheel: big at the back, a caster at the front.
        old_r = (hi.z - lo.z) / 2
        centre = (lo + hi) / 2
        caster = old_r < 0.08
        new_r = spec["CASTER_RADIUS"] if caster else spec["WHEEL_RADIUS"]
        s = new_r / old_r
        side = "L" if centre.x > 0 else "R"  # facing -Y, the left is +X
        hub = Vector((centre.x * width, centre.y * length, new_r))

        def wheel_place(co, centre=centre, s=s, hub=hub):
            return Vector((co.x * width, hub.y + (co.y - centre.y) * s, hub.z + (co.z - centre.z) * s))

        name = ("Caster" if caster else "Wheel") + side
        made.append(make_object(name, piece, wheel_place, light_or_dark, palette, hub))

    seat_piece = max(frame_faces, key=lambda p: bounds(p)[1].x - bounds(p)[0].x)
    seat_faces = set(seat_piece)
    all_frame = [f for p in frame_faces for f in p]
    made.append(make_object(
        "Frame", all_frame, frame_place,
        lambda f: tokens["seat"] if f in seat_faces else tokens["frame"], palette))

    # Where a seated rider's hip joints go: above the cushion, a hand's
    # width forward of the backrest.
    cushion_top = frame_place(Vector((0, 0, 0.176))).z
    backrest_front = 0.145 * length
    seat = bpy.data.objects.new("Seat", None)
    seat.location = (0.0, backrest_front - 0.13, cushion_top + 0.08)
    bpy.context.scene.collection.objects.link(seat)
    made.append(seat)
    bm.free()
    return made


def export(objects, glb_path):
    os.makedirs(os.path.dirname(glb_path), exist_ok=True)
    for scene in bpy.data.scenes:
        for layer in scene.view_layers:
            for obj in scene.objects:
                obj.select_set(obj in objects, view_layer=layer)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_materials="EXPORT",
        export_image_format="NONE",
        export_texcoords=False,
        export_animations=False,
    )


def main(argv):
    args = argv[argv.index("--") + 1:] if "--" in argv else []
    opts = dict(zip(args[::2], args[1::2]))
    name = opts.get("--model", "wheelchair")
    spec = MODELS[name]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objects = {"wheelchair": wheelchair}[name](spec, read_palette())
    glb = os.path.join(ROOT, spec["out"])
    export(objects, glb)
    tris = sum(len(o.data.polygons) for o in objects if o.type == "MESH")
    print(f"kenney_aid: {name} -> {spec['out']}, {len(objects)} objects, {tris} faces")
    for o in objects:
        print(f"  {o.name} at {tuple(round(c, 3) for c in o.location)}"
              + (f" size {tuple(round(c, 3) for c in o.dimensions)}" if o.type == "MESH" else ""))


if __name__ == "__main__":
    main(sys.argv)
