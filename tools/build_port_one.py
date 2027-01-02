"""Build the editable Port One controller and export its Godot viewmodel."""
import math
from pathlib import Path

import bpy

OUT = Path(__file__).resolve().parents[1] / "assets" / "port_one"
bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, rgb, roughness=0.45):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*rgb, 1)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = mat.diffuse_color
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def part(name, pos, size, mat, bevel=0.015, round_part=False, yaw=0):
    if round_part:
        bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.5, depth=1, location=pos)
    else:
        bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
    obj = bpy.context.object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.z = yaw
    obj.data.materials.append(mat)
    edge = obj.modifiers.new("Molded edges", "BEVEL")
    edge.width = bevel
    edge.segments = 3
    obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
    return obj


indigo = material("Indigo plastic", (.15, .09, .37))
base = material("Lower shell", (.07, .04, .19))
rubber = material("Charcoal rubber", (.026, .028, .038), .72)
grey = material("Warm grey", (.51, .51, .58))
green = material("Jade", (.045, .66, .34))
red = material("Coral", (.72, .075, .10))
gold = material("Lemon", (.92, .63, .055))

def shell(name, outline, low, high, mat, bevel, scale=1.0):
    count = len(outline)
    vertices = [(x * scale, y, z) for z in (low, high) for x, y in outline]
    faces = [tuple(reversed(range(count))), tuple(range(count, 2 * count))]
    for index in range(count):
        next_index = (index + 1) % count
        faces.append((index, next_index, next_index + count, index + count))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(mat)
    edge = obj.modifiers.new("Rounded molding", "BEVEL")
    edge.width = bevel
    edge.segments = 4
    obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")


# Continuous twin-grip outline with a recessed waist and rounded shoulders.
right = [
    (0, -.069), (.066, -.075), (.124, -.092), (.157, -.142),
    (.184, -.204), (.217, -.242), (.258, -.248), (.292, -.231),
    (.313, -.192), (.320, -.139), (.316, -.071), (.305, -.005),
    (.315, .068), (.308, .135), (.282, .185), (.242, .218),
    (.191, .227), (.138, .213), (.080, .202), (0, .208),
]
outline = right + [(-x, y) for x, y in reversed(right[1:-1])]
shell("LowerShell", outline, -.083, .014, base, .037, .985)
shell("FaceShell", outline, .005, .090, indigo, .034)
for side in (-1, 1):
    part("Shoulder", (side * .216, .202, .045), (.143, .090, .064),
         grey, .028, yaw=-side * .23)

part("StickWell", (-.171, .095, .086), (.137, .137, .023), base, .008, True)
stick = part("MainStick", (-.171, .095, .096), (.045, .045, .061), rubber, .008, True)
cap = part("StickCap", (-.171, .095, .132), (.097, .097, .036), grey, .011, True)
cap.parent = stick
cap.matrix_parent_inverse = stick.matrix_world.inverted()
for name, x, y, diameter, mat in (
    ("ButtonA", .176, .092, .089, green),
    ("ButtonB", .096, .048, .053, red),
    ("ButtonX", .249, .129, .044, grey),
    ("ButtonY", .159, .166, .047, grey),
    ("Start", 0, .105, .033, grey),
    ("CStick", .112, -.024, .063, gold),
):
    width = diameter * .74 if name == "ButtonX" else diameter
    depth = diameter * 1.35 if name == "ButtonX" else diameter
    width *= 1.44 if name == "ButtonY" else 1.0
    part(name, (x, y, .097), (width, depth, .032), mat, .011, True,
         yaw=.40 if name == "ButtonY" else -.30 if name == "ButtonX" else 0)
part("DpadHorizontal", (-.117, -.025, .093), (.093, .031, .022), grey, .005)
part("DpadVertical", (-.117, -.025, .094), (.031, .093, .024), grey, .005)
part("CableBoot", (0, .243, .012), (.072, .088, .061), rubber, .015)
for index in range(3):
    part("BootRib", (0, .226 + .016 * index, .013), (.075, .007, .064), rubber, .003)
part("CablePlug", (0, 0, 0), (.075, .107, .063), rubber, .013)

# A compact mitten silhouette closes around the plug during the smash.
grab = part("CordGrab", (0, 0, 0), (.17, .205, .127), base, .040)
for index in range(4):
    finger = part("Finger", ((index - 1.5) * .032, .064, .053),
                  (.040, .096, .072), rubber, .017)
    finger.parent = grab
thumb = part("Thumb", (-.074, .022, .049), (.065, .093, .080), base, .024, yaw=-.38)
thumb.parent = grab

bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "source" / "port_one.blend"))
bpy.ops.export_scene.gltf(filepath=str(OUT / "port_one.glb"), export_format="GLB")
