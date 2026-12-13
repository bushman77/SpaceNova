"""Optimize a single prebuilt Poly Haven tree specimen in Blender 4.1+.

Use a copy of the inspected LOD2 mesh, preserve UVs and foliage materials,
reduce image size, and export a selected static mesh. Never save source blend.
"""
import argparse
from array import array
import math
from pathlib import Path
import sys


# Maximum actual triangle count, not the requested collapse target.
MIDDLE_TRIANGLE_LIMIT = 12000


def triangles(obj):
    return sum(max(0, len(p.vertices)-2) for p in obj.data.polygons)


def material_budgets(counts, foliage, target):
    """Allocate at least 70% of the available target to the conifer crown,
    where source geometry permits, retaining a budget for every wood part."""
    if not counts or not foliage or not foliage <= counts.keys() or any(n <= 0 for n in counts.values()):
        raise ValueError("Expected nonempty foliage and material triangle counts")
    if target < 64 * len(counts):
        raise ValueError("Target too small for material-preserving decimation")
    budgets = {i: min(n, 64) for i, n in counts.items()}
    available = min(target, sum(counts.values()))
    remaining = available - sum(budgets.values())
    # Integer ceiling guarantees at least 70% when source capacity permits,
    # without binary floating-point truncation (5500 * .70 is 3849.999...).
    crown_target = (7 * available + 9) // 10
    crown = min(remaining, max(0, crown_target - sum(budgets[i] for i in foliage)))
    def distribute(keys, amount):
        # Largest unmet demand first, with deterministic slot ordering.
        while amount:
            eligible = [i for i in keys if budgets[i] < counts[i]]
            if not eligible:
                break
            i = max(eligible, key=lambda i: (counts[i] - budgets[i], -i))
            budgets[i] += 1
            amount -= 1
        return amount
    remaining -= crown - distribute(foliage, crown)
    distribute(counts, remaining)
    return budgets


def material_triangle_counts(obj):
    counts = {}
    for face in obj.data.polygons:
        i = face.material_index
        counts[i] = counts.get(i, 0) + max(0, len(face.vertices)-2)
    return {i:n for i,n in counts.items() if n}


def isolate_material(obj, slot):
    import bpy
    import bmesh

    part = obj.copy()
    part.data = obj.data.copy()
    bpy.context.scene.collection.objects.link(part)
    part.name = obj.name + "_material_" + str(slot)
    mesh = part.data
    bm = bmesh.new()
    try:
        bm.from_mesh(mesh)
        bmesh.ops.delete(bm, geom=[face for face in bm.faces if face.material_index != slot],
                         context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(mesh)
    finally:
        bm.free()
    mesh.update()
    part.hide_set(False)
    return part


def select_only(obj):
    import bpy

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def collapse(obj, target):
    import bpy

    before = triangles(obj)
    if before > target:
        select_only(obj)
        modifier = obj.modifiers.new("SpaceNova static tree decimation", "DECIMATE")
        modifier.decimate_type = "COLLAPSE"
        modifier.ratio = target / before
        bpy.ops.object.modifier_apply(modifier=modifier.name)


def thin_foliage_cards(obj, target):
    """Retain complete connected foliage islands where possible.

    Sample across the crown with deterministic height strata rather than
    collapsing small alpha-mapped cards into edges. UVs stay attached.
    """
    import bmesh

    bm = bmesh.new()
    try:
        bm.from_mesh(obj.data)
        bm.faces.ensure_lookup_table()
        bm.faces.index_update()
        seen = set()
        islands = []
        for face in bm.faces:
            if face.index in seen:
                continue
            todo = [face]
            seen.add(face.index)
            component = []
            while todo:
                current = todo.pop()
                component.append(current)
                for edge in current.edges:
                    for neighbor in edge.link_faces:
                        if neighbor.index not in seen:
                            seen.add(neighbor.index)
                            todo.append(neighbor)
            count = sum(max(0, len(face.verts)-2) for face in component)
            center = sum((face.calc_center_median().z for face in component)) / len(component)
            islands.append((component, count, center))
        if len(islands) < 2:
            return False
        low = min(i[2] for i in islands)
        high = max(i[2] for i in islands)
        bins = [[] for _ in range(12)]
        import random
        rng = random.Random(741)
        for item in islands:
            index = min(11, int(12 * (item[2] - low) / max(high-low, 1e-9)))
            bins[index].append(item)
        for group in bins:
            rng.shuffle(group)
        keep = set()
        left = target
        # Round-robin across crown height bins, keeping whole islands.
        while any(bins) and left:
            for group in bins:
                if not group:
                    continue
                component, count, _ = group.pop()
                if 0 < count <= left:
                    keep.update(face.index for face in component)
                    left -= count
        if not keep or target-left < min(128, target):
            return False
        bmesh.ops.delete(bm, geom=[face for face in bm.faces if face.index not in keep],
                         context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(obj.data)
        obj.data.update()
        return True
    finally:
        bm.free()


def optimize_by_material(obj, target):
    import bpy

    counts = material_triangle_counts(obj)
    foliage = {i for i in counts if "_twig" in obj.material_slots[i].material.name}
    budgets = material_budgets(counts, foliage, target)
    parts = []
    for slot, count in sorted(counts.items()):
        part = isolate_material(obj, slot)
        goal = budgets[slot]
        if count > goal:
            if slot not in foliage or not thin_foliage_cards(part, goal):
                collapse(part, goal)
        actual = triangles(part)
        if actual <= 0 or not part.data.uv_layers:
            raise RuntimeError(f"Decimation lost material {obj.material_slots[slot].material.name}")
        print(f"Material {obj.material_slots[slot].material.name}: {count:,} -> {actual:,} triangles (budget {goal:,})", flush=True)
        parts.append(part)
    total = sum(triangles(part) for part in parts)
    if total > MIDDLE_TRIANGLE_LIMIT:
        raise RuntimeError(f"Material-preserving middle mesh exceeds {MIDDLE_TRIANGLE_LIMIT} triangles: {total}")
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    return total


def corner_uv_pairs(vectors, count):
    """Convert existing per-corner XYZ texture coordinates to UV pairs."""
    if count <= 0 or len(vectors) != 3 * count:
        raise ValueError("UVMap vector count does not match mesh corners")
    if not all(math.isfinite(v) for v in vectors):
        raise ValueError("UVMap contains non-finite coordinates")
    pairs = array("f", [0.0]) * (2 * count)
    pairs[0::2] = array("f", vectors[0::3])
    pairs[1::2] = array("f", vectors[1::3])
    if min(pairs[0::2]) == max(pairs[0::2]) or min(pairs[1::2]) == max(pairs[1::2]):
        raise ValueError("UVMap is degenerate")
    return pairs


def restore_uv_layer(mesh):
    """Recover the observed Poly Haven UVMap attribute on the working copy."""
    if mesh.uv_layers:
        return False
    attr = mesh.attributes.get("UVMap")
    if attr is None or attr.domain != "CORNER" or attr.data_type != "FLOAT_VECTOR":
        attributes = [(a.name, a.domain, a.data_type) for a in mesh.attributes]
        raise RuntimeError(f"No recoverable UVMap; attributes: {attributes}")
    count = len(mesh.loops)
    if len(attr.data) != count:
        raise RuntimeError("UVMap attribute does not match mesh corners")
    vectors = array("f", [0.0]) * (3 * count)
    attr.data.foreach_get("vector", vectors)
    pairs = corner_uv_pairs(vectors, count)
    max_w = max(abs(v) for v in vectors[2::3])
    # Replace only the working copy's generic attribute. Keep its name so
    # existing UV Map nodes resolve the exact same texture coordinate channel.
    mesh.attributes.remove(attr)
    layer = mesh.uv_layers.new(name="UVMap", do_init=False)
    if layer is None or layer.name != "UVMap" or len(layer.uv) != count:
        raise RuntimeError("Could not recreate UVMap as a native UV layer")
    layer.uv.foreach_set("vector", pairs)
    mesh.uv_layers.active_index = len(mesh.uv_layers) - 1
    layer.active_render = True
    mesh.update()
    check = array("f", [0.0]) * len(pairs)
    layer.uv.foreach_get("vector", check)
    if check != pairs:
        raise RuntimeError("Recovered UVMap coordinates failed read-back validation")
    print(f"Recovered UVMap: {count:,} corners; max |third component|={max_w:.6g}", flush=True)
    return True


def configure_foliage(material, source_name):
    """Preserve provider diffuse/alpha maps and encode glTF MASK in the graph."""
    import bpy

    tree = material.node_tree
    nodes, links = tree.nodes, tree.links
    shaders = [n for n in nodes if n.type == "BSDF_PRINCIPLED"]
    if len(shaders) != 1:
        raise RuntimeError("Expected one Principled foliage shader: " + source_name)
    shader = shaders[0]

    def texture(role):
        prefix = source_name + "_" + role
        def matches(image):
            return image and (image.name.startswith(prefix + ".") or
                              image.name.startswith(prefix + "_") or
                              Path(image.filepath).name.startswith(prefix + "_"))
        candidates = [n for n in nodes if n.type == "TEX_IMAGE" and matches(n.image)]
        if len(candidates) == 1:
            return candidates[0], False
        if len(candidates) > 1:
            raise RuntimeError("Ambiguous foliage texture nodes: " + prefix)
        images = [i for i in bpy.data.images if matches(i)]
        if len(images) != 1:
            raise RuntimeError("Expected original foliage texture: " + prefix)
        node = nodes.new("ShaderNodeTexImage")
        node.image = images[0]
        return node, True

    diffuse, new_diffuse = texture("diff")
    alpha, new_alpha = texture("alpha")
    # Preserve the provider's Mapping/UV chain if either texture was missing
    # from the copied material; never invent new UV coordinates.
    for dest, created, other in ((diffuse, new_diffuse, alpha), (alpha, new_alpha, diffuse)):
        if created and other.inputs["Vector"].is_linked:
            links.new(other.inputs["Vector"].links[0].from_socket, dest.inputs["Vector"])
    alpha.image.colorspace_settings.name = "Non-Color"
    links.new(diffuse.outputs["Color"], shader.inputs["Base Color"])
    # In Blender 4.2+ glTF detects MASK from a ROUND math node on Alpha.
    # In 4.1 legacy export also relies on the explicit CLIP material setting.
    if bpy.app.version >= (4, 2, 0):
        cutoff = nodes.new("ShaderNodeMath")
        cutoff.operation = "ROUND"
        links.new(alpha.outputs["Color"], cutoff.inputs[0])
        links.new(cutoff.outputs[0], shader.inputs["Alpha"])
        material.surface_render_method = "DITHERED"
    else:
        links.new(alpha.outputs["Color"], shader.inputs["Alpha"])
        material.blend_method = "CLIP"
        material.alpha_threshold = .5
    # Export the Principled shader, not provider-specific mixed BSDFs.
    outputs = [n for n in nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output]
    if len(outputs) != 1:
        raise RuntimeError("Expected one active foliage material output: " + source_name)
    links.new(shader.outputs["BSDF"], outputs[0].inputs["Surface"])
    material.use_backface_culling = False
    print("Foliage:", source_name, "diffuse:", diffuse.image.name,
          "alpha:", alpha.image.name, "cutoff: 0.5", flush=True)


def render_impostor(obj, output):
    """Render the original LOD2 specimen, before destructive decimation."""
    import bpy
    from mathutils import Vector

    corners = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
    low = Vector(tuple(min(c[i] for c in corners) for i in range(3)))
    high = Vector(tuple(max(c[i] for c in corners) for i in range(3)))
    center = (low + high) / 2
    size = high - low
    if size.z <= 0 or max(size.x, size.y) > size.z * 1.08:
        raise RuntimeError("Unexpected upright tree dimensions for impostor")
    # A separate scene excludes other source meshes, cameras and lighting.
    scene = bpy.data.scenes.new("SpaceNova tree impostor")
    scene.collection.objects.link(obj)
    world = bpy.data.worlds.new("SpaceNova impostor world")
    world.use_nodes = True
    background = world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = (.65, .72, .85, 1)
    background.inputs["Strength"].default_value = .65
    scene.world = world
    camera_data = bpy.data.cameras.new("Tree orthographic")
    camera = bpy.data.objects.new("Tree orthographic", camera_data)
    scene.collection.objects.link(camera)
    camera.location = center + Vector((0, -size.z * 3, 0))
    camera.rotation_euler = (center - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = size.z * 1.08
    camera_data.clip_end = size.z * 10
    scene.camera = camera
    for name, direction, energy in (
        ("Key", Vector((-1, -2, 3)), 2.0),
        ("Fill", Vector((1, -1, 1)), .65),
    ):
        light_data = bpy.data.lights.new(name, "SUN")
        light_data.energy = energy
        light_data.angle = .15
        light = bpy.data.objects.new(name, light_data)
        scene.collection.objects.link(light)
        light.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.render.resolution_x = scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "Standard"
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    output.parent.mkdir(parents=True, exist_ok=True)
    scene.render.filepath = str(output)
    bpy.ops.render.render(write_still=True, scene=scene.name)
    image = bpy.data.images.load(str(output), check_existing=False)
    try:
        pixels = array("f", [0.0]) * len(image.pixels)
        image.pixels.foreach_get(pixels)
        alpha = pixels[3::4]
        visible = sum(a >= .5 for a in alpha) / len(alpha)
        if not .01 < visible < .85 or min(alpha) > .01 or max(alpha) < .95:
            raise RuntimeError(f"Invalid impostor coverage: {visible:.3f}")
        print(f"Impostor: {output.name}; visible coverage {visible:.1%}", flush=True)
    finally:
        bpy.data.images.remove(image)
        # The temporary render scene must never participate in GLB export.
        scene.collection.objects.unlink(obj)
        bpy.data.scenes.remove(scene)


def main():
    import bpy

    parser = argparse.ArgumentParser()
    parser.add_argument("--object", required=True)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--texture-size", type=int, choices=(256, 512, 1024), default=1024)
    parser.add_argument("--target", type=int, default=14000)
    parser.add_argument("--impostor", type=Path)
    parser.add_argument("--preserve-materials", action="store_true",
                        help="Use per-material budgets and preserve complete foliage islands (middle LOD)")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    source = bpy.context.scene.objects.get(args.object)
    if source is None or source.type != "MESH":
        raise RuntimeError("Expected inspected tree mesh: " + args.object)
    if source.modifiers or not 100 <= args.target <= 15000:
        raise RuntimeError("Expected static source and valid target")
    obj = source.copy()
    obj.data = source.data.copy()
    restore_uv_layer(obj.data)
    bpy.context.scene.collection.objects.link(obj)
    obj.hide_render = False
    obj.hide_viewport = False
    obj.hide_set(False)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    # Material copies retain the provider's shader/UV setup. Export only
    # diffuse and normal textures in this initial budget; roughness is scalar.
    images = set()
    materials = {}
    for slot in obj.material_slots:
        original = slot.material
        if original is None:
            raise RuntimeError("Unexpected empty source material slot")
        if original not in materials:
            material = original.copy()
            materials[original] = material
            if not material.use_nodes:
                raise RuntimeError("Expected textured node material: " + original.name)
            for node in material.node_tree.nodes:
                if node.type == "BSDF_PRINCIPLED":
                    for key, value in (("Roughness", .85), ("Metallic", 0.0),
                                       ("Transmission Weight", 0.0), ("Coat Weight", 0.0),
                                       ("Sheen Weight", 0.0), ("Subsurface Weight", 0.0),
                                       ("Anisotropic IOR Level", 0.0)):
                        socket = node.inputs.get(key)
                        if socket:
                            for link in list(socket.links):
                                material.node_tree.links.remove(link)
                            socket.default_value = value
                if node.type == "TEX_IMAGE" and node.image:
                    images.add(node.image)
            if original.name.endswith("_twig"):
                configure_foliage(material, original.name)
                images.update(node.image for node in material.node_tree.nodes
                              if node.type == "TEX_IMAGE" and node.image)
        slot.material = materials[original]
    if not images:
        raise RuntimeError("No source textures found")
    for image in sorted(images, key=lambda i: i.name):
        w, h = image.size
        if not w or not h:
            raise RuntimeError("Missing source image: " + image.name)
        scale = min(1.0, args.texture_size / max(w, h))
        if scale < 1.0:
            image.scale(max(1, round(w*scale)), max(1, round(h*scale)))
        # Pack the resized image in memory, never write over source textures.
        image.pack()
    if args.impostor:
        render_impostor(obj, args.impostor)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
    before = triangles(obj)
    if args.preserve_materials:
        if not 256 <= args.target <= 6000:
            raise RuntimeError("Material-preserving middle target must be 256–6000")
        after = optimize_by_material(obj, args.target)
    else:
        collapse(obj, args.target)
        after = triangles(obj)
        if not obj.data.uv_layers:
            raise RuntimeError("Optimized mesh lost UV coordinates")
    if not 0 < after <= 15000:
        raise RuntimeError(f"Invalid optimized mesh: {after} triangles")
    print(f"{args.object}: {before:,} -> {after:,} triangles (requested {args.target:,}); textures <= {args.texture_size}px", flush=True)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(args.output), export_format="GLB",
        use_selection=True, use_active_scene=True, export_texcoords=True, export_normals=True,
        export_materials="EXPORT", export_cameras=False, export_lights=False,
        export_animations=False, export_skins=False, export_morph=False,
        export_draco_mesh_compression_enable=False, export_keep_originals=False)
    if not args.output.is_file():
        raise RuntimeError("GLB export did not produce a file")


if __name__ == "__main__":
    main()
