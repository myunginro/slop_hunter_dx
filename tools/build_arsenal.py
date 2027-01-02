"""Build the editable first-person arsenal from the game's existing proportions.

Run Godot with --headless --script tools/export_weapon_parts.gd -- <parts.json>,
then run Blender with -b -P tools/build_arsenal.py -- <parts.json>.
"""
from array import array
import json
import math
from pathlib import Path
import sys

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

OUT = Path(__file__).resolve().parents[1] / "assets" / "arsenal"
CATALOG = json.loads(Path(sys.argv[sys.argv.index("--") + 1]).read_text())
bpy.ops.wm.read_factory_settings(use_empty=True)
AXES = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
DARK, STEEL, CREAM, RED, GOLD, WOOD, TEAL, BLUE = (
    "262631", "828b9c", "e4dccc", "b8393d", "e9bb46", "765037", "43bba6", "526ab1"
)
MATERIALS = {}


def material(color):
    if color not in MATERIALS:
        mat = bpy.data.materials.new(color.upper())
        rgb = [int(color[i:i + 2], 16) / 255 for i in (0, 2, 4)]
        linear = [c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in rgb]
        mat.diffuse_color = (*linear, 1)
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = mat.diffuse_color
        shader.inputs["Roughness"].default_value = .48
        MATERIALS[color] = mat
    return MATERIALS[color]


def piece(root, name, kind, size, pos, color, rotation=(0, 0, 0)):
    if kind == 0:
        bpy.ops.mesh.primitive_cube_add(size=1)
        dimensions = (size[0], size[2], size[1])
    elif kind == 1:
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=1, depth=1)
        dimensions = (size[0], size[0], size[1])
    else:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=.5)
        dimensions = (size[0], size[2], size[1])
    obj = bpy.context.object
    obj.name = name
    obj.parent = root
    obj.scale = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.location = AXES @ Vector(pos)
    angles = Euler(tuple(math.radians(a) for a in rotation), "YXZ")
    obj.rotation_euler = (AXES @ angles.to_matrix() @ AXES.transposed()).to_euler()
    obj.data.materials.append(material(color))
    if kind < 2:
        edge = obj.modifiers.new("Rounded edges", "BEVEL")
        edge.width = min(.027, min(dimensions) * .27)
        edge.segments = 2
        obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
    else:
        for face in obj.data.polygons:
            face.use_smooth = True
    return obj


def box(size, pos, color, rotation=(0, 0, 0)):
    return (0, size, pos, color, rotation)


def cyl(radius, height, pos, color, rotation=(0, 0, 0)):
    return (1, (radius, height, 0), pos, color, rotation)


def ball(size, pos, color):
    return (2, size, pos, color, (0, 0, 0))


FORWARD = (90, 0, 0)
STARTERS = {
    4: [
        box((.45, .118, .48), (0, .015, -.28), CREAM),
        box((.47, .041, .13), (0, .038, -.53), DARK),
        cyl(.172, .019, (0, .092, -.30), STEEL),
        cyl(.126, .022, (0, .104, -.30), BLUE),
        cyl(.039, .023, (0, .115, -.30), GOLD),
        box((.104, .204, .13), (0, -.119, -.056), DARK, (-14, 0, 0)),
        box((.073, .027, .018), (.148, .06, -.59), TEAL),
    ],
}

DETAILS = {
    5: [cyl(.076, .018, (-.13, .108, -.35), STEEL),
        *[cyl(.029, .03, (x, .115, -.27), c) for x, c in ((.15, RED), (.22, TEAL), (.0, CREAM))]],
    7: [box((.235, .074, .095), (0, .004, -.225), DARK),
        cyl(.05, .045, (0, .0, -.021), STEEL, FORWARD),
        *[box((.035, .049, .65), (x, .021, -.63), "d9fcff", (0, yaw, 0))
          for x, yaw in ((-.10, -5), (.10, 5))]],
    8: [ball((.113, .039, .28), (0, .006, -.422), STEEL),
        *[cyl(.018, .014, (0, 0, -.224 + i * .023), CREAM, FORWARD) for i in range(5)]],
    9: [*[cyl(r, .025, (0, .06, -.614), c, FORWARD)
          for r, c in ((.146, GOLD), (.112, DARK), (.049, TEAL))],
        *[box((.03, .01, .019), (x, .061, -.263), c) for x, c in ((-.1, TEAL), (-.05, GOLD), (0, RED))]],
    10: [box((.88, .024, .244), (0, .116, -.441), DARK),
         *[box((.043, .028, .039), (-.385 + x * .058, .137, -.352 - row * .057),
                CREAM if x < 11 else "aca796") for row in range(4) for x in range(14)]],
    11: [box((.113, .095, .016), (0, .071, -.252), "536441"),
         *[box((.021, .019, .01), (x * .027, -.03 - row * .023, -.248), DARK)
           for x in (-1, 0, 1) for row in range(4)], box((.037, .011, .008), (0, .126, -.263), STEEL)],
    12: [cyl(.053, .22, (0, 0, -.436), BLUE, FORWARD),
         box((.131, .071, .17), (0, .0, -.38), GOLD), box((.082, .17, .105), (0, -.09, -.09), TEAL)],
    13: [cyl(.128, .22, (0, .04, -.095), STEEL, FORWARD),
         cyl(.088, .022, (0, .04, -.77), DARK, FORWARD),
         box((.048, .124, .074), (0, .171, -.466), GOLD)],
    14: [*[box((.037, .087, .58), (x, .037, -.436), STEEL) for x in (-.075, .075)],
         *[box((.021, .075, .04), (0, .113, -.20 - i * .092), TEAL) for i in range(5)]],
    15: [box((.126, .18, .21), (0, -.101, -.32), "a86e3e"),
         box((.137, .071, .10), (0, .05, -.707), DARK),
         *[box((.149, .015, .031), (0, .084, -.265 + i * .057), STEEL) for i in range(4)]],
    16: [cyl(.146, .115, (0, 0, -.62), DARK, FORWARD),
         *[box((.042, .19, .49), (x, 0, -.34), STEEL) for x in (-.147, .147)],
         *[box((.023, .08, .042), (x, .041, -.633), GOLD) for x in (-.151, .151)]],
    17: [cyl(.081, .005, (-.053, 0, -.4), GOLD, (0, 0, 90)),
         cyl(.081, .005, (.053, 0, -.4), GOLD, (0, 0, 90))],
    18: [ball((.298, .032, .28), (.06, .04, -.13), CREAM),
         box((.054, .031, .09), (.064, .067, -.169), DARK),
         box((.07, .021, .05), (0, .05, -.9), GOLD)],
    19: [box((.21, .054, .20), (0, .122, -.119), DARK),
         *[box((.058, .037, .036), (0, y, -.31 - i * .052), STEEL, (23, 0, 0))
           for y in (-.076, .081) for i in range(12)]],
    20: [cyl(.062, .113, (0, .015, -.25), "6d507f"),
         cyl(.064, .014, (0, -.166, -.25), STEEL), box((.058, .036, .041), (-.12, .114, -.4), STEEL)],
    21: [box((.104, .071, .59), (0, .052, -.28), DARK),
         *[box((.30, .037, .045), (x, .046, z), STEEL, (0, yaw, 0))
           for x, z, yaw in ((-.26, -.48, 20), (.26, -.48, -20))]],
    22: [cyl(.038, .195, (0, 0, .038), RED, FORWARD),
         box((.086, .162, .012), (0, .055, -1.087), BLUE),
         cyl(.016, .012, (.016, .104, -1.116), STEEL, FORWARD)],
    23: [cyl(.053, .024, (0, .008, -.35), BLUE),
         *[cyl(.036, .012, (x, .023, z), STEEL) for x, z in ((0, -.48), (-.11, -.28), (.11, -.28))]],
    24: [box((.325, .252, .060), (0, .068, -.431), CREAM, (0, 0, -8)),
         box((.095, .251, .032), (.191, .079, -.51), BLUE),
         cyl(.027, .021, (.193, .079, -.528), GOLD, FORWARD)],
    25: [box((.43, .27, .026), (-.25, .28, -.498), "202d33"),
         *[box((.20 - i * .027, .014, .009), (-.34, .35 - .032 * i, -.479), TEAL)
           for i in range(5)],
         *[box((.033, .024, .034), (-.468 + i * .047, .061, -.36 - j * .054), CREAM)
           for i in range(10) for j in range(3)]],
    28: [*[cyl(.020, .014, (-.161 + i * .046, .134, -.194 - row * .046), STEEL)
           for i in range(8) for row in range(3)],
         *[box((.24 - .029 * i, .010, .008), (0, .32 - .029 * i, -.485 + i * .006), DARK)
           for i in range(4)]],
    29: [*[cyl(r, .002, (-.05, .142 + (i % 2) * .001, -.36), "343843")
           for i, r in enumerate((.171, .147, .125, .103, .08))],
         box((.062, .018, .053), (.22, .092, -.45), GOLD)],
    30: [cyl(.071, .011, (0, .04, -.524), STEEL, FORWARD),
         cyl(.048, .016, (0, .04, -.531), "406992", FORWARD),
         box((.062, .03, .042), (.129, .189, -.29), RED),
         box((.22, .012, .147), (0, -.096, -.40), CREAM),
         box((.178, .013, .108), (0, -.093, -.416), BLUE)],
    31: [*[box((.015, .355, .129), (x, -.044, -.55), "d6c9a8") for x in (-.158, .158)],
         box((.329, .026, .135), (0, .135, -.55), "b8aa8d"),
         box((.074, .105, .073), (.011, .177, -.56), GOLD, (0, 0, 11))],
    32: [*[box((.12 - i * .019, .009, .013), (-.062, .029 - i * .019, -.386), DARK, (-10, 8, 6))
           for i in range(4)], box((.041, .043, .012), (.084, .035, -.386), GOLD, (-10, 8, 6))],
    33: [box((.078, .077, .012), (0, .012, -.276), DARK),
         box((.057, .009, .012), (0, .023, -.267), TEAL),
         box((.045, .012, .012), (0, -.004, -.267), BLUE)],
}

def pipe(root, name, points, radius, color):
    path = bpy.data.curves.new(name, "CURVE")
    path.dimensions = "3D"
    path.resolution_u = 1
    path.bevel_depth = radius
    path.bevel_resolution = 2
    path.use_fill_caps = True
    spline = path.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for point, coords in zip(spline.points, points):
        point.co = (*(AXES @ Vector(coords)), 1)
    obj = bpy.data.objects.new(name, path)
    bpy.context.collection.objects.link(obj)
    obj.parent = root
    path.materials.append(material(color))
    dg = bpy.context.evaluated_depsgraph_get()
    tube = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    result = bpy.data.objects.new(name + " mesh", tube)
    bpy.context.collection.objects.link(result)
    result.parent = root
    bpy.data.objects.remove(obj, do_unlink=True)


def pickaxe(root):
    grip = (0, -.145, .008)
    eye = (0, .346, -.312)
    pipe(root, "Continuous ash handle", [grip, eye, (0, .405, -.353)], .036, WOOD)
    pipe(root, "Wrapped grip", [(0, -.155, .011), (0, -.006, -.090)], .043, DARK)

    # Both tips, the cutting edge and the socket are one continuous head.
    outline = [(-.392, -.082), (-.350, .014), (-.208, .070), (-.069, .086),
               (.079, .083), (.229, .045), (.367, -.059), (.399, -.124),
               (.316, -.097), (.203, -.037), (.081, -.021), (-.070, -.027),
               (-.220, -.048), (-.344, -.100)]
    vertices = [AXES @ Vector((x, eye[1] + y, eye[2] + z))
                for z in (.05, -.05) for x, y in outline]
    count = len(outline)
    faces = [tuple(reversed(range(count))), tuple(range(count, count * 2))]
    for i in range(count):
        j = (i + 1) % count
        faces.append((i, j, j + count, i + count))
    mesh = bpy.data.meshes.new("Forged pick head")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    head = bpy.data.objects.new("Forged pick head", mesh)
    bpy.context.collection.objects.link(head)
    head.parent = root
    mesh.materials.append(material(TEAL))
    bevel = head.modifiers.new("Forged bevel", "BEVEL")
    bevel.width = .018
    bevel.segments = 2
    head.modifiers.new("Face normals", "WEIGHTED_NORMAL")
    pipe(root, "Steel socket", [(0, .271, -.267), (0, .416, -.36)], .053, STEEL)


def folding_chair(root):
    # Seat and back share the same reference plane and sit inside one tube frame.
    inset = "496d64"
    rail = .238
    pipe(root, "Continuous outer frame", [
        (-rail, -.086, -.015), (-rail, .284, -.81), (-.224, .323, -.879),
        (-.190, .339, -.908), (.190, .339, -.908), (.224, .323, -.879),
        (rail, .284, -.81), (rail, -.086, -.015),
    ], .024, STEEL)
    for side in (-1, 1):
        x = side * .217
        pipe(root, "Folding leg", [(x, .10, -.432), (x, -.13, -.035)], .019, STEEL)
        pipe(root, "Rubber foot", [(x, -.127, -.041), (x, -.146, -.008)], .024, DARK)
        pipe(root, "Hinge pin", [(side * .196, .103, -.428),
                                  (side * .257, .103, -.428)], .030, DARK)
    pipe(root, "Lower leg brace", [(-.217, -.104, -.095), (.217, -.104, -.095)], .018, STEEL)
    pipe(root, "Seat brace", [(-rail, .027, -.266), (rail, .027, -.266)], .022, STEEL)
    pipe(root, "Back brace", [(-rail, .204, -.638), (rail, .204, -.638)], .020, STEEL)
    piece(root, "Padded seat", *box((.421, .066, .325), (0, .081, -.407), inset, (25, 0, 0)))
    piece(root, "Padded back", *box((.422, .057, .215), (0, .266, -.754), inset, (25, 0, 0)))


def machined_mesh(parent, name, points, faces, color, bevel):
    data = bpy.data.meshes.new(name)
    data.from_pydata([AXES @ Vector(point) for point in points], [], faces)
    data.update()
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(data)
    bm.free()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    data.materials.append(material(color))
    edge = obj.modifiers.new("Machined edge bevels", "BEVEL")
    edge.width = bevel
    edge.segments = 3
    obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
    return obj


def loft(parent, name, rings, color, bevel, capped=True):
    count = len(rings[0])
    faces = []
    for i in range(len(rings) - 1):
        for j in range(count):
            next_j = (j + 1) % count
            face = (i * count + j, i * count + next_j,
                    (i + 1) * count + next_j, (i + 1) * count + j)
            faces.append(face)
    if capped:
        end = (len(rings) - 1) * count
        faces.extend((tuple(reversed(range(count))), tuple(end + i for i in range(count))))
    return machined_mesh(parent, name, [point for ring in rings for point in ring], faces, color, bevel)


def side_profile(parent, name, outline, left, right, color, bevel=.006):
    return loft(parent, name, [[(x, y, z) for y, z in outline] for x in (left, right)], color, bevel)


def pivot(parent, name, at=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = AXES @ Vector(at)
    return obj


def magnum(root):
    alloy, blue_metal, frame, rubber, brass, bore = (
        "939da3", "4c555b", "343744", "252931", "cda86a", "11141c"
    )
    for color, metal, roughness in [
        (alloy, .56, .47), (blue_metal, .43, .52), (frame, .21, .44),
        (rubber, 0, .63), (brass, .4, .36), (bore, .19, .54),
    ]:
        shader = material(color).node_tree.nodes.get("Principled BSDF")
        shader.inputs["Metallic"].default_value = metal
        shader.inputs["Roughness"].default_value = roughness

    slide = pivot(root, "Actuator02")
    rings = []
    for z, half_width, low, high, shoulder in [
        (-.042, .070, .028, .126, .013),
        (-.065, .084, .026, .143, .014),
        (-.230, .087, .025, .143, .017),
        (-.282, .091, .023, .151, .020),
        (-.398, .105, .020, .213, .031),
        (-.456, .111, .022, .230, .030),
        (-.510, .111, .027, .230, .025),
        (-.545, .096, .037, .206, .017),
    ]:
        rings.append([(x, y, z) for x, y in [
            (-half_width + .012, low), (half_width - .012, low),
            (half_width, low + .020), (half_width, high - shoulder),
            (half_width - shoulder, high), (-half_width + shoulder, high),
            (-half_width, high - shoulder), (-half_width, low + .020),
        ]])
    loft(slide, "Low slide and swept muzzle shroud", rings, alloy, .0045)
    # A shallow recessed-color spine emphasizes the rising plane in the first-person view.
    side_profile(slide, "Pressed shroud spine", [
        (.151, -.276), (.212, -.393), (.230, -.455), (.230, -.511),
        (.236, -.505), (.236, -.455), (.220, -.393), (.157, -.276),
    ], -.031, .031, blue_metal, .0025)

    side_profile(root, "Sculpted lower receiver", [
        (.042, -.054), (.037, -.509), (-.002, -.507), (-.039, -.458),
        (-.053, -.271), (-.035, -.170), (-.043, -.100), (-.058, -.050),
        (-.030, -.026), (.014, -.025),
    ], -.070, .070, frame, .010)
    side_profile(root, "Tapered grip core", [
        (.031, -.067), (-.042, -.171), (-.073, -.150),
        (-.240, -.094), (-.251, .018), (-.203, .061), (-.092, .014),
    ], -.058, .058, frame, .011)
    side_profile(root, "Loop trigger guard", [
        (-.028, -.312), (-.066, -.302), (-.136, -.275), (-.150, -.240),
        (-.146, -.152), (-.108, -.127), (-.107, -.151), (-.122, -.161),
        (-.123, -.231), (-.113, -.250), (-.065, -.275), (-.041, -.280),
    ], -.042, .042, frame, .007)
    side_profile(root, "Sculpted trigger", [
        (-.042, -.215), (-.056, -.226), (-.083, -.224), (-.109, -.241),
        (-.111, -.218), (-.082, -.203), (-.057, -.205),
    ], -.014, .014, blue_metal, .004)

    def fit(label, outline, sign, inner, outer, color, bevel=.004):
        left, right = sorted((sign * inner, sign * outer))
        return side_profile(slide, label, outline, left, right, color, bevel)

    for sign in (-1, 1):
        left, right = sorted((sign * .051, sign * .064))
        side_profile(root, "Recessed stippled grip panel", [
            (-.074, -.139), (-.069, -.060), (-.099, -.005),
            (-.208, .031), (-.232, .002), (-.228, -.080), (-.162, -.108),
        ], left, right, rubber)
        for row in range(8):
            y = -.096 - row * .016
            z = -.114 + row * .008
            for column in range(4):
                pos = z + .014 + column * .020
                piece(root, "Grip stipple", *ball((.0055, .006, .008), (sign * .064, y, pos), frame))
        fit("Folded lower hem", [
            (.032, -.177), (.041, -.196), (.043, -.347),
            (.035, -.382), (.029, -.359), (.029, -.192),
        ], sign, .089, .096, blue_metal, .002)
        fit("Front shroud reinforcement", [
            (.077, -.420), (.141, -.441), (.155, -.504),
            (.128, -.529), (.067, -.505), (.056, -.466),
        ], sign, .094, .114, blue_metal, .003)
        for i in range(3):
            z = -.247 - i * .036
            fit("Pressed reinforcement rib", [
                (.074, z), (.125, z - .016), (.129, z - .027), (.076, z - .011),
            ], sign, .088, .097, alloy, .003)
        for z, y in ((-.452, .104), (-.500, .129)):
            piece(slide, "Shroud rivet", *cyl(.009, .006, (sign * .115, y, z),
                                              alloy, (0, 0, 90)))
        for i in range(6):
            z = -.090 - i * .011
            fit("Rear cocking serration", [
                (.061, z), (.118, z - .014), (.118, z - .021), (.061, z - .006),
            ], sign, .087, .093, blue_metal, .0019)
        for z, y in ((-.146, -.054), (-.405, -.010)):
            piece(root, "Flush frame fastener", *cyl(.010, .007, (sign * .069, y, z),
                                                     blue_metal, (0, 0, 90)))
            piece(root, "Fastener slot", *box((.0018, .003, .012), (sign * .073, y, z), bore))
        piece(slide, "Rear sight ear", *box((.020, .028, .043),
                                            (sign * .031, .152, -.081), frame))
        piece(slide, "Rear sight index", *ball((.008, .007, .004),
                                                (sign * .031, .160, -.059), brass))

    # Nested open rings give the muzzle a visible lip and a dark cavity.
    pivot(root, "MagnumMuzzle", (0, .105, -.594))
    muzzle = []
    muzzle_stations = [(-.535, .050), (-.554, .051), (-.574, .047),
                       (-.583, .043), (-.583, .034), (-.574, .031), (-.537, .031)]
    for z, radius in muzzle_stations:
        muzzle.append([(radius * math.cos(i * math.tau / 24),
                        .105 + radius * math.sin(i * math.tau / 24), z) for i in range(24)])
    loft(root, "Heavy recessed muzzle crown", muzzle + [muzzle[0]], blue_metal, .002, capped=False)
    piece(root, "Dark bore interior", *cyl(.031, .008, (0, .105, -.539), bore, FORWARD))
    piece(slide, "Front sight lug", *box((.032, .022, .042), (0, .241, -.486), frame))
    piece(slide, "Front sight index", *box((.007, .007, .017), (0, .255, -.486), brass))
    piece(root, "Underbarrel locator", *box((.038, .014, .054), (0, -.020, -.474), blue_metal))

    magazine = pivot(root, "Magazine", (0, -.241, -.035))
    side_profile(magazine, "Magazine insert", [
        (.012, -.050), (.146, -.075), (.162, -.056),
        (.146, .012), (.010, .047),
    ], -.042, .042, blue_metal)
    side_profile(magazine, "Flared magazine heel", [
        (.019, -.067), (.020, .052), (-.005, .065),
        (-.026, .045), (-.026, -.055), (-.010, -.076),
    ], -.063, .063, rubber, .007)
    piece(magazine, "Magazine heel stripe", *box((.064, .006, .011), (0, -.026, .015), brass))

    hand = pivot(root, "ReloadHand")
    piece(hand, "Reload glove", *ball((.135, .153, .10), (0, 0, 0), "3b4656"))
    for i in range(3):
        piece(hand, "Glove finger", *box((.032, .081, .044),
              (-.032 + i * .033, .040, -.034), DARK, (9, 0, -12)))
    piece(hand, "Glove thumb", *box((.047, .084, .046), (.057, .017, -.01), "515e71", (12, 0, 28)))


def shotgun_wood():
    walnut = material("68412a")
    walnut.name = "Boomstick walnut"
    graph = walnut.node_tree
    shader = graph.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .42
    grain = bpy.data.images.new("Boomstick walnut grain", width=512, height=128, alpha=False)
    pixels = array("f")
    for y in range(128):
        for x in range(512):
            u, v = x / 511, y / 127
            warped = v + .037 * math.sin(u * 12 + v * 7) + .018 * math.sin(u * 27 + v * 19)
            dark_lines = (0.5 + 0.5 * math.sin(warped * 143)) ** 9
            growth = math.sin(warped * 39) * .035 + math.sin(warped * 251) * .014
            tone = .214 + growth - dark_lines * .071
            pixels.extend((tone, tone * .49, tone * .255, 1.0))
    grain.pixels.foreach_set(pixels)
    grain.pack()
    texture = graph.nodes.new("ShaderNodeTexImage")
    texture.image = grain
    graph.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    return walnut


def map_wood(obj, walnut):
    obj.data.materials[0] = walnut
    uv = obj.data.uv_layers.new(name="Lengthwise grain")
    for loop in obj.data.loops:
        x, length, height = obj.data.vertices[loop.vertex_index].co
        uv.data[loop.index].uv = (length * 1.57, height * 2.3 + x * .44)


def twin_barrel(parent, label, x, center_y, stations, color):
    rings = []
    for z, radius in stations:
        rings.append([(x + radius * math.cos(i * math.tau / 24),
                       center_y + radius * math.sin(i * math.tau / 24), z) for i in range(24)])
    return loft(parent, label, rings + [rings[0]], color, .0014, capped=False)


def boomstick(root):
    blue, steel, brass, black = "313e4b", "64707a", "a17a42", "1d222a"
    for color, metallic, roughness in [
        (blue, .6, .29), (steel, .58, .38), (brass, .67, .33), (black, .18, .58),
    ]:
        shader = material(color).node_tree.nodes.get("Principled BSDF")
        shader.inputs["Metallic"].default_value = metallic
        shader.inputs["Roughness"].default_value = roughness
    walnut = shotgun_wood()

    stock = side_profile(root, "Walnut stock and wrist", [
        (.020, -.079), (.039, -.017), (.018, .068), (.017, .283),
        (-.007, .333), (-.173, .315), (-.172, .241), (-.122, .143),
        (-.146, .057), (-.090, -.014), (-.053, -.083),
    ], -.068, .068, WOOD, .026)
    map_wood(stock, walnut)
    side_profile(root, "Fitted recoil pad", [
        (.012, .316), (.018, .346), (-.004, .369),
        (-.174, .350), (-.183, .324), (-.166, .304),
    ], -.071, .071, black, .011)
    side_profile(root, "Stock spacer", [
        (.029, .308), (.020, .322), (-.174, .315), (-.174, .303),
    ], -.066, .066, brass, .003)
    side_profile(root, "Machined boxlock receiver", [
        (.115, -.252), (.114, -.109), (.086, -.051), (.049, -.032),
        (-.051, -.056), (-.070, -.107), (-.071, -.207), (-.042, -.252),
    ], -.103, .103, blue, .011)
    side_profile(root, "Trigger guard", [
        (-.047, -.181), (-.105, -.192), (-.145, -.161), (-.147, -.066),
        (-.117, -.035), (-.097, -.039), (-.101, -.061), (-.118, -.080),
        (-.118, -.148), (-.098, -.165), (-.068, -.159), (-.058, -.148),
    ], -.042, .042, black, .005)
    side_profile(root, "Twin crescent triggers", [
        (-.049, -.143), (-.082, -.148), (-.109, -.129), (-.102, -.110),
        (-.093, -.126), (-.066, -.127), (-.055, -.122),
    ], -.018, .018, brass, .004)
    piece(root, "Top release lever", *box((.041, .018, .103), (0, .109, -.100), steel, (3, 19, 0)))
    piece(root, "Safety tab", *box((.034, .014, .029), (0, .086, -.043), brass))
    for side in (-1, 1):
        left, right = sorted((side * .100, side * .106))
        side_profile(root, "Beveled brass receiver plate", [
            (.089, -.215), (.082, -.116), (.044, -.083), (-.023, -.104),
            (-.047, -.173), (-.032, -.214),
        ], left, right, brass, .004)
        for y, z in ((.025, -.116), (.035, -.197)):
            piece(root, "Blued plate screw", *cyl(.010, .006, (side * .108, y, z), blue, (0, 0, 90)))
            piece(root, "Screw slot", *box((.002, .002, .010), (side * .112, y, z), black))
        for row in range(4):
            for column in range(6 - row):
                y = -.033 - row * .012
                z = .013 + column * .012 + row * .006
                piece(root, "Wrist checker", *ball((.003, .007, .006), (side * .068, y, z), black))

    hinge = pivot(root, "Actuator03", (0, .045, -.247))
    for side in (-1, 1):
        x = .053 * side
        # All moving details use the break hinge as their origin.
        twin_barrel(hinge, "Tapered blued barrel", x, .017, [
            (.006, .052), (-.095, .050), (-.330, .039), (-.558, .036),
            (-.667, .038), (-.672, .032), (-.670, .027), (-.602, .027),
            (-.078, .029), (.006, .032),
        ], blue)
        twin_barrel(hinge, "Machined muzzle band", x, .017, [
            (-.646, .038), (-.651, .040), (-.669, .040), (-.672, .036), (-.666, .035),
        ], steel)
        twin_barrel(hinge, "Chamber rim", x, .017, [
            (.004, .050), (.014, .047), (.015, .035), (.005, .033),
        ], steel)
    side_profile(hinge, "Raised sight rib", [
        (.063, -.059), (.068, -.656), (.052, -.656), (.050, -.076),
    ], -.017, .017, steel, .003)
    for offset in range(9):
        piece(hinge, "Rib support", *box((.023, .016, .037),
              (0, .050, -.109 - offset * .058), blue))
    piece(hinge, "Brass front bead", *ball((.021, .021, .021), (0, .072, -.633), brass))
    forearm = side_profile(hinge, "Tapered walnut forearm", [
        (-.011, -.074), (-.001, -.143), (-.013, -.404),
        (-.035, -.444), (-.083, -.402), (-.100, -.248), (-.079, -.117),
    ], -.096, .096, WOOD, .021)
    map_wood(forearm, walnut)
    for side in (-1, 1):
        for row in range(3):
            for column in range(10):
                piece(hinge, "Forearm checker", *ball((.003, .006, .007),
                      (side * .095, -.028 - row * .012, -.168 - column * .018 - row * .009), black))

    shells = pivot(hinge, "ReloadShells")
    for index, side in enumerate((-1, 1)):
        shell = pivot(shells, f"ReloadShell{index + 1}", (.053 * side, .017, .011))
        piece(shell, "Shell hull", *cyl(.026, .095, (0, 0, -.051), "9b3034", FORWARD))
        piece(shell, "Brass shell head", *cyl(.029, .022, (0, 0, -.003), brass, FORWARD))
        piece(shell, "Primer", *cyl(.009, .003, (0, 0, .009), steel, FORWARD))


# Indices include the base parts followed by the details above.
MOVING = {
    4: [2, 3, 4], 5: [1, 2],
    7: [1, 2, 5, 6], 9: [4, 5, 6], 12: [4], 16: [1], 17: [0, 1, 2, 3, 4],
    18: [7], 19: list(range(4, 28)), 20: [3], 21: [2], 23: list(range(8)),
    25: [4], 28: [2, 3, 4, 7, 32, 33, 34, 35], 29: [1, 2, 3, 6, 7, 8, 9, 10],
    30: [9, 10],
}

for weapon_id, title, base_parts in CATALOG:
    root = bpy.data.objects.new(f"W{weapon_id:02}", None)
    root["Weapon"] = title
    bpy.context.collection.objects.link(root)
    if weapon_id == 0:
        pickaxe(root)
        continue
    if weapon_id == 2:
        magnum(root)
        continue
    if weapon_id == 3:
        boomstick(root)
        continue
    if weapon_id == 6:
        folding_chair(root)
        continue
    components = STARTERS.get(weapon_id, base_parts) + DETAILS.get(weapon_id, [])
    meshes = [piece(root, f"{title} {i + 1}", *component)
              for i, component in enumerate(components)]
    groups = {}
    if weapon_id in MOVING:
        groups[f"Actuator{weapon_id:02}"] = MOVING[weapon_id]
    for name, indices in groups.items():
        actuator = bpy.data.objects.new(name, None)
        bpy.context.collection.objects.link(actuator)
        actuator.parent = root
        actuator.location = meshes[indices[0]].location.copy()
        for i in indices:
            meshes[i].parent = actuator
            meshes[i].location -= actuator.location

bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "source" / "arsenal.blend"))
# Keep the source pieces editable and batch the exported rigid parts by material.
for parent_name in ("W02", "Actuator02", "Magazine", "ReloadHand", "W03", "Actuator03", "ReloadShell1", "ReloadShell2"):
    parent = bpy.data.objects[parent_name]
    batches = {}
    for obj in parent.children:
        if obj.type == "MESH":
            batches.setdefault(obj.data.materials[0].name, []).append(obj)
    for objects in batches.values():
        if len(objects) < 2:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            bpy.context.view_layer.objects.active = obj
            for modifier in list(obj.modifiers):
                bpy.ops.object.modifier_apply(modifier=modifier.name)
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.join()

bpy.ops.export_scene.gltf(filepath=str(OUT / "arsenal.glb"), export_format="GLB")
