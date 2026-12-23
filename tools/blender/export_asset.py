"""One command from a .blend to a checked asset in the game:

    blender -b crate.blend -P tools/blender/export_asset.py -- props crate

Takes every visible mesh. Objects called <part>_LOD0, _LOD1, _LOD2 and <part>-col go out as they are. For a part that
has only its full model, the lower levels are made by decimating it to the kind's budget and the collider is its convex
hull. Transforms and modifiers get applied. Writes assets/<kind>/<name>.glb and runs tools/import_check.py on it.
Kinds and budgets: data/assets/budgets.json. The asset still needs its row in data/assets/credits.json.
"""
import json
import os
import re
import sys

import bpy

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import import_check  # noqa: E402

COLLIDER = 120              # triangles are plenty for a hull
NAMED = re.compile(r"^(.*)_LOD([012])$")


def triangles(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def baked(ob, name):
    """A copy with modifiers and transform applied."""
    mesh = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    mesh.transform(ob.matrix_world)
    if ob.matrix_world.determinant() < 0:
        mesh.flip_normals()
    mesh.name = name
    new = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(new)
    return new


def changed(ob, name, kind, **settings):
    new = bpy.data.objects.new(name, ob.data.copy())
    bpy.context.scene.collection.objects.link(new)
    mod = new.modifiers.new("make", kind)
    for k, v in settings.items():
        setattr(mod, k, v)
    bpy.context.view_layer.update()
    out = baked(new, name + "~")
    bpy.data.objects.remove(new)
    out.name = name
    return out


def hull(ob, name):
    import bmesh
    b = bmesh.new()
    b.from_mesh(ob.data)
    made = bmesh.ops.convex_hull(b, input=b.verts)
    loose = [g for g in made["geom_interior"] + made["geom_unused"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.delete(b, geom=list(set(loose)), context="VERTS")
    faces = {g for g in made["geom"] if isinstance(g, bmesh.types.BMFace)}
    bmesh.ops.delete(b, geom=[f for f in b.faces if f not in faces], context="FACES_ONLY")
    mesh = bpy.data.meshes.new(name)
    b.to_mesh(mesh)
    b.free()
    new = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(new)
    return new


def main(kind, name):
    with open(os.path.join(ROOT, "data", "assets", "budgets.json"), encoding="utf-8") as f:
        budget = json.load(f)[kind]
    source = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.visible_get()]
    parts, out = {}, []
    for ob in source:
        if ob.name.endswith(("-col", "-colonly")):
            part = ob.name.rsplit("-", 1)[0]
            parts.setdefault(part, {})["col"] = baked(ob, part + "~col")
            continue
        m = NAMED.match(ob.name)
        part, lod = (m.group(1), int(m.group(2))) if m else (ob.name, 0)
        parts.setdefault(part, {})[lod] = baked(ob, "%s~%d" % (part, lod))
    for ob in source:
        bpy.data.objects.remove(ob)
    whole = sum(triangles(p[0]) for p in parts.values() if 0 in p)
    for part, have in parts.items():
        if 0 not in have:
            sys.exit("part '%s' has no full model" % part)
        for lod in (1, 2):
            if lod not in have:
                # Every part gives up the same share, a little under the budget because decimating isn't exact.
                share = min(0.92 * budget["lod%d" % lod] / max(whole, 1), 0.5 ** lod)
                have[lod] = changed(have[0], "%s~%d" % (part, lod), "DECIMATE", ratio=share)
        if budget["collider"] and "col" not in have:
            col = hull(have[0], part + "~hull")
            have["col"] = changed(col, part + "~col", "DECIMATE", ratio=min(COLLIDER / max(triangles(col), 1), 1.0))
            bpy.data.objects.remove(col)
        for key, ob in have.items():
            ob.name = part + ("-colonly" if key == "col" else "_LOD%d" % key)
            ob.data.name = ob.name
            out.append(ob)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in out:
        ob.select_set(True)
    path = os.path.join(ROOT, "assets", kind, name + ".glb")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_tangents=True)
    print("%s: %s" % (os.path.relpath(path, ROOT), ", ".join("%s %d" % (o.name, triangles(o)) for o in out)))
    problems = import_check.check(only=[path])
    for p, why in problems:
        print("FAIL: %s: %s" % (p, why))
    return len(problems)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if len(args) != 2:
        sys.exit(__doc__)
    sys.exit(min(main(*args), 100))
