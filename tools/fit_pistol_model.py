"""Fit assets/3d_objects/pistol.glb to the existing Godot pistol rig."""
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets" / "3d_objects" / "pistol.glb"
OUTPUT = ROOT / "assets" / "arsenal" / "fitted_pistol.glb"
FIT = Matrix(((0, .54, 0, 0), (-.54, 0, 0, .295),
              (0, 0, .54, -.022), (0, 0, 0, 1)))

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(SOURCE))
source = next(obj for obj in bpy.context.scene.objects if obj.type == "MESH")
bpy.context.view_layer.objects.active = source
source.select_set(True)
source.data.transform(source.matrix_world)
source.parent = None
source.matrix_world = Matrix.Identity(4)

# The single textured mesh includes the upper and the magazine heel.
# Split at their existing visual seams and retain the original UVs.
slide_cut = (Vector((0, 0, .145)), Vector((0, 0, 1)))
magazine_cut = (Vector((.40, 0, -.250)), Vector((-.40, 0, 1)).normalized())


def pivot(name, parent=None, position=(0, 0, 0)):
    result = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(result)
    result.parent = parent
    result.location = position
    return result


interior = bpy.data.materials.new("Dark internal metal")
interior.use_nodes = True
shader = interior.node_tree.nodes.get("Principled BSDF")
shader.inputs["Base Color"].default_value = (.025, .029, .035, 1)
shader.inputs["Roughness"].default_value = .58
shader.inputs["Metallic"].default_value = .25


def extract(name, parent, cuts):
    mesh = source.data.copy()
    mesh.materials.append(interior)
    work = bmesh.new()
    work.from_mesh(mesh)
    bmesh.ops.remove_doubles(work, verts=list(work.verts), dist=.00004)
    for (point, normal), keep_upper in cuts:
        result = bmesh.ops.bisect_plane(
            work, geom=[*work.verts, *work.edges, *work.faces],
            dist=.00008, plane_co=point, plane_no=normal,
            clear_inner=keep_upper, clear_outer=not keep_upper,
        )
        seam = [item for item in result["geom_cut"]
                if isinstance(item, bmesh.types.BMEdge) and item.is_valid and item.is_boundary]
        for cap in bmesh.ops.holes_fill(work, edges=seam)["faces"]:
            cap.material_index = len(mesh.materials) - 1
            cap.smooth = False
    work.to_mesh(mesh)
    work.free()
    mesh.transform(Matrix.Translation(-parent.location) @ FIT)
    mesh.update()
    result = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(result)
    result.parent = parent
    # Reduce draw cost while keeping the authored texture and the major edges.
    simplify = result.modifiers.new("Game mesh reduction", "DECIMATE")
    simplify.ratio = .24
    return result


root = pivot("W02")
slide = pivot("Actuator02", root)
magazine = pivot("Magazine", root, FIT @ Vector((.382, 0, -.253)))
pivot("MagnumMuzzle", root, FIT @ Vector((-.512, 0, .202)))
pivot("PistolGripRight", root, FIT @ Vector((.362, .116, -.147)))
pivot("PistolGripLeft", root, FIT @ Vector((.323, -.118, -.178)))
extract("Textured pistol frame", root, [(slide_cut, False), (magazine_cut, True)])
extract("Textured pistol slide", slide, [(slide_cut, True)])
extract("Textured magazine heel", magazine, [(magazine_cut, False)])
# The inserted portion is hidden during the ready pose and revealed as the heel drops.
bpy.ops.mesh.primitive_cube_add(size=1)
insert = bpy.context.object
insert.name = "Magazine insert"
insert.parent = magazine
insert.location = (0, .015, .050)
insert.rotation_euler.x = -.24
insert.scale = (.059, .063, .135)
bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
insert.data.materials.append(interior)
edge = insert.modifiers.new("Magazine insert bevel", "BEVEL")
edge.width = .008
edge.segments = 2
bpy.ops.object.select_all(action="DESELECT")
for obj in [root, *root.children_recursive]:
    obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", use_selection=True,
                          export_image_format="WEBP", export_apply=True)
