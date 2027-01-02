"""Fit the CGTrader folded chair FBX to the game's Folding Chair viewmodel."""
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector

root_dir = Path(__file__).resolve().parents[1]
source = Path(sys.argv[sys.argv.index("--") + 1])
output = root_dir / "assets" / "arsenal" / "local" / "cgtrader_chair.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(source.resolve()))
folded = bpy.data.objects["folded"]
frame = folded.matrix_world.to_quaternion().to_matrix().inverted().to_4x4()
frame.translation = -(frame.to_3x3() @ folded.matrix_world.translation)
parts = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
points = [frame @ obj.matrix_world @ v.co for obj in parts for v in obj.data.vertices]
left, rear, bottom = (min(v[i] for v in points) for i in range(3))
right, front, top = (max(v[i] for v in points) for i in range(3))
center_x = (left + right) * .5
center_y = (rear + front) * .5
scale = .98 / (top - bottom)
# Put the feet at the grip and aim the chair back away from the camera.
rise = .48
axes = Matrix(((1, 0, 0, -center_x), (0, 0, 1, -bottom),
               (0, -1, rise, center_y - rise * bottom), (0, 0, 0, 1)))
fit = Matrix.Translation(Vector((0, -.025, -.048))) @ Matrix.Scale(scale, 4) @ axes @ frame

# The FBX points at procedural 3ds Max maps. Keep the original base colors
# and approximate its painted metal and rubber with portable PBR materials.
for material in {mat for obj in parts for mat in obj.data.materials if mat}:
    color = material.diffuse_color[:3]
    metal = max(color) > .12
    material.use_nodes = True
    material.node_tree.nodes.clear()
    surface = material.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
    surface.inputs["Base Color"].default_value = (*color, 1)
    surface.inputs["Metallic"].default_value = .34 if metal else 0.0
    surface.inputs["Roughness"].default_value = .40 if metal else .72
    out = material.node_tree.nodes.new("ShaderNodeOutputMaterial")
    material.node_tree.links.new(surface.outputs["BSDF"], out.inputs["Surface"])

bpy.ops.object.select_all(action="DESELECT")
for obj in parts:
    transform = fit @ obj.matrix_world
    obj.parent = None
    obj.matrix_parent_inverse = Matrix.Identity(4)
    obj.matrix_basis = Matrix.Identity(4)
    obj.data = obj.data.copy()
    obj.data.transform(transform)
    obj.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.join()
chair = bpy.context.object
chair.name = "VintageChairMesh"
root = bpy.data.objects.new("W06", None)
bpy.context.collection.objects.link(root)
chair.parent = root
root.select_set(True)
output.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", use_selection=True)
