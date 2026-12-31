"""A small toy studio for Blender: rounded shapes, soft light, sheets of frames.

Sizes are in game units, x to the right, y up and z towards the player. Every
frame of a sheet is a copy of the model in a grid, so one render makes a sheet.
"""
import math

import bpy
import numpy as np
from mathutils import Matrix, Vector

INK = "#241b4b"


def rgb(code):
    """A linear color from a web color."""
    code = code.lstrip("#")
    parts = [int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in parts)


def mix(a, b, t):
    pa, pb = (tuple(int(c.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)) for c in (a, b))
    return "#" + "".join(f"{round(x + (y - x) * t):02x}" for x, y in zip(pa, pb))


class Studio:
    def __init__(self, samples=48, fill=0.62):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.scene = bpy.context.scene
        self.paints = {}
        self.stack = [Matrix.Identity(4)]
        scene = self.scene
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = samples
        scene.cycles.use_denoising = True
        scene.cycles.max_bounces = 4
        scene.render.threads_mode = "FIXED"
        scene.render.threads = int(__import__("os").environ.get("STUDIO_THREADS", 2))
        scene.render.film_transparent = True
        scene.view_settings.view_transform = "Standard"
        scene.render.image_settings.file_format = "PNG"
        scene.render.image_settings.color_mode = "RGBA"
        world = bpy.data.worlds.new("Room")
        scene.world = world
        world.use_nodes = True
        sky = world.node_tree.nodes["Background"]
        sky.inputs["Color"].default_value = (*rgb("#dcd6ff"), 1.0)
        sky.inputs["Strength"].default_value = fill
        # Suns light every cell of the grid in the same way.
        self.sun("#fff1d8", 3.1, (-0.55, 0.95, 0.85), 14)
        self.sun("#b9c4ff", 0.7, (0.95, 0.10, 0.55), 40)

    def sun(self, color, power, toward, softness):
        lamp = bpy.data.lights.new("Sun", "SUN")
        lamp.color = rgb(color)
        lamp.energy = power
        lamp.angle = math.radians(softness)
        body = bpy.data.objects.new("Sun", lamp)
        x, y, z = toward
        body.rotation_euler = Vector((x, -z, y)).to_track_quat("Z", "Y").to_euler()
        self.scene.collection.objects.link(body)

    # A transform for a group of parts: with studio.at(10, 0, 0, turn=20): ...
    def at(self, x=0.0, y=0.0, z=0.0, turn=0.0, pitch=0.0, yaw=0.0, size=1.0):
        studio = self
        move = Matrix.Translation((x, -z, y))
        spin = Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Rotation(math.radians(-turn), 4, "Y") @ Matrix.Rotation(math.radians(pitch), 4, "X")
        grow = Matrix.Diagonal((size, size, size, 1.0)) if not isinstance(size, tuple) else Matrix.Diagonal((size[0], size[2], size[1], 1.0))
        pose = move @ spin @ grow

        class Group:
            def __enter__(self):
                studio.stack.append(studio.stack[-1] @ pose)

            def __exit__(self, *_):
                studio.stack.pop()
        return Group()

    def paint(self, color, gloss=0.42, metal=0.0, glow=0.0, coat=0.25):
        key = (color, gloss, metal, glow, coat)
        if key not in self.paints:
            material = bpy.data.materials.new(color)
            material.use_nodes = True
            shader = material.node_tree.nodes["Principled BSDF"]
            shader.inputs["Base Color"].default_value = (*rgb(color), 1.0)
            shader.inputs["Roughness"].default_value = gloss
            shader.inputs["Metallic"].default_value = metal
            shader.inputs["Coat Weight"].default_value = coat
            shader.inputs["Coat Roughness"].default_value = 0.22
            if glow:
                shader.inputs["Emission Color"].default_value = (*rgb(color), 1.0)
                shader.inputs["Emission Strength"].default_value = glow
            self.paints[key] = material
        return self.paints[key]

    def _add(self, mesh, color, bevel=0.0, smooth=True, round_steps=5, subdivide=0, **finish):
        body = bpy.data.objects.new("Part", mesh)
        body.matrix_world = self.stack[-1]
        self.scene.collection.objects.link(body)
        body.data.materials.append(self.paint(color, **finish))
        if smooth:
            for face in mesh.polygons:
                face.use_smooth = True
        if bevel:
            edge = body.modifiers.new("Bevel", "BEVEL")
            edge.width = bevel
            edge.segments = round_steps
            edge.limit_method = "ANGLE"
            edge.angle_limit = math.radians(28)
            even = body.modifiers.new("Normals", "WEIGHTED_NORMAL")
            even.keep_sharp = False
        if subdivide:
            soft = body.modifiers.new("Subdivision", "SUBSURF")
            soft.levels = soft.render_levels = subdivide
        return body

    def solid(self, points, faces, color, **options):
        mesh = bpy.data.meshes.new("Solid")
        mesh.from_pydata([(x, -z, y) for x, y, z in points], [], faces)
        mesh.validate()
        mesh.update()
        import bmesh
        shell = bmesh.new()
        shell.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(shell, faces=shell.faces)
        shell.to_mesh(mesh)
        shell.free()
        return self._add(mesh, color, **options)

    def box(self, x, y, z, w, h, d, color, bevel=2.0, taper=(1.0, 1.0), **options):
        """A rounded box. The taper scales its top against its bottom."""
        points = []
        for sy, grow in ((-0.5, (1.0, 1.0)), (0.5, taper)):
            for sx, sz in ((-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)):
                points.append((x + sx * w * grow[0], y + sy * h, z + sz * d * grow[1]))
        faces = [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        return self.solid(points, faces, color, bevel=bevel, **options)

    def prism(self, outline, z, depth, color, bevel=1.0, **options):
        """A flat shape with thickness, its front face at z."""
        count = len(outline)
        points = [(x, y, z) for x, y in outline] + [(x, y, z - depth) for x, y in outline]
        faces = [tuple(range(count)), tuple(range(2 * count - 1, count - 1, -1))]
        faces += [(i, (i + 1) % count, count + (i + 1) % count, count + i) for i in range(count)]
        return self.solid(points, faces, color, bevel=bevel, **options)

    def ball(self, x, y, z, rx, ry, rz, color, turn=0.0, **options):
        import bmesh
        mesh = bpy.data.meshes.new("Ball")
        shell = bmesh.new()
        bmesh.ops.create_uvsphere(shell, u_segments=32, v_segments=20, radius=1.0)
        shell.to_mesh(mesh)
        shell.free()
        with self.at(x, y, z, turn=turn, size=(rx, ry, rz)):
            return self._add(mesh, color, **options)

    def lathe(self, profile, color, steps=48, **options):
        """Turns a list of (radius, height) around the vertical axis."""
        points, faces = [], []
        for radius, height in profile:
            for i in range(steps):
                angle = math.tau * i / steps
                points.append((math.cos(angle) * radius, height, math.sin(angle) * radius))
        for row in range(len(profile) - 1):
            for i in range(steps):
                n = (i + 1) % steps
                faces.append((row * steps + i, row * steps + n, (row + 1) * steps + n, (row + 1) * steps + i))
        faces.append(tuple(range(steps)))
        faces.append(tuple(range((len(profile) - 1) * steps, len(profile) * steps)))
        return self.solid(points, faces, color, **options)

    def tube(self, points, radius, color, tip=None, **finish):
        """A round cord through the points. The tip scales its last radius."""
        curve = bpy.data.curves.new("Tube", "CURVE")
        curve.dimensions = "3D"
        curve.bevel_depth = radius
        curve.bevel_resolution = 4
        curve.resolution_u = 10
        curve.use_fill_caps = True
        line = curve.splines.new("NURBS")
        line.points.add(len(points) - 1)
        line.use_endpoint_u = True
        line.order_u = min(4, len(points))
        for i, (x, y, z) in enumerate(points):
            line.points[i].co = (x, -z, y, 1.0)
            if tip is not None:
                line.points[i].radius = 1.0 + (tip - 1.0) * i / (len(points) - 1)
        body = bpy.data.objects.new("Tube", curve)
        body.matrix_world = self.stack[-1]
        body.data.materials.append(self.paint(color, **finish))
        self.scene.collection.objects.link(body)
        x, y, z = points[-1]
        end = radius * (tip if tip is not None else 1.0)
        for (x, y, z), size in ((points[0], radius), (points[-1], end)):
            self.ball(x, y, z, size, size, size, color, **finish)
        return body

    def render(self, path, columns, rows, cell_units, cell_pixels):
        """Renders a grid of cells whose first cell is centered on the origin."""
        width, height = columns * cell_units, rows * cell_units
        camera = bpy.data.objects.get("Camera")
        if camera is None:
            lens = bpy.data.cameras.new("Camera")
            lens.type = "ORTHO"
            camera = bpy.data.objects.new("Camera", lens)
            self.scene.collection.objects.link(camera)
            self.scene.camera = camera
        camera.data.ortho_scale = max(width, height)
        camera.data.clip_end = 1000.0
        camera.location = ((width - cell_units) / 2, -300.0, -(height - cell_units) / 2)
        camera.rotation_euler = (math.pi / 2, 0.0, 0.0)
        self.scene.render.resolution_x = columns * cell_pixels
        self.scene.render.resolution_y = rows * cell_pixels
        self.scene.render.filepath = str(path)
        bpy.ops.render.render(write_still=True)
        return load(path)


def load(path):
    """Pixels as rows from the top, straight alpha, display colors."""
    image = bpy.data.images.load(str(path), check_existing=False)
    width, height = image.size
    pixels = np.empty(width * height * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    return pixels.reshape(height, width, 4)[::-1].copy()


def save(path, pixels):
    height, width = pixels.shape[:2]
    image = bpy.data.images.new("Sheet", width, height, alpha=True)
    image.alpha_mode = "STRAIGHT"
    image.pixels.foreach_set(np.clip(pixels[::-1], 0.0, 1.0).astype(np.float32).ravel())
    image.filepath_raw = str(path)
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)


def outline(pixels, reach, color):
    """An even line around everything that is drawn."""
    alpha = pixels[..., 3]
    grown = alpha.copy()
    for step in range(48):
        angle = math.tau * step / 48
        for part in (0.5, 1.0):
            dx, dy = round(math.cos(angle) * reach * part), round(math.sin(angle) * reach * part)
            grown = np.maximum(grown, np.roll(alpha, (dy, dx), (0, 1)))
    ink = np.array([int(color.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)], dtype=np.float32)
    result = np.zeros_like(pixels)
    cover = alpha[..., None]
    total = cover + grown[..., None] * (1.0 - cover)
    result[..., :3] = (pixels[..., :3] * cover + ink * grown[..., None] * (1.0 - cover)) / np.maximum(total, 1e-4)
    result[..., 3:] = total
    # Hidden pixels keep the ink, so that filtering never pulls in black.
    result[..., :3] = np.where(total > 1e-3, result[..., :3], ink)
    return result


def with_half(pixels):
    """The sheet and, below it, a filtered copy of half the size."""
    height, width = pixels.shape[:2]
    cover = pixels[..., 3:]
    light = np.concatenate([pixels[..., :3] * cover, cover], axis=2)
    small = light.reshape(height // 2, 2, width // 2, 2, 4).mean(axis=(1, 3))
    small[..., :3] /= np.maximum(small[..., 3:], 1e-4)
    empty = small[..., 3] <= 1e-3
    small[empty, :3] = pixels[0, 0, :3]
    result = np.zeros((height + height // 2, width, 4), dtype=np.float32)
    result[..., :3] = pixels[0, 0, :3]
    result[:height] = pixels
    result[height:, : width // 2] = small
    return result
