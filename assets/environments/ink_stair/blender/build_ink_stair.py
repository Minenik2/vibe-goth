"""Builds "The Black Spiral" (ink_stair) in Blender and writes:

    assets/environments/ink_stair/ink_stair.blend
    assets/environments/ink_stair/ink_stair.glb
    assets/environments/ink_stair/previews/*.png   (only with -- --render)

Run headless:
    blender.exe --background --python assets/environments/ink_stair/blender/build_ink_stair.py
    blender.exe --background --python assets/environments/ink_stair/blender/build_ink_stair.py -- --render

Object naming contract consumed by ink_stair.gd:
    ENV_<Group>__<Mat>     visible environment mesh        (StaticBody-less MeshInstance3D)
    SPIN_<Name>__<Mat>     visible spinner child mesh      (placed at its pivot, rotated by script)
    COL_<Name>             collision trimesh               (hidden, turned into StaticBody3D)
    MARKER_<Kind>_<Id>     empty; gameplay hooks            (never rendered)
"""
import os
import sys
import math
import time

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
LEVEL_DIR = os.path.dirname(HERE)
OUT_BLEND = os.path.join(LEVEL_DIR, "ink_stair.blend")
OUT_GLB = os.path.join(LEVEL_DIR, "ink_stair.glb")
PREVIEW_DIR = os.path.join(LEVEL_DIR, "previews")

import builder
from builder import Builder, Accum, TAU, PI, D2R
import ink_layout
from ink_layout import Kit
import parts_start
import parts_atrium
import parts_wings
import parts_maze
import parts_summit
import parts_method
import parts_additions


# ---------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------
MATERIAL_SPECS = {
    "StoneIvory":     {"base": (0.80, 0.78, 0.72), "rough": 0.55},
    "StonePale":      {"base": (0.60, 0.59, 0.56), "rough": 0.70},
    "StoneAsh":       {"base": (0.40, 0.40, 0.40), "rough": 0.78},
    "StoneDark":      {"base": (0.19, 0.19, 0.20), "rough": 0.85},
    "StoneParchment": {"base": (0.70, 0.66, 0.55), "rough": 0.60},
    "InkBlack":       {"base": (0.015, 0.015, 0.018), "rough": 0.42, "metal": 0.15},
    "InkCloth":       {"base": (0.03, 0.03, 0.04), "rough": 0.92},
    "PaleGold":       {"base": (0.72, 0.58, 0.32), "rough": 0.35, "metal": 0.85},
    "EmberGlow":      {"base": (0.90, 0.42, 0.12), "rough": 0.4, "emit": (1.0, 0.42, 0.10), "emit_strength": 6.0},
    "LanternGlow":    {"base": (0.90, 0.80, 0.55), "rough": 0.4, "emit": (1.0, 0.86, 0.60), "emit_strength": 5.0},
    "GlassPale":      {"base": (0.62, 0.66, 0.72), "rough": 0.25, "emit": (0.60, 0.68, 0.82), "emit_strength": 1.6},
    "GlassDeep":      {"base": (0.16, 0.20, 0.28), "rough": 0.25, "emit": (0.12, 0.17, 0.30), "emit_strength": 0.8},
    "MoonGlass":      {"base": (0.58, 0.68, 0.86), "rough": 0.2, "emit": (0.55, 0.68, 0.95), "emit_strength": 2.6},
    "RelicGlow":      {"base": (0.65, 0.70, 0.95), "rough": 0.3, "emit": (0.55, 0.62, 1.0), "emit_strength": 5.5},
    "VoidBlack":      {"base": (0.0, 0.0, 0.0), "rough": 1.0},
    "Collision":      {"base": (0.5, 0.1, 0.5), "rough": 0.9},
}


def make_materials():
    mats = {}
    for name, sp in MATERIAL_SPECS.items():
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = None
        for n in m.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED':
                bsdf = n
                break
        if bsdf is not None:
            def setin(key, val):
                if key in bsdf.inputs:
                    try:
                        bsdf.inputs[key].default_value = val
                    except Exception as exc:          # noqa: BLE001
                        print("material input failed", name, key, exc)
            r, g, b_ = sp["base"]
            setin("Base Color", (r, g, b_, 1.0))
            setin("Roughness", sp.get("rough", 0.6))
            setin("Metallic", sp.get("metal", 0.0))
            if "emit" in sp:
                er, eg, eb = sp["emit"]
                if "Emission Color" in bsdf.inputs:
                    setin("Emission Color", (er, eg, eb, 1.0))
                elif "Emission" in bsdf.inputs:
                    setin("Emission", (er, eg, eb, 1.0))
                setin("Emission Strength", sp.get("emit_strength", 1.0))
        m.use_backface_culling = False
        mats[name] = m
    return mats


# ---------------------------------------------------------------------------
# Scene assembly
# ---------------------------------------------------------------------------
def make_mesh_object(name, verts, faces, mat, collection):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.validate(verbose=False)
    mesh.update()
    if mat is not None:
        mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    return obj


def assemble(b, mats):
    collection = bpy.context.scene.collection
    used_mats = set()
    missing = set()
    tris = 0

    def check_mat(mat):
        used_mats.add(mat)
        if mat not in mats:
            missing.add(mat)
        return mats.get(mat)

    # visible environment
    for (group, mat), acc in sorted(b.visual.items()):
        obj_name = "%s__%s" % (group, mat)
        make_mesh_object(obj_name, acc.verts, acc.faces, check_mat(mat), collection)
        tris += sum(max(0, len(f) - 2) for f in acc.faces)

    # collision (hidden at runtime; hide from preview renders, still exported)
    for col_name, acc in sorted(b.collision.items()):
        cobj = make_mesh_object(col_name, acc.verts, acc.faces, check_mat("Collision"), collection)
        cobj.hide_render = True
        cobj.display_type = 'WIRE'
        tris += sum(max(0, len(f) - 2) for f in acc.faces)

    # spinners
    for (obj_name, mat), acc in sorted(b.special.items()):
        spin_name = obj_name[len("SPIN_"):]
        if spin_name not in b.spinners:
            raise RuntimeError("spinner %s has geometry but no pivot" % spin_name)
        obj = make_mesh_object("%s__%s" % (obj_name, mat), acc.verts, acc.faces, check_mat(mat), collection)
        pivot, speed, radius = b.spinners[spin_name]
        obj.location = pivot
        tris += sum(max(0, len(f) - 2) for f in acc.faces)

    # markers / empties
    names = set()
    dupes = []
    for (name, pos, extras) in b.markers:
        if name in names:
            dupes.append(name)
            continue
        names.add(name)
        e = bpy.data.objects.new(name, None)
        e.empty_display_type = 'PLAIN_AXES'
        e.empty_display_size = 0.4
        e.location = pos
        collection.objects.link(e)
        for k, v in extras.items():
            try:
                e[k] = v
            except Exception:                     # noqa: BLE001
                pass
    if dupes:
        raise RuntimeError("duplicate marker names: %s" % ", ".join(sorted(set(dupes))))
    if missing:
        raise RuntimeError("materials not defined: %s" % ", ".join(sorted(missing)))
    return tris, len(names)


def build_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = make_materials()
    b = Builder(mats)
    kit = Kit(b)

    parts_start.build_narthex(b, kit)
    parts_start.build_hub(b, kit)
    parts_start.build_threshold(b, kit)
    parts_start.build_west_corridor(b, kit)
    parts_start.build_east_corridor(b, kit)
    parts_atrium.build_atrium_ground(b, kit)
    parts_atrium.build_atrium_stairs(b, kit)
    parts_wings.build_cloister(b, kit)
    parts_wings.build_scriptorium(b, kit)
    parts_wings.build_loops(b, kit)
    parts_maze.build_maze(b, kit)
    parts_summit.build_grand_stair(b, kit)
    parts_summit.build_summit(b, kit)
    # Methodology layer: shortcut posterns, Scribe's Loft vantage, Margin Seal
    # (built last so the existing light-marker numbering is left untouched).
    parts_method.build_posterns(b, kit)
    parts_method.build_loft(b, kit)
    parts_method.build_margin_seal(b, kit)
    # Hand-placed additions (east-gateway wall + Scriptorium north platform),
    # built here so marker / light numbering stays untouched.
    parts_additions.build_manual_additions(b, kit)
    parts_summit.build_spinners(b)

    tris, nmark = assemble(b, mats)
    return b, kit, tris, nmark


def export_all(b):
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
    kwargs = dict(filepath=OUT_GLB, export_format='GLB', export_apply=False, export_yup=True,
                  export_extras=True, export_cameras=False, export_lights=False,
                  export_animations=False, use_selection=False, export_materials='EXPORT',
                  export_texcoords=False, export_normals=True, export_tangents=False,
                  export_skins=False, export_morph=False)
    try:
        bpy.ops.export_scene.gltf(**kwargs)
    except TypeError as exc:
        print("gltf export: retrying with minimal args after", exc)
        bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format='GLB', export_extras=True,
                                  export_yup=True, export_animations=False)


# ---------------------------------------------------------------------------
# Optional preview renders
# ---------------------------------------------------------------------------
PREVIEW_VIEWS = [
    ("01_atrium_spiral", (-11.5, -21.5, 3.0), (0.0, -8.0, 8.6), 18.0),
    ("02_narthex_start", (0.6, -56.6, 2.6), (0.0, -46.0, 3.2), 20.0),
    ("03_hub", (0.0, -47.0, 3.2), (0.0, -37.6, 4.2), 18.0),
    ("04_cloister", (-23.6, -43.4, 2.9), (-31.0, -35.0, 5.2), 17.0),
    ("05_scriptorium", (23.0, -36.0, 3.2), (33.0, -39.0, 4.2), 18.0),
    ("06_gallery_maze", (0.0, 12.9, 15.75), (0.0, 26.0, 16.3), 16.0),
    ("07_grand_stair", (0.0, 32.6, 17.0), (0.0, 49.0, 22.5), 18.0),
    ("08_summit", (0.0, 57.6, 28.8), (0.0, 72.0, 31.6), 17.0),
    ("09_atrium_top", (0.0, -24.5, 23.0), (0.0, -8.0, 9.0), 18.0),
    # Methodology layer: shortcut posterns (closed at build), Margin Seal
    # (closed), Scribe's Loft skybridge + vantage balcony over the hub.
    ("10_postern_west", (-8.0, -44.6, 2.3), (-20.9, -44.6, 1.9), 15.0),
    ("11_postern_east", (8.0, -44.6, 2.3), (20.7, -44.6, 1.9), 15.0),
    ("12_margin_seal", (0.0, 28.8, 16.6), (0.0, 32.6, 16.4), 15.0),
    ("13_scribe_loft", (-1.15, -19.6, 16.2), (-1.15, -28.6, 15.5), 14.0),
    ("14_loft_vantage", (0.3, -29.5, 16.9), (0.0, -39.5, 1.5), 14.0),
    # Hand-placed additions: wall closing the Atrium east gateway and the
    # platform bridging the Scriptorium north doorway to the east loop corridor.
    ("15_east_gate_wall", (5.8, -8.0, 3.2), (18.41, -8.03, 6.4), 16.0),
    ("16_scriptorium_north_platform", (32.5, -35.6, 3.0), (32.5, -27.4, 0.7), 15.0),
]


def render_previews():
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    scene = bpy.context.scene
    try:
        scene.render.engine = 'BLENDER_EEVEE'
    except Exception as exc:                      # noqa: BLE001
        print("EEVEE unavailable, using workbench:", exc)
        scene.render.engine = 'BLENDER_WORKBENCH'
    try:
        scene.render.resolution_x = 1280
        scene.render.resolution_y = 720
        scene.render.resolution_percentage = 100
        scene.render.image_settings.file_format = 'PNG'
        scene.eevee.taa_render_samples = 16
    except Exception:                             # noqa: BLE001
        pass
    # world
    world = bpy.data.worlds.new("InkWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg is not None:
        bg.inputs[0].default_value = (0.035, 0.042, 0.065, 1.0)
        bg.inputs[1].default_value = 0.55
    scene.world = world
    # moon key + fill
    for nm, rot, en, col in (("KeyMoon", (0.85, 0.0, -0.55), 2.4, (0.72, 0.80, 1.0)),
                             ("Fill", (-0.6, 0.0, 0.9), 0.9, (0.55, 0.62, 0.85))):
        ld = bpy.data.lights.new(nm, 'SUN')
        ld.energy = en
        ld.color = col
        lo = bpy.data.objects.new(nm, ld)
        lo.rotation_euler = rot
        scene.collection.objects.link(lo)
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    for (name, loc, target, lens) in PREVIEW_VIEWS:
        cam.location = Vector(loc)
        d = Vector(target) - Vector(loc)
        cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
        cam_data.lens = lens
        cam_data.clip_start = 0.1
        cam_data.clip_end = 400.0
        scene.render.filepath = os.path.join(PREVIEW_DIR, name + ".png")
        try:
            bpy.ops.render.render(write_still=True)
            print("rendered", scene.render.filepath)
        except Exception as exc:                  # noqa: BLE001
            print("render failed for", name, exc)
            break
    # remove preview-only helpers so the saved .blend stays clean? (they are saved
    # before rendering, so the .blend on disk has no camera/lights)


def main():
    t0 = time.time()
    argv = sys.argv
    extra = argv[argv.index("--") + 1:] if "--" in argv else []
    do_render = "--render" in extra
    b, kit, tris, nmark = build_scene()
    print("==== ink_stair build ====")
    print("visual objects:", len(b.visual), " collision objects:", len(b.collision),
          " spinners:", len(b.spinners), " markers:", nmark, " tris:", tris)
    lights = [m for m in b.markers if m[0].startswith("MARKER_Light_")]
    kinds = {}
    for name, _pos, _ex in lights:
        k = name.split("_")[2]
        kinds[k] = kinds.get(k, 0) + 1
    print("light markers:", len(lights), kinds)
    for name, _pos, _ex in b.markers:
        if not name.startswith("MARKER_Light_"):
            print("  marker", name, tuple(round(v, 2) for v in _pos))
    export_all(b)
    print("blend:", OUT_BLEND, os.path.getsize(OUT_BLEND), "bytes")
    print("glb:  ", OUT_GLB, os.path.getsize(OUT_GLB), "bytes")
    print("build+export took %.1fs" % (time.time() - t0))
    if do_render:
        render_previews()
        print("previews done in %.1fs" % (time.time() - t0))


if __name__ == "__main__":
    main()
