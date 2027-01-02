"""Fit the detailed head to the matching body from assets/3d_objects."""
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets" / "3d_objects"
OUTPUT = ROOT / "assets" / "human" / "combined_preview.glb"
BODY_CUT = .3485
HEAD_CUT = -.386
HEAD_SCALE = .174
COLLAR_OVERLAP = .0013
HEIGHT = 1.75


def load(name):
    bpy.ops.import_scene.gltf(filepath=str(SOURCE / f"{name}.glb"))
    mesh = next(o for o in bpy.context.selected_objects if o.type == "MESH")
    mesh.data.transform(mesh.matrix_world)
    mesh.parent = None
    mesh.matrix_world = Matrix.Identity(4)
    mesh.name = "Detailed head" if name == "head" else "Body"
    return mesh


def trim(obj, height, keep_upper):
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    bmesh.ops.remove_doubles(mesh, verts=list(mesh.verts), dist=.000015)
    result = bmesh.ops.bisect_plane(
        mesh, geom=[*mesh.verts, *mesh.edges, *mesh.faces], dist=.000015,
        plane_co=(0, 0, height), plane_no=(0, 0, 1),
        clear_inner=keep_upper, clear_outer=not keep_upper,
    )
    rim = [(edge.verts[0].co.xy.copy(), edge.verts[1].co.xy.copy())
           for edge in result["geom_cut"]
           if isinstance(edge, bmesh.types.BMEdge) and edge.is_valid and edge.is_boundary]
    mesh.to_mesh(obj.data)
    mesh.free()
    obj.data.update()
    return rim


def matching_radius(origin, direction, rim, default):
    best = 0.0
    for a, b in rim:
        edge = b - a
        offset = a - origin
        cross = direction.cross(edge)
        if abs(cross) < 1e-8:
            continue
        distance = offset.cross(edge) / cross
        fraction = offset.cross(direction) / cross
        if distance > best and 0 <= fraction <= 1:
            best = distance
    return best if best > 0 else default


bpy.ops.wm.read_factory_settings(use_empty=True)
body = load("body")
head = load("head")
feet = min(v.co.z for v in body.data.vertices)
rim = trim(body, BODY_CUT, keep_upper=False)
trim(head, HEAD_CUT, keep_upper=True)
if not rim:
    raise ValueError("Couldn't locate the body's collar seam")
head_shift = Vector((.045, .011, BODY_CUT - COLLAR_OVERLAP - HEAD_CUT * HEAD_SCALE))
head.data.transform(Matrix.Translation(head_shift) @ Matrix.Scale(HEAD_SCALE, 4))

# Follow the body's actual collar contour at the seam, then blend back into
# the head's original shape without changing texture coordinates.
collar_center = Vector((.048, .031))
lower = BODY_CUT - COLLAR_OVERLAP
for vertex in head.data.vertices:
    weight = max(0.0, 1.0 - (vertex.co.z - lower) / .019)
    if weight == 0:
        continue
    delta = vertex.co.xy - collar_center
    if delta.length < 1e-6:
        continue
    direction = delta.normalized()
    radius = matching_radius(collar_center, direction, rim, delta.length)
    vertex.co.xy = collar_center + delta.lerp(direction * (radius - .00025), min(weight, 1.0))

top = max(v.co.z for v in head.data.vertices)
game_scale = Matrix.Scale(HEIGHT / (top - feet), 4) @ Matrix.Translation(Vector((0, 0, -feet)))
for obj, ratio in [(body, .22), (head, .29)]:
    obj.data.transform(game_scale)
    simplify = obj.modifiers.new("Preview mesh reduction", "DECIMATE")
    simplify.ratio = ratio

combined = bpy.data.objects.new("CombinedCharacter", None)
bpy.context.collection.objects.link(combined)
body.parent = combined
head.parent = combined
bpy.ops.object.select_all(action="DESELECT")
for obj in [combined, body, head]:
    obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", use_selection=True,
                          export_image_format="WEBP", export_apply=True)
