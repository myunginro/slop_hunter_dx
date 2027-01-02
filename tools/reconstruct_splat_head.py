"""Build a standalone polygon head and appearance from gaussians.ply in Blender."""
from pathlib import Path
import math
from tempfile import TemporaryDirectory

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import numpy as np

# Blender's -P launcher does not always add the script directory to the import path.
import sys
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from convert_splat_mesh import INPUT, OUTPUT, paint, read_splats, remove_debris, smooth, surface


def rotation_matrices(quaternions):
    w, x, y, z = (quaternions / np.linalg.norm(quaternions, axis=1, keepdims=True)).T
    return np.column_stack((
        1 - 2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w),
        2*(x*y+z*w), 1 - 2*(x*x+z*z), 2*(y*z-x*w),
        2*(x*z-y*w), 2*(y*z+x*w), 1 - 2*(x*x+y*y),
    )).reshape(-1, 3, 3)


def density_grid(points, scales, rotations, opacity, resolution):
    spacing = np.ptp(points, axis=0).max() / resolution
    origin = points.min(axis=0) - 14 * spacing
    grid_points = ((points - origin) / spacing).astype(np.float32)
    centers = np.rint(grid_points).astype(np.int32)
    radii = np.clip(scales / spacing, .48, 3.2)
    extent = np.ceil(2.55 * radii.max(axis=1) + .5).astype(np.int32)
    optical_strength = -np.log1p(-np.minimum(opacity, .98))
    matrices = rotation_matrices(rotations)
    grid = np.zeros(tuple(centers.max(axis=0) + 15), dtype=np.float32)
    for radius in np.unique(extent):
        matches = np.flatnonzero(extent == radius)
        delta = np.indices((2*radius+1,) * 3, dtype=np.int32).reshape(3, -1).T - radius
        for start in range(0, len(matches), 128):
            group = matches[start:start+128]
            blocks = centers[group, None, :] + delta
            offsets = blocks.astype(np.float32) - grid_points[group, None, :]
            aligned = np.einsum("bni,bij->bnj", offsets, matrices[group]) / radii[group, None, :]
            squared = np.sum(aligned ** 2, axis=2)
            support = squared < 2.55 ** 2
            strength = np.exp(-.5 * squared) * optical_strength[group, None]
            np.add.at(grid, tuple(blocks[support].T), strength[support])
    return grid, origin, spacing


def close_surface(grid):
    support = grid > .138
    solid = support.copy()
    for axis in range(3):
        expanded = np.logical_or.reduce([np.roll(solid, shift, axis) for shift in range(-3, 4)])
        solid = np.logical_and.reduce([np.roll(expanded, shift, axis) for shift in range(-3, 4)])
    # Fill only where the surface brackets the same voxel from every principal axis.
    interior = np.ones_like(solid)
    for axis in range(3):
        front = np.maximum.accumulate(solid, axis=axis)
        back = np.flip(np.maximum.accumulate(np.flip(solid, axis), axis=axis), axis)
        interior &= front & back
    return smooth(solid | interior)


def render_views(scene, splat, samples, directory):
    bpy.ops.object.camera_add()
    camera = bpy.context.object
    scene.camera = camera
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 2.35
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 5
    scene.render.resolution_x = scene.render.resolution_y = 620
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    center = Vector((0, 0, -.025))
    views = []
    for i, (azimuth, elevation) in enumerate(samples):
        azimuth = math.radians(azimuth)
        elevation = math.radians(elevation)
        eye = Vector((math.sin(azimuth)*math.cos(elevation),
                      -math.cos(azimuth)*math.cos(elevation), math.sin(elevation)))
        camera.location = center + eye * 4
        camera.rotation_euler = (-eye).to_track_quat("-Z", "Y").to_euler()
        path = Path(directory) / f"view-{i}.png"
        scene.render.filepath = str(path)
        bpy.ops.render.render(write_still=True)
        frame = bpy.data.images.load(str(path))
        buf = np.empty((620, 620, 4), dtype=np.float32)
        frame.pixels.foreach_get(buf.ravel())
        bpy.data.images.remove(frame)
        basis = camera.rotation_euler.to_matrix()
        views.append((buf, eye, np.asarray(basis.col[0]), np.asarray(basis.col[1])))
    splat.hide_render = True
    return views


def project(points, right, up):
    delta = points - np.array([0, 0, -.025])
    u = ((delta @ right) / 2.35 + .5) * 620
    v = ((delta @ up) / 2.35 + .5) * 620
    return np.clip(u.astype(int), 0, 619), np.clip(v.astype(int), 0, 619)


def scalp_silhouette(field, origin, spacing, views):
    rows = np.arange(field.shape[2])
    rows = rows[(origin[2] + rows * spacing) > .29]
    grid = np.moveaxis(np.indices((*field.shape[:2], len(rows)), dtype=np.int32), 0, -1)
    grid[..., 2] = rows
    points = grid.reshape(-1, 3) * spacing + origin
    hull = np.ones(len(points), dtype=bool)
    for rgba, _, right, up in views:
        # Close tiny breaks in the raster mask before intersecting view silhouettes.
        mask = rgba[:, :, 3] > .63
        for axis in range(2):
            expanded = np.logical_or.reduce([np.roll(mask, n, axis) for n in range(-3, 4)])
            mask = np.logical_and.reduce([np.roll(expanded, n, axis) for n in range(-3, 4)])
        indices = np.flatnonzero(hull)
        u, v = project(points[indices], right, up)
        hull[indices] &= mask[v, u]
    support = np.zeros(field.shape, dtype=np.float32)
    mask = hull.reshape((*field.shape[:2], len(rows)))
    # Fade the support into the reconstructed forehead, where density is reliable.
    fade = np.clip(((origin[2] + rows * spacing) - .29) / .13, 0, 1)
    support[:, :, rows] = mask * fade
    supported = np.maximum(field, smooth(support))
    occupied = supported >= .53
    # Stitch the thin horizontal gaps where the scalp is bracketed above and below.
    below = np.maximum.accumulate(occupied, axis=2)
    above = np.flip(np.maximum.accumulate(np.flip(occupied, axis=2), axis=2), axis=2)
    scalp = (below & above)[:, :, rows]
    for axis in (0, 1):
        spread = np.logical_or.reduce([np.roll(scalp, n, axis) for n in range(-3, 4)])
        scalp = np.logical_and.reduce([np.roll(spread, n, axis) for n in range(-3, 4)])
    bridge = np.zeros_like(supported)
    bridge[:, :, rows] = scalp
    return np.maximum(supported, smooth(bridge))


def sample_colors(mesh, views):
    geometry = mesh.data
    points = np.asarray([v.co for v in geometry.vertices], dtype=np.float32)
    normals = np.asarray([v.normal for v in geometry.vertices], dtype=np.float32)
    colors = geometry.color_attributes["SplatColor"]
    fallback = np.asarray([c.color_srgb[:3] for c in colors.data], dtype=np.float32)
    total = np.zeros_like(fallback)
    weights = np.zeros(len(points), dtype=np.float32)
    tree = BVHTree.FromObject(mesh, bpy.context.evaluated_depsgraph_get())
    for buf, eye, right, up in views:
        incidence = normals @ np.array(eye)
        selected = np.flatnonzero(incidence > .23)
        u, v = project(points[selected], right, up)
        px = buf[v, u]
        screened = np.flatnonzero(px[:, 3] > .91)
        visible = []
        for j in screened:
            point = points[selected[j]]
            _, _, _, distance = tree.ray_cast(Vector(point) + eye*2.8, -eye, 2.83)
            if distance is None or distance >= 2.77:
                visible.append(j)
        screened = np.asarray(visible, dtype=np.int32)
        selected = selected[screened]
        weight = incidence[selected] ** 4
        total[selected] += px[screened, :3] * weight[:, None]
        weights[selected] += weight
    valid = weights > .01
    fallback[valid] = fallback[valid] * .18 + total[valid] / weights[valid, None] * .82
    for color, rgb in zip(colors.data, fallback):
        color.color_srgb = (*rgb, 1.0)
    print("Rendered splat color transferred to", np.count_nonzero(valid), "vertices", flush=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    source = INPUT / "gaussians.ply"
    points, rgb, opacity, scales, rotations = read_splats(source, include_shapes=True)
    keep = (opacity > .075) & (np.max(scales, axis=1) < .15)
    points, rgb, opacity, scales, rotations = [a[keep] for a in (points, rgb, opacity, scales, rotations)]
    bpy.ops.wm.ply_import(filepath=str(source))
    splat = next(obj for obj in bpy.context.selected_objects if obj.type == "POINTCLOUD")
    with TemporaryDirectory(prefix="slop-native-head-") as directory:
        views = render_views(bpy.context.scene, splat,
                             [(0, 0), (40, 3), (-40, 3), (100, 5), (-100, 5),
                              (180, 0), (0, 65)], directory)

    density, origin, spacing = density_grid(points, scales, rotations, opacity, 205)
    field = scalp_silhouette(close_surface(density), origin, spacing, views)
    vertices, faces = surface(field, .53)
    data = bpy.data.meshes.new("Connected splat surface")
    data.from_pydata((vertices * spacing + origin).tolist(), [], faces)
    data.update()
    remove_debris(data)
    obj = bpy.data.objects.new("Standalone Splat Head", data)
    bpy.context.scene.collection.objects.link(obj)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    simplify = obj.modifiers.new("Preview triangle budget", "DECIMATE")
    simplify.ratio = min(1.0, 48000 / (len(data.polygons) * 2))
    bpy.ops.object.modifier_apply(modifier=simplify.name)
    data = obj.data
    data.validate(clean_customdata=False)
    data.update()
    for face in data.polygons:
        face.use_smooth = True
    paint(data, points, rgb, opacity, spacing)
    print("Reconstructed", len(data.vertices), "vertices", flush=True)

    sample_colors(obj, views)

    bounds = np.asarray([v.co for v in data.vertices])
    low, high = bounds.min(axis=0), bounds.max(axis=0)
    center = (low + high) * .5
    scale = .25 / (high[2] - low[2])
    for vertex in data.vertices:
        vertex.co = Vector((np.asarray(vertex.co) - center) * scale)
    mat = bpy.data.materials.new("Projected splat color")
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .73
    color = mat.node_tree.nodes.new("ShaderNodeVertexColor")
    color.layer_name = "SplatColor"
    mat.node_tree.links.new(color.outputs["Color"], shader.inputs["Base Color"])
    data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    OUTPUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT / "head_direct.glb"), export_format="GLB",
                              use_selection=True, export_vertex_color="ACTIVE")


if __name__ == "__main__":
    main()
