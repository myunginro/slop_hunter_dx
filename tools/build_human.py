"""Generate the low-poly human, rigid limb pivots, and accessory sockets."""
from pathlib import Path

import bpy

OUT = Path(__file__).resolve().parents[1] / "assets" / "human"
bpy.ops.wm.read_factory_settings(use_empty=True)


def node(name, parent=None, at=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = at
    return obj


def mesh(name, parent, at, size, color, *, box=False, cloth=False):
    if box:
        bpy.ops.mesh.primitive_cube_add(size=1)
    else:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=.5)
    obj = bpy.context.object
    obj.name = name
    obj.parent = parent
    obj.location = at
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if box:
        bevel = obj.modifiers.new("Chamfer", "BEVEL")
        bevel.width = min(size) * .23
        bevel.segments = 1
        bpy.ops.object.modifier_apply(modifier=bevel.name)
    rgba = tuple(int(color[i:i + 2], 16) / 255 for i in (0, 2, 4)) + (float(cloth),)
    attr = obj.data.color_attributes.new(name="Palette", type="FLOAT_COLOR", domain="CORNER")
    for entry in attr.data:
        entry.color = rgba
    return obj


def combine(parent, name):
    parts = [obj for obj in parent.children if obj.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    parts[0].name = name


skin, hair, jeans, boot, ink = "cb916f", "362d34", "405064", "29313c", "24212a"
shirt = "6c9cb8"
root = node("Human")
torso = node("Torso", root, (0, 0, 1.04))
mesh("Chest", torso, (0, 0, .09), (.57, .31, .53), shirt, cloth=True)
mesh("Waist", torso, (0, 0, -.235), (.42, .26, .20), jeans, box=True)
mesh("Belt", torso, (0, 0, -.18), (.43, .278, .06), boot, box=True)
mesh("Buckle", torso, (0, .145, -.18), (.081, .018, .058), "a9afb2", box=True)
mesh("Collar", torso, (0, .015, .299), (.227, .226, .067), "ded6c7", box=True)
mesh("Neck", torso, (0, .007, .34), (.137, .144, .15), skin)
node("ChestSocket", torso, (0, .161, .12))
node("BackSocket", torso, (0, -.167, .10))
node("WaistSocket", torso, (0, 0, -.21))
combine(torso, "TorsoMesh")

head = node("Head", torso, (0, .002, .385))
mesh("Face", head, (0, .012, .121), (.305, .275, .326), skin)
mesh("Hair", head, (0, -.037, .215), (.318, .244, .161), hair)
mesh("Hairline", head, (-.058, .052, .218), (.196, .161, .102), hair)
mesh("Nose", head, (0, .149, .115), (.062, .052, .068), "d59a75")
mesh("Mouth", head, (0, .131, .057), (.088, .02, .016), "75494c", box=True)
for sign in (-1, 1):
    mesh("Ear", head, (sign * .144, .014, .117), (.064, .054, .083), skin)
    mesh("Eye", head, (sign * .060, .137, .156), (.044, .019, .025), ink, box=True)
    mesh("Brow", head, (sign * .063, .131, .185), (.063, .023, .013), hair, box=True)
hat = node("HeadSocket", head, (0, 0, .265))
node("FaceSocket", head, (0, .16, .14))
combine(head, "HeadMesh")

for side, sign in (("L", -1), ("R", 1)):
    shoulder = node("Arm" + side, torso, (sign * .243, 0, .26))
    mesh("Sleeve", shoulder, (sign * .055, 0, -.093), (.177, .196, .236), shirt, cloth=True)
    mesh("Upper arm", shoulder, (sign * .062, 0, -.227), (.116, .124, .174), skin)
    elbow = node("Elbow" + side, shoulder, (sign * .061, 0, -.279))
    mesh("Forearm", elbow, (0, 0, -.107), (.105, .120, .246), skin)
    mesh("Glove", elbow, (0, .013, -.239), (.115, .125, .123), boot)
    mesh("Thumb", elbow, (-sign * .045, .046, -.216), (.052, .062, .075), boot)
    node("Hand" + side + "Socket", elbow, (0, .032, -.229))
    combine(shoulder, "Arm" + side + "Mesh")
    combine(elbow, "Elbow" + side + "Mesh")

    hip = node("Leg" + side, root, (sign * .120, 0, .82))
    mesh("Thigh", hip, (0, 0, -.154), (.219, .254, .376), jeans)
    knee = node("Knee" + side, hip, (0, 0, -.361))
    mesh("Shin", knee, (0, -.011, -.162), (.174, .205, .368), jeans)
    mesh("Boot", knee, (0, .050, -.368), (.200, .313, .160), boot, box=True)
    mesh("Sole", knee, (0, .057, -.429), (.209, .321, .061), "aab2b1", box=True)
    node("Foot" + side + "Socket", knee, (0, .05, -.388))
    combine(hip, "Leg" + side + "Mesh")
    combine(knee, "Knee" + side + "Mesh")

helmet = node("EngineerHat", hat)
mesh("Hard hat shell", helmet, (0, 0, .032), (.368, .352, .201), "efad26")
mesh("Hard hat brim", helmet, (0, .053, -.022), (.383, .446, .040), "ffce4c")
mesh("Hard hat ridge", helmet, (0, 0, .10), (.064, .255, .091), "ffce4c", box=True)
combine(helmet, "EngineerHatMesh")

headset = node("ScammerHeadset", head)
mesh("Headset band", headset, (0, -.074, .222), (.35, .065, .141), ink)
mesh("Earpiece", headset, (.159, .015, .116), (.065, .10, .125), ink, box=True)
mesh("Boom", headset, (.137, .100, .074), (.027, .156, .028), ink, box=True)
mesh("Mic", headset, (.112, .173, .070), (.064, .05, .041), "59627b")
combine(headset, "ScammerHeadsetMesh")

halo = node("InfluencerRing", head)
import math

for i in range(16):
    angle = i * math.tau / 16
    mesh("Halo tube", halo, (.212 * math.cos(angle), -.125, .158 + .212 * math.sin(angle)),
         (.096, .061, .096), "fff1bc")
combine(halo, "InfluencerRingMesh")

bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "source" / "human.blend"))
bpy.ops.export_scene.gltf(filepath=str(OUT / "human.glb"), export_format="GLB",
                          export_vertex_color="ACTIVE", export_all_vertex_colors=False)
