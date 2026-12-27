"""Pictures of built models, rendered by Blender in the background.

    python tools/blender/preview.py out.jpg bookcase shelf_wall_2 food      one picture, the models side by side in rows
    python tools/blender/preview.py out.jpg "food.*" --cols 7 --size 1600 --yaw 35 --pitch 20 --lod 0 --night
    python tools/blender/preview.py out.jpg "cabins/.*" --seat 1            what the driver sees, a picture per car (2 = from the right rear)
    python tools/blender/preview.py out.jpg --gun foundry_15+holo+can_rifle --gun wasp --yaw 90      guns with what is on them
    python tools/blender/preview.py --unpack bookcase                       build/bookcase.glb, for any program that opens .glb
"""
import fnmatch
import glob
import gzip
import json
import math
import os
import re
import struct
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
MATS = os.path.join(ROOT, "assets", "materials")
SHEETS = ["books", "books2", "goods", "papers", "signs", "screens", "letters", "art", "rugs"]


def layers():
    src = open(os.path.join(ROOT, "tools", "textures", "kit.py"), encoding="utf-8").read()
    return re.findall(r"k_\w+", src[src.index("LAYERS = ["):src.index("]", src.index("LAYERS = ["))])


def find(want):
    every = sorted(glob.glob(os.path.join(ROOT, "assets", "*", "*.glb.gz")), key=lambda f: [int(t) if t.isdigit() else t for t in re.split(r"(\d+)", os.path.basename(f)[:-7])])
    out = []
    for w in want:
        folder, _, w = w.rpartition("/")
        out += [f for f in every if re.fullmatch(w, os.path.basename(f)[:-7]) and (not folder or os.path.basename(os.path.dirname(f)) == folder) and f not in out]
    return out


def read(path):
    import numpy as np
    d = gzip.open(path).read()
    n = struct.unpack_from("<I", d, 12)[0]
    doc, blob = json.loads(d[20:20 + n]), d[28 + n:]

    def get(i):
        a = doc["accessors"][i]
        v = doc["bufferViews"][a["bufferView"]]
        c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        return np.frombuffer(blob, {5126: "<f4", 5125: "<u4"}[a["componentType"]], a["count"] * c, v["byteOffset"]).reshape(-1, c)
    return doc, get


def inside(o):
    import bpy
    import numpy as np
    from mathutils import Matrix, Vector
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    names = layers()
    mats = {}
    role_tint = {"kit:a": (.18, .30, .30), "kit:b": (.45, .12, .08), "kit:cloth": (.10, .16, .28), "kit:wood": (.20, .09, .04)}

    def image(f, data=False):
        im = bpy.data.images.load(f, check_existing=True)
        im.alpha_mode = "CHANNEL_PACKED"              # alpha is a height here, not how see-through it is
        if data:
            im.colorspace_settings.name = "Non-Color"
        return im

    def material(role, lay):
        if (role, lay) in mats:
            return mats[(role, lay)]
        m = bpy.data.materials.new("%s %d" % (role, lay))
        m.use_nodes = True
        t = m.node_tree
        N, L = t.nodes, t.links
        b = N["Principled BSDF"]
        col = N.new("ShaderNodeAttribute"); col.attribute_name = "tint"
        g = N.new("ShaderNodeAttribute"); g.attribute_name = "look"
        sep = N.new("ShaderNodeSeparateXYZ"); L.new(g.outputs["Vector"], sep.inputs[0])
        uv = N.new("ShaderNodeUVMap"); uv.uv_map = "uv"
        base = col.outputs["Color"]
        if role in role_tint:
            mul = N.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 1
            L.new(base, mul.inputs[6]); mul.inputs[7].default_value = (*role_tint[role], 1); base = mul.outputs[2]
        if role == "kit:glass":
            m.surface_render_method = "BLENDED"; b.inputs["Alpha"].default_value = .12; b.inputs["Roughness"].default_value = .05
            L.new(base, b.inputs["Base Color"])
        else:
            tex = N.new("ShaderNodeTexImage")
            if lay >= 64:
                tex.image = image(os.path.join(MATS, "p_%s_c.png" % SHEETS[lay - 64])); tex.extension = "EXTEND"
                L.new(uv.outputs[0], tex.inputs[0])
                b.inputs["Roughness"].default_value = .5
            else:
                mp = N.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (2, 2, 2)
                L.new(uv.outputs[0], mp.inputs[0]); L.new(mp.outputs[0], tex.inputs[0])
                tex.image = image(os.path.join(MATS, names[lay] + "_c.png"))
                nt = N.new("ShaderNodeTexImage"); nt.image = image(os.path.join(MATS, names[lay] + "_n.png"), True); L.new(mp.outputs[0], nt.inputs[0])
                s2 = N.new("ShaderNodeSeparateColor"); L.new(nt.outputs[0], s2.inputs[0])
                L.new(s2.outputs["Blue"], b.inputs["Roughness"])
                b.inputs["Metallic"].default_value = {"k_chrome": 1.0, "k_steel": .7, "k_galvanized": .6}.get(names[lay], 0)
            mul = N.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 1
            L.new(tex.outputs[0], mul.inputs[6]); L.new(base, mul.inputs[7])
            ao = N.new("ShaderNodeMix"); ao.data_type = "RGBA"; ao.blend_type = "MULTIPLY"; ao.inputs[0].default_value = .75
            comb = N.new("ShaderNodeCombineColor")
            for i in range(3):
                L.new(sep.outputs["Y"], comb.inputs[i])
            L.new(mul.outputs[2], ao.inputs[6]); L.new(comb.outputs[0], ao.inputs[7])
            L.new(ao.outputs[2], b.inputs["Base Color"]); L.new(mul.outputs[2], b.inputs["Emission Color"])
            L.new(sep.outputs["X"], b.inputs["Emission Strength"])
            if role == "kit:ink":
                s3 = N.new("ShaderNodeSeparateColor"); L.new(tex.outputs[0], s3.inputs[0])
                least = N.new("ShaderNodeMath"); least.operation = "MINIMUM"; L.new(s3.outputs[0], least.inputs[0]); L.new(s3.outputs[1], least.inputs[1])
                inv = N.new("ShaderNodeMath"); inv.operation = "SUBTRACT"; inv.inputs[0].default_value = 1; L.new(least.outputs[0], inv.inputs[1])
                L.new(inv.outputs[0], b.inputs["Alpha"]); m.surface_render_method = "BLENDED"
        mats[(role, lay)] = m
        return m

    X = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
    boxes = []
    for path in o["files"]:
        P, Nn, U, S, C, F, M = [], [], [], [], [], [], []
        base = 0
        todo = []
        for one, at in (path if isinstance(path, list) else [[path, [0, 0, 0]]]):
            doc, get = read(one)
            node = next(n for n in doc["nodes"] if n["name"].endswith("_LOD%d" % o["lod"]))
            todo += [(doc, get, at, pr) for pr in doc["meshes"][node["mesh"]]["primitives"]]
        path = path[0][0] if isinstance(path, list) else path
        for doc, get, at, pr in todo:
            a = pr["attributes"]
            role = doc["materials"][pr["material"]]["name"]
            p, n, u, u2, c = (get(a[k]) for k in ("POSITION", "NORMAL", "TEXCOORD_0", "TEXCOORD_1", "COLOR_0"))
            i = get(pr["indices"]).reshape(-1, 3)
            P.append(p + np.array(at, "f")); Nn.append(n); U.append(u); C.append(c); F.append(i + base)
            S.append(np.stack([u2[:, 1], c[:, 3], u2[:, 0]], 1))
            M += [(role, int(x)) for x in np.floor(u2[i[:, 0], 0] + .001)]
            base += len(p)
        P, Nn, U, C, S, F = (np.concatenate(x) for x in (P, Nn, U, C, S, F))
        P = P @ np.array(X).T
        Nn = Nn @ np.array(X).T
        me = bpy.data.meshes.new(os.path.basename(path))
        me.from_pydata(P.tolist(), [], F.tolist())
        loops = F.reshape(-1)
        uv = me.uv_layers.new(name="uv")
        w = U[loops].copy(); w[:, 1] = 1 - w[:, 1]
        uv.data.foreach_set("uv", w.reshape(-1))
        t = me.attributes.new("tint", "FLOAT_COLOR", "POINT"); t.data.foreach_set("color", np.concatenate([C[:, :3], np.ones((len(C), 1))], 1).astype("f").reshape(-1))
        t = me.attributes.new("look", "FLOAT_VECTOR", "POINT"); t.data.foreach_set("vector", S.astype("f").reshape(-1))
        slots = {}
        for m in M:
            if m not in slots:
                slots[m] = len(slots); me.materials.append(material(*m))
        me.polygons.foreach_set("material_index", [slots[m] for m in M])
        me.polygons.foreach_set("use_smooth", [True] * len(F))
        me.normals_split_custom_set_from_vertices(Nn.tolist())
        ob = bpy.data.objects.new(me.name, me)
        scene.collection.objects.link(ob)
        ob.rotation_euler = (0, 0, math.radians(o["yaw"]) + (math.pi if o["back"] else 0))
        q = np.array(Matrix.Rotation(ob.rotation_euler.z, 3, "Z"))
        r = P @ q.T
        boxes.append((ob, r.min(0), r.max(0)))
    cols = o["cols"] or max(1, min(len(boxes), round(math.sqrt(len(boxes) * 1.6))))
    pit = math.radians(o["pitch"])
    y = 0.0
    lo, hi = Vector((1e9,) * 2), Vector((-1e9,) * 2)
    deepest = 0
    for s in range(0, len(boxes), cols):              # rows down the picture, laid out on the picture's own plane
        row = boxes[s:s + cols]
        tall = max((b[2][2] - b[1][2]) * math.cos(pit) + (b[2][1] - b[1][1]) * math.sin(pit) for b in row)
        x = 0.0
        gap = o["gap"] * max(max(b[2][0] - b[1][0] for b in row), .02)
        for ob, a, b in row:
            up = -a[2] * math.cos(pit) - a[1] * math.sin(pit)
            ob.location = (x - a[0], 0, (y - tall + up) / math.cos(pit))
            lo.x, hi.x = min(lo.x, x), max(hi.x, x + b[0] - a[0])
            lo.y, hi.y = min(lo.y, y - tall), max(hi.y, y)
            deepest = max(deepest, abs(a[1]), abs(b[1]))
            x += b[0] - a[0] + gap
        y -= tall * (1 + o["gap"])
    wide, high = (hi.x - lo.x) * 1.04, (hi.y - lo.y) * 1.04
    cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"; cam.ortho_scale = max(wide, high)
    co = bpy.data.objects.new("c", cam); scene.collection.objects.link(co); scene.camera = co
    co.rotation_euler = (math.pi / 2 - pit, 0, 0)
    back = co.rotation_euler.to_matrix() @ Vector((0, 0, 1))
    upv = co.rotation_euler.to_matrix() @ Vector((0, 1, 0))
    dist = deepest * 4 + high * 2 + 5
    co.location = Vector(((lo.x + hi.x) / 2, 0, 0)) + upv * ((lo.y + hi.y) / 2) + back * dist
    cam.clip_end = dist * 4
    for e, turn, power in (((50, 0, 35), 0, 2.6 if not o["night"] else .05), ((60, 0, -50), 0, .7 if not o["night"] else .03)):
        s = bpy.data.lights.new("s", "SUN"); s.energy = power; s.angle = .15
        so = bpy.data.objects.new("s", s); so.rotation_euler = [math.radians(v) for v in e]; scene.collection.objects.link(so)
    w = bpy.data.worlds.new("w"); scene.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.42, .47, .52, 1) if not o["night"] else (.02, .025, .035, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = .9
    r = scene.render
    r.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 24
    scene.view_settings.view_transform = "Standard"
    big = o["size"]
    if o["seat"]:
        return seats(o, boxes, scene, co, cam)
    r.resolution_x, r.resolution_y = (big, max(16, int(big * high / wide))) if wide >= high else (max(16, int(big * wide / high)), big)
    r.image_settings.file_format = "JPEG"; r.image_settings.quality = 90
    r.filepath = o["out"]
    bpy.ops.render.render(write_still=True)
    print("DONE %dx%d" % (r.resolution_x, r.resolution_y), flush=True)
    os._exit(0)


def armed(text):
    """foundry_15+holo+can_rifle -> every model of that gun with those parts on it (data/gunsmith.json), and where each goes."""
    with open(os.path.join(ROOT, "data", "gunsmith.json"), encoding="utf-8") as f:
        d = json.load(f)
    gun, *extra = text.split("+")
    g = d["guns"][gun]
    on = {s: row["own"] for s, row in g["slots"].items()}
    for e in extra:
        slot = d["parts"][e]["slot"]
        on[slot] = e
    part = {s: d["parts"][i] for s, i in on.items()}
    tip = g["tip"] - part["barrel"].get("long", 0)
    out = [[f, [0, 0, 0]] for f in find(["guns/%s(__.*)?" % gun])]
    for s, i in on.items():
        row, p = g["slots"][s], part[s]
        at = [0, g["bore"], tip] if s == "muzzle" else [row.get("x", 0), row["at"][0] - (.014 if row.get("under") else 0), row["at"][1]] if "at" in row else [0, 0, 0]
        if "relief" in p:
            at[2] = g["eye"][1] - p["relief"] - p["back"]
        out += [[f, at] for f in find(["guns/%s(__(?!front).*)?" % i])]
        if "front" in p:
            out += [[f, [0, at[1], row["rail"][1] + p["half"]]] for f in find(["guns/%s__front" % i])]
    return out


def seats(o, boxes, scene, co, cam):
    """Every cabin with its wheel in place, one picture each, then all of them on one."""
    import bpy
    from mathutils import Euler, Matrix, Vector
    sys.path.insert(0, HERE)
    from models import cabin_space
    rows = cabin_space.cars()
    r = scene.render
    each = o["size"] // (o["cols"] or 3)
    r.resolution_x, r.resolution_y = each, each * 10 // 16
    cam.type = "PERSP"; cam.angle = math.radians(82 if o["seat"] == 1 else 60); cam.clip_start = .02; cam.clip_end = 50
    into = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
    obs = {os.path.normpath(f): b[0] for f, b in zip(o["files"], boxes)}
    for f, ob in obs.items():
        name = os.path.basename(f)[:-7]
        if os.path.basename(os.path.dirname(f)) != "cabins":
            continue
        c = cabin_space.of(rows[name])
        for x in obs.values():
            x.hide_render = True
            x.rotation_euler = (0, 0, 0)
            x.location = (0, 0, 0)
        ob.hide_render = False
        w = obs.get(os.path.normpath(os.path.join(os.path.dirname(os.path.dirname(f)), "rims", os.path.basename(f))))
        hub = Vector((c.hub[0], c.hub[1] - c.ride, c.hub[2]))
        if w:
            w.hide_render = False
            w.location = into @ hub
            w.rotation_euler = (-c.tilt, 0, 0)
        eye = hub + (Vector((.03, .30, .52)) if o["seat"] == 1 else Vector((1.5, 1.0, 2.0)))
        to = hub + (Vector((.20, -.06, -.12)) if o["seat"] == 1 else Vector((.35, -.25, .25)))
        co.location = into @ eye
        co.rotation_euler = (into @ (to - eye)).to_track_quat("-Z", "Y").to_euler()
        r.filepath = os.path.join(ROOT, "build", "seat_%s.png" % name)
        bpy.ops.render.render(write_still=True)
    print("DONE seats", flush=True)
    os._exit(0)


def together(o):
    from PIL import Image
    names = [os.path.basename(f)[:-7] for f in o["files"] if os.path.basename(os.path.dirname(f)) == "cabins"]
    pics = [Image.open(os.path.join(ROOT, "build", "seat_%s.png" % n)).convert("RGB") for n in names]
    cols = o["cols"] or 3
    w, h = pics[0].size
    out = Image.new("RGB", (w * cols, h * ((len(pics) + cols - 1) // cols)))
    for i, p in enumerate(pics):
        out.paste(p, (i % cols * w, i // cols * h))
    out.save(o["out"], quality=90)


def main(args):
    o = {"cols": 0, "size": 1500, "yaw": 28.0, "pitch": 18.0, "lod": 0, "gap": .12, "night": False, "back": False, "seat": 0}
    rest, guns = [], []
    if args and args[0] == "--unpack":
        for f in find(args[1:]):
            with open(os.path.join(ROOT, "build", os.path.basename(f)[:-3]), "wb") as g:
                g.write(gzip.open(f).read())
        return 0
    it = iter(args)
    for a in it:
        if a in ("--night", "--back"):
            o[a[2:]] = True
        elif a == "--gun":
            guns.append(armed(next(it)))
        elif a.startswith("--"):
            o[a[2:]] = type(o[a[2:]])(float(next(it)))
        else:
            rest.append(a)
    o["out"], o["files"] = os.path.abspath(rest[0]), find(rest[1:]) + guns
    if not o["files"]:
        print("no such model")
        return 1
    from build import BLENDER
    p = subprocess.run([BLENDER, "-b", "--factory-startup", "-P", os.path.abspath(__file__), "--", json.dumps(o)], capture_output=True, text=True, encoding="utf-8", errors="replace")
    bad = [x for x in p.stdout.splitlines() + p.stderr.splitlines() if "Error" in x or x.startswith(("DONE", "  File"))]
    print("\n".join(bad), len(o["files"]), "models")
    if o["seat"]:
        together(o)
    return 0


if __name__ == "__main__":
    if "--" in sys.argv and "-b" in sys.argv:
        inside(json.loads(sys.argv[sys.argv.index("--") + 1]))
    else:
        sys.exit(main(sys.argv[1:]))
