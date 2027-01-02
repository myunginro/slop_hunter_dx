"""Export the Gun_4 preview from Yotamu-Mesh's 12 Sci-Fi Weapons Asset Pack.

Open the downloaded blend in background mode with --disable-autoexec and run this
script. The preview is for local use and the source archive stays separate.
"""
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

OUT = Path(__file__).resolve().parents[1] / "assets" / "arsenal" / "local"
ORIGINAL = OUT.parent / "source" / "arsenal.blend"
# Component IDs are the minimum vertex index of each island in CGTrader asset 6964117.
MAGAZINE = 1894
SLIDE = {
    0, 1926, 1934, 1942, 1950, 1958, 2000, 2430, 2446, 2454, 2504,
    2554, 2604, 2620, 2624, 2628, 3008, 3174,
}
SCALE = 2.5
OFFSET = Vector((-.00025 * SCALE, .290, -.2475))


def node(name, parent=None, at=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = at
    return obj


def component_ids(bm):
    ids = {}
    for vertex in bm.verts:
        if vertex not in ids:
            ids[vertex] = vertex.index
            todo = [vertex]
            while todo:
                current = todo.pop()
                for edge in current.link_edges:
                    neighbor = edge.other_vert(current)
                    if neighbor not in ids:
                        ids[neighbor] = vertex.index
                        todo.append(neighbor)
    return ids


def split(body, parent, name, keep):
    mesh = body.data.copy()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    ids = component_ids(bm)
    removed = [vertex for vertex, island in ids.items() if not keep(island)]
    bmesh.ops.delete(bm, geom=removed, context="VERTS")
    bm.to_mesh(mesh)
    bm.free()
    mesh.transform(Matrix.Translation(OFFSET - parent.location) @ Matrix.Scale(SCALE, 4))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    return obj


body = bpy.data.objects["Gun_4"]
root = node("W02")
slide = node("Actuator02", root)
magazine = node("Magazine", root, OFFSET + Vector((0, -.065, .025)) * SCALE)
node("MagnumMuzzle", root, OFFSET + Vector((0, .110, .173)) * SCALE)
split(body, root, "Receiver and fixed barrel", lambda i: i != MAGAZINE and i not in SLIDE)
split(body, slide, "Slide and sights", lambda i: i in SLIDE)
split(body, magazine, "Magazine", lambda i: i == MAGAZINE)

for trigger in body.children:
    copy = trigger.copy()
    copy.data = trigger.data.copy()
    bpy.context.collection.objects.link(copy)
    copy.parent = root
    relative = body.matrix_world.inverted() @ trigger.matrix_world
    copy.matrix_parent_inverse = Matrix.Identity(4)
    copy.matrix_basis = Matrix.Translation(OFFSET) @ Matrix.Scale(SCALE, 4) @ relative

with bpy.data.libraries.load(str(ORIGINAL)) as (source, target):
    target.objects = [name for name in source.objects if name in ("ReloadHand", "Reload glove") or name.startswith("Glove ")]
hand = next(obj for obj in target.objects if obj.name == "ReloadHand")
hand.parent = root
for obj in target.objects:
    bpy.context.collection.objects.link(obj)

bpy.ops.object.select_all(action="DESELECT")
for obj in [root, *root.children_recursive]:
    obj.select_set(True)
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(OUT / "cgtrader_pistol.glb"), export_format="GLB",
                          use_selection=True, export_extras=False)
