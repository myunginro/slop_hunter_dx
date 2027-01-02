"""Reconstruct the project's Magnum or portrait Gaussian splats as colored GLB meshes.

Run Blender in background mode with -P tools/convert_splat_mesh.py -- magnum|head.
"""
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.kdtree import KDTree
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
INPUT = ROOT / "assets" / "3d_objects"
OUTPUT = ROOT / "assets" / "splat_meshes"


def read_splats(path, include_shapes=False):
    with path.open("rb") as file:
        columns = []
        count = 0
        in_vertex = False
        for raw_line in file:
            line = raw_line.decode("ascii").split()
            if not line:
                continue
            if line[0] == "format" and line[1] != "binary_little_endian":
                raise ValueError("This converter expects a binary little-endian PLY")
            if line[0] == "element":
                in_vertex = line[1] == "vertex"
                if in_vertex:
                    count = int(line[2])
            elif line[0] == "property" and in_vertex:
                descriptor, field = line[1:]
                columns.append((field, {"float": "<f4", "uchar": "u1"}[descriptor]))
            elif line[0] == "end_header":
                break
        values = np.fromfile(file, dtype=np.dtype(columns), count=count)
    positions = np.column_stack([values[axis] for axis in "xyz"])
    rgb = np.clip(
        .5 + .28209479 * np.column_stack([values[f"f_dc_{i}"] for i in range(3)]), 0, 1
    )
    opacity = 1 / (1 + np.exp(-np.clip(values["opacity"], -50, 50)))
    if include_shapes:
        scales = np.exp(np.column_stack([values[f"scale_{i}"] for i in range(3)]))
        rotations = np.column_stack([values[f"rot_{i}"] for i in range(4)])
        return positions, rgb, opacity, scales, rotations
    return positions, rgb, opacity


def smooth(grid):
    field = grid.astype(np.float32)
    for axis in range(3):
        field = (
            np.roll(field, -2, axis) + 4 * np.roll(field, -1, axis)
            + 6 * field + 4 * np.roll(field, 1, axis) + np.roll(field, 2, axis)
        ) / 16
    return field


def volume(points, resolution, closing_radius):
    minimum = points.min(axis=0)
    spacing = float(np.ptp(points, axis=0).max()) / resolution
    origin = minimum - 6 * spacing
    voxels = np.rint((points - origin) / spacing).astype(np.int32)
    seed = np.zeros(tuple(voxels.max(axis=0) + 7), dtype=bool)
    seed[tuple(voxels.T)] = True
    # Close small gaps in the splat centers before filling the object's interior.
    support = seed.copy()
    for axis in range(3):
        support |= np.roll(seed, 1, axis) | np.roll(seed, -1, axis)
    support = smooth(support) > .075
    solid = np.ones_like(support)
    for axis in range(3):
        low = np.maximum.accumulate(support, axis=axis)
        high = np.flip(np.maximum.accumulate(np.flip(support, axis), axis=axis), axis)
        solid &= low & high
    for axis in range(3):
        solid = np.logical_or.reduce([np.roll(solid, shift, axis)
                                      for shift in range(-closing_radius, closing_radius + 1)])
    for axis in range(3):
        solid = np.logical_and.reduce([np.roll(solid, shift, axis)
                                       for shift in range(-closing_radius, closing_radius + 1)])
    return smooth(solid), origin, spacing


def surface(field, threshold):
    dims = np.array(field.shape) - 1
    crossing_count = np.zeros(tuple(dims), dtype=np.uint8)
    crossing_sum = np.zeros((*dims, 3), dtype=np.float32)
    for axis in range(3):
        other = [i for i in range(3) if i != axis]
        for a, b in ((0, 0), (1, 0), (0, 1), (1, 1)):
            start = [0, 0, 0]
            start[other[0]], start[other[1]] = a, b
            end = start.copy()
            end[axis] = 1
            v0 = field[tuple(slice(n, n + length) for n, length in zip(start, dims))]
            v1 = field[tuple(slice(n, n + length) for n, length in zip(end, dims))]
            mixed = np.nonzero((v0 >= threshold) != (v1 >= threshold))
            crossing_count[mixed] += 1
            t = (threshold - v0[mixed]) / (v1[mixed] - v0[mixed])
            crossing_sum[mixed] += start
            crossing_sum[(*mixed, axis)] += t

    used = np.nonzero(crossing_count)
    vertices = np.column_stack(used) + crossing_sum[used] / crossing_count[used][:, None]
    ids = np.full(tuple(dims), -1, dtype=np.int32)
    ids[used] = np.arange(len(vertices), dtype=np.int32)
    faces = []
    inside = field >= threshold
    for axis in range(3):
        # Each sign-changing grid edge links four neighboring cell vertices.
        field_rotated = np.moveaxis(inside, axis, 0)
        chart = np.moveaxis(ids, axis, 0)
        start = field_rotated[:-1, 1:-1, 1:-1]
        end = field_rotated[1:, 1:-1, 1:-1]
        x, y, z = np.nonzero(start != end)
        quad = np.column_stack((chart[x, y, z], chart[x, y + 1, z],
                                chart[x, y + 1, z + 1], chart[x, y, z + 1]))
        quad = quad[np.all(quad >= 0, axis=1)]
        faces.extend(quad.tolist())
    return vertices, faces


def remove_debris(data):
    work = bmesh.new()
    work.from_mesh(data)
    visited = set()
    pieces = []
    for root in work.verts:
        if root in visited:
            continue
        piece = [root]
        visited.add(root)
        for vert in piece:
            for edge in vert.link_edges:
                other = edge.other_vert(vert)
                if other not in visited:
                    visited.add(other)
                    piece.append(other)
        pieces.append(piece)
    largest = max(pieces, key=len)
    delete = [vert for piece in pieces if piece is not largest and len(piece) < len(largest) * .018
              for vert in piece]
    bmesh.ops.delete(work, geom=delete, context="VERTS")
    bmesh.ops.recalc_face_normals(work, faces=list(work.faces))
    work.to_mesh(data)
    work.free()


def paint(data, points, colors, opacity, spacing):
    kdt = KDTree(len(points))
    for i, point in enumerate(points):
        kdt.insert(point, i)
    kdt.balance()
    paint_layer = data.color_attributes.new(name="SplatColor", type="FLOAT_COLOR", domain="POINT")
    for vertex, pixel in zip(data.vertices, paint_layer.data):
        weights = []
        rgb = []
        for _, i, distance in kdt.find_n(vertex.co, 4):
            weights.append(opacity[i] / (distance + spacing * .3) ** 2)
            rgb.append(colors[i])
        color = np.average(rgb, weights=weights, axis=0)
        pixel.color_srgb = (*color, 1.0)


def convert(kind):
    is_head = kind == "head"
    positions, colors, opacity = read_splats(INPUT / ("gaussians.ply" if is_head else "magnum.ply"))
    # Place the head upright, and orient the pistol with the barrel along Blender +Y.
    matrix = np.eye(3) if is_head else np.array(
        [[-1, 0, 0], [0, 0, -1], [0, -1, 0]]
    )
    positions = positions @ matrix.T
    visible = opacity > (.105 if is_head else .24)
    points = positions[visible]
    colors = colors[visible]
    opacity = opacity[visible]
    print("Cloud used", len(points), points.min(0), points.max(0), flush=True)
    field, origin, spacing = volume(points, 172 if is_head else 220, 3 if is_head else 2)
    vertices, faces = surface(field, .52)
    print("Surface", len(vertices), len(faces), flush=True)
    mesh = bpy.data.meshes.new("Reconstructed splat surface")
    mesh.from_pydata((vertices * spacing + origin).tolist(), [], faces)
    mesh.update()
    remove_debris(mesh)
    paint(mesh, points, colors, opacity, spacing)
    for face in mesh.polygons:
        face.use_smooth = True
    minimum = np.array([min(v.co[i] for v in mesh.vertices) for i in range(3)])
    maximum = np.array([max(v.co[i] for v in mesh.vertices) for i in range(3)])
    center = (minimum + maximum) / 2
    scale = (.25 if is_head else .55) / (maximum[2 if is_head else 1] - minimum[2 if is_head else 1])
    for vert in mesh.vertices:
        vert.co = Vector((np.asarray(vert.co) - center) * scale)
    obj = bpy.data.objects.new("SplatHead" if is_head else "SplatMagnum", mesh)
    bpy.context.collection.objects.link(obj)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    material = bpy.data.materials.new("Reconstructed splat color")
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .72 if is_head else .48
    color = material.node_tree.nodes.new("ShaderNodeVertexColor")
    color.layer_name = "SplatColor"
    material.node_tree.links.new(color.outputs["Color"], shader.inputs["Base Color"])
    mesh.materials.append(material)
    decimate = obj.modifiers.new("Reduce game mesh triangles", "DECIMATE")
    decimate.ratio = min(1.0, (42000 if is_head else 29000) / max(1, len(mesh.polygons) * 2))
    OUTPUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT / f"{kind}_reconstructed.glb"),
                              export_format="GLB", export_apply=True, use_selection=True,
                              export_vertex_color="ACTIVE")


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    convert(sys.argv[sys.argv.index("--") + 1])
