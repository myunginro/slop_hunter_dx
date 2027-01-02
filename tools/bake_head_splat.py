"""Bake FaceLift appearance on the supplied UV-unwrapped head, using Blender 5.3."""
from pathlib import Path
from tempfile import TemporaryDirectory

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets" / "3d_objects"
OUTPUT = ROOT / "assets" / "human" / "head_splat_baked.glb"
SIZE = 1024
# Matching landmarks, measured on square orthographic renders.
FRONT = [
    ((230, 283), (241, 299)), ((251, 286), (264, 303)),
    ((325, 284), (327, 300)), ((354, 281), (352, 298)),
    ((287, 269), (291, 286)), ((289, 351), (294, 365)),
    ((276, 359), (281, 377)), ((305, 356), (307, 373)),
    ((262, 386), (271, 401)), ((288, 381), (292, 392)),
    ((314, 386), (315, 401)), ((294, 458), (295, 446)),
    ((205, 323), (211, 334)), ((368, 321), (375, 333)),
    ((285, 216), (291, 232)),
]
QUARTER = [
    ((152, 283), (183, 299)), ((174, 286), (204, 303)),
    ((226, 283), (257, 300)), ((247, 281), (280, 300)),
    ((193, 265), (218, 282)), ((176, 348), (208, 361)),
    ((194, 360), (223, 369)), ((205, 383), (234, 392)),
    ((226, 388), (251, 397)), ((233, 456), (246, 443)),
    ((275, 343), (318, 350)), ((306, 320), (354, 333)),
    ((170, 219), (206, 232)),
]


def pixels(image):
    w, h = image.size
    buffer = np.empty(w * h * 4, dtype=np.float32)
    image.pixels.foreach_get(buffer)
    return buffer.reshape(h, w, 4)


def sample(image, xy):
    limit = np.array([image.shape[1], image.shape[0]]) - 1
    position = np.clip(xy * limit, 0, limit)
    lo = position.astype(np.int32)
    hi = np.minimum(lo + 1, limit)
    dx, dy = (position - lo).T[:, :, None]
    return (
        (image[lo[:, 1], lo[:, 0]] * (1 - dx) + image[lo[:, 1], hi[:, 0]] * dx) * (1 - dy)
        + (image[hi[:, 1], lo[:, 0]] * (1 - dx) + image[hi[:, 1], hi[:, 0]] * dx) * dy
    )


def smoothstep(start, stop, values):
    phase = np.clip((values - start) / (stop - start), 0, 1)
    return phase * phase * (3 - 2 * phase)


def thin_plate(points, landmarks):
    before, after = np.asarray(landmarks, dtype=np.float64).transpose(1, 0, 2) / 600
    before[:, 1] = 1 - before[:, 1]
    after[:, 1] = 1 - after[:, 1]

    def kernel(a, b):
        radius_sq = ((a[:, None] - b[None, :]) ** 2).sum(axis=2)
        return radius_sq * np.log(np.maximum(radius_sq, 1e-10))

    affine = np.column_stack((np.ones(len(before)), before))
    matrix = np.block([
        [kernel(before, before) + np.eye(len(before)) * .0004, affine],
        [affine.T, np.zeros((3, 3))],
    ])
    weights = np.linalg.solve(matrix, np.vstack((after, np.zeros((3, 2)))))
    linear = np.column_stack((np.ones(len(points)), points)) @ weights[len(before):]
    return kernel(points, before) @ weights[:len(before)] + linear


def bake_surface(head, scene):
    material = bpy.data.materials.new("Temporary surface coordinates")
    material.use_nodes = True
    graph = material.node_tree
    nodes = graph.nodes
    geometry = nodes.new("ShaderNodeNewGeometry")
    emission = nodes.new("ShaderNodeEmission")
    graph.links.new(emission.outputs[0], nodes.get("Material Output").inputs["Surface"])
    encode = nodes.new("ShaderNodeVectorMath")
    encode.operation = "SCALE"
    encode.inputs["Scale"].default_value = .5
    offset = nodes.new("ShaderNodeVectorMath")
    offset.operation = "ADD"
    offset.inputs[1].default_value = (.55, .55, .55)
    graph.links.new(encode.outputs["Vector"], offset.inputs[0])
    graph.links.new(offset.outputs["Vector"], emission.inputs["Color"])
    target = nodes.new("ShaderNodeTexImage")
    nodes.active = target
    previous = head.data.materials[0]
    head.data.materials[0] = material
    bpy.ops.object.select_all(action="DESELECT")
    head.select_set(True)
    bpy.context.view_layer.objects.active = head
    scene.cycles.samples = 1
    buffers = []
    for field in ("Position", "Normal"):
        img = bpy.data.images.new(field, width=SIZE, height=SIZE, alpha=True, float_buffer=True)
        img.colorspace_settings.name = "Non-Color"
        target.image = img
        graph.links.new(geometry.outputs[field], encode.inputs[0])
        bpy.ops.object.bake(type="EMIT", margin=0, use_clear=True)
        buffers.append(pixels(img))
        bpy.data.images.remove(img)
    head.data.materials[0] = previous
    bpy.data.materials.remove(material)
    return buffers


def render_splat(scene, camera, splat, head, out, eye):
    splat.hide_render = False
    head.hide_render = True
    camera.location = Vector((0, 0, -.01)) + eye
    camera.rotation_euler = (-eye).to_track_quat("-Z", "Y").to_euler()
    camera.data.ortho_scale = 2.24
    scene.cycles.samples = 12
    scene.render.resolution_x = scene.render.resolution_y = 1200
    scene.render.filepath = str(out)
    bpy.ops.render.render(write_still=True)
    image = bpy.data.images.load(str(out), check_existing=False)
    array = pixels(image)
    bpy.data.images.remove(image)
    splat.hide_render = True
    head.hide_render = False
    return array


def visible_from(points, eye, tree):
    direction = eye.normalized()
    visible = np.zeros(len(points), dtype=bool)
    for i, point in enumerate(points):
        start = Vector(point) + direction * 2
        hit, _, _, travel = tree.ray_cast(start, -direction, 2.04)
        visible[i] = hit is None or travel > 1.985
    return visible


def project(positions, normals, view, landmarks, eye, bounds, tree):
    right = np.asarray(Vector((0, 0, 1)).cross(eye.normalized()))
    horizontal = (positions @ right) / 1.18 + .5
    up = positions[:, 2] / 1.18 + .5
    xy = np.column_stack((horizontal, up))
    cx, cy, rx, ry = bounds
    radius = np.sqrt(((horizontal - cx) / rx) ** 2 + ((up - cy) / ry) ** 2)
    incidence = normals @ np.asarray(eye.normalized())
    weight = (1 - smoothstep(.62, 1.0, radius)) * smoothstep(.22, .66, incidence)
    selected = np.flatnonzero(weight > .02)
    selected = selected[visible_from(positions[selected], eye, tree)]
    color = sample(view, thin_plate(xy[selected], landmarks))
    strength = weight[selected] * smoothstep(.7, .99, color[:, 3])
    return selected, color[:, :3], strength


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.ply_import(filepath=str(SOURCE / "gaussians.ply"))
    splat = bpy.context.selected_objects[0]
    bpy.ops.import_scene.gltf(filepath=str(SOURCE / "head.glb"))
    head = next(obj for obj in bpy.context.selected_objects if obj.type == "MESH")
    head.name = "FaceLift texture trial"
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("Preview ambient")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes.get("Background").inputs[0].default_value = (.6, .6, .6, 1)
    bpy.ops.object.camera_add()
    camera = bpy.context.object
    camera.data.type = "ORTHO"
    scene.camera = camera
    splat.hide_render = True
    position_map, normal_map = bake_surface(head, scene)
    uvs = np.nonzero(position_map[:, :, 3] > .5)
    positions = (position_map[uvs][:, :3] - .55) * 2
    normals = (normal_map[uvs][:, :3] - .55) * 2

    shader = next(node for node in head.data.materials[0].node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    base = shader.inputs["Base Color"].links[0].from_node
    baked = pixels(base.image)

    tree = BVHTree.FromObject(head, bpy.context.evaluated_depsgraph_get())
    projected = np.zeros((len(positions), 3), dtype=np.float32)
    weights = np.zeros(len(positions), dtype=np.float32)
    views = [
        (FRONT, Vector((0, -4, 0)), (.483, .425, .153, .216), 1.0),
        (QUARTER, Vector((2.3, -3.28, 0)), (.387, .417, .174, .201), .38),
    ]
    with TemporaryDirectory(prefix="slop-head-splat-bake-") as folder:
        for i, (landmarks, eye, bounds, blend) in enumerate(views):
            rgba = render_splat(scene, camera, splat, head, Path(folder) / f"view-{i}.png", eye)
            selected, color, weight = project(positions, normals, rgba, landmarks, eye, bounds, tree)
            projected[selected] += color * (weight * blend)[:, None]
            weights[selected] += weight * blend
    active = weights > .012
    face_uv = tuple(axis[active] for axis in uvs)
    amount = np.minimum(weights[active], 1)[:, None] * .81
    layer = np.zeros((SIZE, SIZE, 4), dtype=np.float32)
    layer[face_uv] = np.column_stack((projected[active] / weights[active, None] * amount, amount))
    width, height = base.image.size
    # Composite over the full-resolution original so the hair and collar keep their detail.
    x_coords, y_coords = np.linspace(0, 1, width), np.linspace(0, 1, height)
    for start in range(0, height, 96):
        stop = min(start + 96, height)
        grid_x, grid_y = np.meshgrid(x_coords, y_coords[start:stop])
        patch = sample(layer, np.column_stack((grid_x.ravel(), grid_y.ravel())))
        patch = patch.reshape(stop - start, width, 4)
        baked[start:stop, :, :3] *= 1 - patch[:, :, 3:]
        baked[start:stop, :, :3] += patch[:, :, :3]
    print(f"Projected splat color on {active.sum()} UV texels", flush=True)

    texture = bpy.data.images.new("FaceLift baked base color", width=width, height=height, alpha=True)
    texture.pixels.foreach_set(baked.ravel())
    texture.update()
    texture.pack()
    base.image = texture
    bpy.ops.object.select_all(action="DESELECT")
    head.select_set(True)
    bpy.context.view_layer.objects.active = head
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", use_selection=True,
                              export_image_format="WEBP")


if __name__ == "__main__":
    main()
