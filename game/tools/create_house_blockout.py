"""Build the staged rabbit-house blockout and export it as a Godot-ready GLB."""

from __future__ import annotations

import math
from pathlib import Path

import bpy


SCRIPT_PATH = Path(globals().get("__file__", Path.cwd() / "game/tools/create_house_blockout.py"))
OUTPUT_DIR = Path(globals().get("HOUSE_OUTPUT_DIR", SCRIPT_PATH.parents[1] / "assets/house"))
BLEND_PATH = OUTPUT_DIR / "source/rabbit_house_blockout.blend"
GLB_PATH = OUTPUT_DIR / "rabbit_house_blockout.glb"
SCENE_NAME = "RabbitHouseBlockout"


def material(name: str, color: tuple[float, float, float, float], roughness: float = 0.9):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = color
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Alpha"].default_value = color[3]
    if color[3] < 1.0:
        if hasattr(mat, "surface_render_method"):
            mat.surface_render_method = "DITHERED"
        elif hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"
        mat.use_transparency_overlap = False
    return mat


MAT_GRASS = material("House_Grass", (0.32, 0.58, 0.20, 1.0))
MAT_GRASS_LIGHT = material("House_Grass_Light", (0.43, 0.69, 0.27, 1.0))
MAT_DIRT = material("House_Dirt", (0.36, 0.22, 0.12, 1.0))
MAT_DIRT_LIGHT = material("House_Dirt_Light", (0.48, 0.31, 0.17, 1.0))
MAT_WOOD = material("House_Wood", (0.55, 0.31, 0.15, 1.0))
MAT_WOOD_LIGHT = material("House_Wood_Light", (0.72, 0.47, 0.23, 1.0))
MAT_WOOD_DARK = material("House_Wood_Dark", (0.26, 0.13, 0.07, 1.0))
MAT_STONE = material("House_Stone", (0.49, 0.51, 0.55, 1.0))
MAT_STONE_DARK = material("House_Stone_Dark", (0.34, 0.36, 0.40, 1.0))
MAT_GLASS = material("House_Glass", (0.35, 0.72, 0.83, 0.72), 0.25)
MAT_GHOST = material("House_Ghost", (0.42, 0.79, 0.96, 0.24), 0.65)
MAT_PLACEHOLDER = material("Furniture_Placeholder", (0.98, 0.72, 0.22, 0.30), 0.65)
MAT_PLASTER = material("Interior_Plaster", (0.78, 0.67, 0.48, 1.0))
MAT_FABRIC = material("Interior_Fabric", (0.52, 0.28, 0.24, 1.0))
MAT_FABRIC_LIGHT = material("Interior_Fabric_Light", (0.78, 0.48, 0.30, 1.0))
MAT_BASEMENT = material("Interior_Basement", (0.28, 0.25, 0.23, 1.0))


def link_object(obj, scene):
    scene.collection.objects.link(obj)
    return obj


def make_root(name: str, scene):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = "PLAIN_AXES"
    obj["house_stage_root"] = True
    return link_object(obj, scene)


def finish_mesh(obj, mat, parent, bevel: float = 0.0):
    obj.parent = parent
    obj.data.materials.append(mat)
    for polygon in obj.data.polygons:
        polygon.use_smooth = False
    if bevel > 0.0:
        modifier = obj.modifiers.new("Blockout bevel", "BEVEL")
        modifier.width = bevel
        modifier.segments = 1
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.modifier_apply(modifier=modifier.name)
        obj.select_set(False)
    return obj


def add_box(
    name: str,
    size: tuple[float, float, float],
    location: tuple[float, float, float],
    mat,
    parent,
    rotation: tuple[float, float, float] = (0.0, 0.0, 0.0),
    bevel: float = 0.06,
):
    bpy.ops.mesh.primitive_cube_add(location=location, rotation=rotation)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish_mesh(obj, mat, parent, bevel)


def add_cylinder(
    name: str,
    radius: float,
    depth: float,
    location: tuple[float, float, float],
    mat,
    parent,
    vertices: int = 12,
    rotation: tuple[float, float, float] = (0.0, 0.0, 0.0),
    scale: tuple[float, float, float] = (1.0, 1.0, 1.0),
):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices,
        radius=radius,
        depth=depth,
        location=location,
        rotation=rotation,
    )
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish_mesh(obj, mat, parent)


def add_ico(
    name: str,
    location: tuple[float, float, float],
    scale: tuple[float, float, float],
    mat,
    parent,
    subdivisions: int = 2,
):
    bpy.ops.mesh.primitive_ico_sphere_add(
        subdivisions=subdivisions,
        radius=1.0,
        location=location,
    )
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish_mesh(obj, mat, parent)


def add_torus(
    name: str,
    location: tuple[float, float, float],
    scale: tuple[float, float, float],
    mat,
    parent,
    rotation: tuple[float, float, float] = (math.pi / 2.0, 0.0, 0.0),
):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=1.0,
        minor_radius=0.11,
        major_segments=16,
        minor_segments=4,
        location=location,
        rotation=rotation,
    )
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish_mesh(obj, mat, parent)


def add_plot(parent, ghost: bool = False):
    add_cylinder(
        "BuildPlot",
        3.9,
        0.16,
        (0.0, 0.0, 0.06),
        MAT_DIRT_LIGHT if ghost else MAT_DIRT,
        parent,
        vertices=20,
        scale=(1.0, 0.82, 1.0),
    )


def add_rocks(parent, count: int = 14):
    for index in range(count):
        angle = (index / count) * math.tau
        if -2.35 < angle - math.tau < -0.75 or 3.93 < angle < 5.53:
            continue
        x = math.cos(angle) * 3.15
        y = math.sin(angle) * 2.45
        scale = (0.42 + 0.08 * (index % 3), 0.32, 0.24 + 0.04 * (index % 2))
        add_ico(
            f"FoundationRock_{index:02d}",
            (x, y, 0.22),
            scale,
            MAT_STONE if index % 2 else MAT_STONE_DARK,
            parent,
            subdivisions=1,
        )


def add_stakes(parent):
    points = [(-2.8, -2.0), (2.8, -2.0), (-3.0, 1.8), (3.0, 1.8)]
    for index, (x, y) in enumerate(points):
        add_box(
            f"Stake_{index + 1}",
            (0.16, 0.16, 1.15),
            (x, y, 0.58),
            MAT_WOOD_LIGHT,
            parent,
            rotation=(0.05 * (-1 if index % 2 else 1), 0.08, 0.0),
            bevel=0.025,
        )
    add_box("GuideRopeFront", (5.6, 0.035, 0.035), (0.0, -2.0, 0.82), MAT_WOOD_LIGHT, parent, bevel=0.0)
    add_box("GuideRopeBack", (5.9, 0.035, 0.035), (0.0, 1.8, 0.88), MAT_WOOD_LIGHT, parent, bevel=0.0)


def add_mound(parent, height_scale: float, mat=MAT_GRASS):
    add_ico(
        "EarthMound",
        (0.0, 0.35, 0.35 + height_scale * 0.82),
        (3.65, 2.95, height_scale),
        MAT_DIRT,
        parent,
        subdivisions=2,
    )
    add_ico(
        "TurfMound",
        (0.0, 0.37, 0.52 + height_scale * 0.86),
        (3.72, 3.0, height_scale * 0.90),
        mat,
        parent,
        subdivisions=2,
    )


def add_portal_stones(parent):
    for index in range(13):
        angle = math.radians(-12.0 + index * 17.0)
        x = math.cos(angle) * 1.34
        z = 1.28 + math.sin(angle) * 1.46
        add_ico(
            f"PortalStone_{index + 1:02d}",
            (x, -2.70, z),
            (0.34, 0.24, 0.30),
            MAT_STONE if index % 2 else MAT_STONE_DARK,
            parent,
            subdivisions=1,
        )


def add_front_earth(parent, mat=MAT_GRASS):
    add_ico("EarthCheekLeft", (-2.25, -2.08, 0.92), (1.45, 0.66, 1.18), mat, parent, subdivisions=2)
    add_ico("EarthCheekRight", (2.42, -1.94, 0.92), (1.35, 0.62, 1.10), mat, parent, subdivisions=2)
    add_ico("EarthPortalCap", (0.0, -1.93, 2.72), (2.65, 0.70, 0.76), mat, parent, subdivisions=2)


def add_portal_frame(parent, partial: bool = False):
    add_cylinder(
        "DoorRecess",
        1.16,
        0.16,
        (0.0, -2.68, 1.28),
        MAT_WOOD_DARK,
        parent,
        vertices=20,
        rotation=(math.pi / 2.0, 0.0, 0.0),
        scale=(1.0, 1.12, 1.0),
    )
    add_torus(
        "PortalTimberRing",
        (0.0, -2.84, 1.28),
        (1.24, 1.38 if not partial else 1.23, 1.0),
        MAT_WOOD_LIGHT,
        parent,
    )
    add_portal_stones(parent)
    add_box("RetainingBeamLeft", (0.28, 0.34, 1.72), (-1.62, -2.50, 0.86), MAT_WOOD_DARK, parent, rotation=(0.0, 0.0, -0.13))
    add_box("RetainingBeamRight", (0.28, 0.34, 1.72), (1.62, -2.50, 0.86), MAT_WOOD_DARK, parent, rotation=(0.0, 0.0, 0.13))


def add_openings(parent, finished: bool):
    add_cylinder(
        "DoorShadow",
        1.10,
        0.12,
        (0.0, -2.88, 1.28),
        MAT_WOOD_DARK,
        parent,
        vertices=20,
        rotation=(math.pi / 2.0, 0.0, 0.0),
        scale=(1.0, 1.10, 1.0),
    )
    add_cylinder(
        "WindowShadow",
        0.60,
        0.12,
        (2.32, -2.34, 1.58),
        MAT_WOOD_DARK,
        parent,
        vertices=16,
        rotation=(math.pi / 2.0, 0.0, 0.0),
    )
    if not finished:
        return

    add_cylinder(
        "RoundDoor",
        1.03,
        0.16,
        (0.0, -2.99, 1.28),
        MAT_WOOD,
        parent,
        vertices=20,
        rotation=(math.pi / 2.0, 0.0, 0.0),
        scale=(1.0, 1.08, 1.0),
    )
    add_torus("DoorTrim", (0.0, -3.09, 1.28), (1.13, 1.25, 1.0), MAT_WOOD_LIGHT, parent)
    add_cylinder(
        "DoorKnob",
        0.09,
        0.12,
        (0.64, -3.17, 1.25),
        MAT_STONE,
        parent,
        vertices=10,
        rotation=(math.pi / 2.0, 0.0, 0.0),
    )
    add_cylinder(
        "WindowGlass",
        0.54,
        0.12,
        (2.32, -2.48, 1.58),
        MAT_GLASS,
        parent,
        vertices=16,
        rotation=(math.pi / 2.0, 0.0, 0.0),
    )
    add_torus("WindowTrim", (2.32, -2.58, 1.58), (0.62, 0.62, 1.0), MAT_STONE, parent)
    add_box("WindowBarVertical", (0.08, 0.11, 1.02), (2.32, -2.62, 1.58), MAT_WOOD_LIGHT, parent, bevel=0.015)
    add_box("WindowBarHorizontal", (1.02, 0.11, 0.08), (2.32, -2.62, 1.58), MAT_WOOD_LIGHT, parent, bevel=0.015)


def add_chimney(parent):
    add_box("ChimneyBase", (0.72, 0.72, 1.7), (2.15, 0.42, 2.85), MAT_STONE_DARK, parent, rotation=(0.0, 0.08, 0.0))
    add_box("ChimneyRimLeft", (0.24, 0.96, 0.26), (1.80, 0.42, 3.76), MAT_STONE, parent, rotation=(0.0, 0.08, 0.0))
    add_box("ChimneyRimRight", (0.24, 0.96, 0.26), (2.50, 0.42, 3.76), MAT_STONE, parent, rotation=(0.0, 0.08, 0.0))
    add_box("ChimneyRimFront", (0.52, 0.24, 0.26), (2.15, 0.06, 3.76), MAT_STONE, parent, rotation=(0.0, 0.08, 0.0))
    add_box("ChimneyRimBack", (0.52, 0.24, 0.26), (2.15, 0.78, 3.76), MAT_STONE, parent, rotation=(0.0, 0.08, 0.0))
    add_box("ChimneyOpening", (0.50, 0.50, 0.06), (2.15, 0.42, 3.78), MAT_WOOD_DARK, parent, rotation=(0.0, 0.08, 0.0), bevel=0.01)


def build_placeholder(root):
    add_plot(root, ghost=True)
    add_mound(root, 2.0, MAT_GHOST)
    add_front_earth(root, MAT_GHOST)
    add_portal_frame(root)
    add_openings(root, finished=True)
    for child in root.children_recursive:
        if child.type == "MESH" and child.name not in {"BuildPlot", "TurfMound"}:
            child.data.materials.clear()
            child.data.materials.append(MAT_GHOST)
    add_box("SignPost", (0.18, 0.18, 1.55), (-3.2, -2.0, 0.78), MAT_WOOD, root)
    add_box("BuildSign", (1.25, 0.18, 0.72), (-3.2, -2.0, 1.38), MAT_WOOD_LIGHT, root)
    add_box("SignHammerHandle", (0.10, 0.06, 0.48), (-3.2, -2.11, 1.36), MAT_WOOD_DARK, root, rotation=(0.0, 0.0, -0.55), bevel=0.015)
    add_box("SignHammerHead", (0.42, 0.07, 0.13), (-3.07, -2.11, 1.53), MAT_STONE_DARK, root, rotation=(0.0, 0.0, -0.55), bevel=0.02)


def build_stage_1(root):
    add_plot(root)
    add_rocks(root)
    add_stakes(root)
    add_ico("ExcavatedSoil", (2.5, 1.45, 0.34), (1.15, 0.72, 0.42), MAT_DIRT_LIGHT, root, subdivisions=1)


def build_stage_2(root):
    add_plot(root)
    add_rocks(root)
    add_mound(root, 0.92)
    add_portal_frame(root, partial=True)


def build_stage_3(root):
    add_plot(root)
    add_rocks(root)
    add_mound(root, 1.95)
    add_front_earth(root)
    add_portal_frame(root)
    add_openings(root, finished=False)
    add_cylinder(
        "LooseDoor",
        0.92,
        0.14,
        (-2.45, -2.40, 0.38),
        MAT_WOOD,
        root,
        vertices=16,
        rotation=(math.pi / 2.0, 0.0, 0.18),
    )


def build_stage_4(root):
    add_plot(root)
    add_rocks(root)
    add_mound(root, 2.05, MAT_GRASS_LIGHT)
    add_front_earth(root, MAT_GRASS_LIGHT)
    add_portal_frame(root)
    add_openings(root, finished=True)
    add_chimney(root)
    add_ico("DoorstepLeft", (-0.45, -3.05, 0.14), (0.68, 0.42, 0.18), MAT_STONE, root, subdivisions=1)
    add_ico("DoorstepRight", (0.45, -3.06, 0.12), (0.62, 0.38, 0.15), MAT_STONE_DARK, root, subdivisions=1)


def add_room_shell(root, wall_mat=MAT_PLASTER, floor_mat=MAT_WOOD):
    for index in range(11):
        add_box(
            f"FloorBoard_{index + 1:02d}",
            (0.96, 5.8, 0.16),
            (-5.0 + index, 0.45, -0.08),
            floor_mat if index % 2 else MAT_WOOD_LIGHT,
            root,
            bevel=0.025,
        )

    points = arch_points(5.5, 1.35, 3.05)
    add_arch_back_wall(root, wall_mat, points)
    add_box("CaveSideLeft", (0.36, 5.8, 1.35), (-5.32, 0.45, 0.68), wall_mat, root, bevel=0.08)
    add_box("CaveSideRight", (0.36, 5.8, 1.35), (5.32, 0.45, 0.68), wall_mat, root, bevel=0.08)
    for index, ((x1, z1), (x2, z2)) in enumerate(zip(points, points[1:]), 1):
        dx = x2 - x1
        dz = z2 - z1
        add_box(
            f"VaultPanel_{index:02d}",
            (math.hypot(dx, dz) + 0.10, 5.8, 0.34),
            ((x1 + x2) / 2.0, 0.45, (z1 + z2) / 2.0),
            wall_mat,
            root,
            rotation=(0.0, -math.atan2(dz, dx), 0.0),
            bevel=0.06,
        )
    add_arch_rib(root, "FrontVaultRib", -2.42, points)
    add_arch_rib(root, "BackVaultRib", 3.02, points)


def add_room_door(parent, name, x, mat=MAT_WOOD):
    add_cylinder(
        name,
        0.95,
        0.16,
        (x, 2.98, 1.28),
        mat,
        parent,
        vertices=20,
        rotation=(math.pi / 2.0, 0.0, 0.0),
        scale=(1.0, 1.18, 1.0),
    )
    add_torus(f"{name}Trim", (x, 2.83, 1.28), (1.08, 1.29, 1.0), MAT_WOOD_LIGHT, parent)
    add_cylinder(
        f"{name}Knob",
        0.08,
        0.10,
        (x + 0.57, 2.72, 1.24),
        MAT_STONE,
        parent,
        vertices=10,
        rotation=(math.pi / 2.0, 0.0, 0.0),
    )


def add_stairs(parent, name, x, y, ascending=False):
    add_box(f"{name}Opening", (2.5, 2.25, 0.12), (x, y, 0.02), MAT_WOOD_DARK, parent, bevel=0.04)
    for index in range(6):
        height = 0.16 + index * 0.18 if ascending else 0.88 - index * 0.14
        add_box(
            f"{name}Step_{index + 1:02d}",
            (2.05, 0.38, 0.18),
            (x, y - 0.88 + index * 0.34, height),
            MAT_WOOD_LIGHT,
            parent,
            bevel=0.025,
        )


def add_placeholder_group(root, scene, entries):
    slots = bpy.data.objects.new("FurniturePlaceholders", None)
    slots.empty_display_type = "CUBE"
    slots.parent = root
    link_object(slots, scene)
    for name, size, location in entries:
        add_box(name, size, location, MAT_PLACEHOLDER, slots, bevel=0.12)


def arch_points(half_width: float, spring_z: float, rise: float, segments: int = 12):
    return [
        (
            math.cos(math.pi - math.pi * index / segments) * half_width,
            spring_z + math.sin(math.pi - math.pi * index / segments) * rise,
        )
        for index in range(segments + 1)
    ]


def add_arch_back_wall(parent, mat, points):
    outline = [(-5.5, 0.0), (-5.5, points[0][1]), *points[1:-1], (5.5, points[-1][1]), (5.5, 0.0)]
    mesh = bpy.data.meshes.new("ArchedBackWallMesh")
    mesh.from_pydata(
        [(x, 3.28, z) for x, z in outline],
        [],
        [list(reversed(range(len(outline))))],
    )
    mesh.update()
    wall = bpy.data.objects.new("ArchedBackWall", mesh)
    link_object(wall, bpy.context.scene)
    return finish_mesh(wall, mat, parent)


def add_arch_rib(parent, name: str, y: float, points):
    add_box(f"{name}PostLeft", (0.28, 0.38, points[0][1]), (-5.28, y, points[0][1] / 2.0), MAT_WOOD_DARK, parent)
    add_box(f"{name}PostRight", (0.28, 0.38, points[-1][1]), (5.28, y, points[-1][1] / 2.0), MAT_WOOD_DARK, parent)
    for index, ((x1, z1), (x2, z2)) in enumerate(zip(points, points[1:]), 1):
        dx = x2 - x1
        dz = z2 - z1
        add_box(
            f"{name}Segment_{index:02d}",
            (math.hypot(dx, dz) + 0.08, 0.38, 0.26),
            ((x1 + x2) / 2.0, y, (z1 + z2) / 2.0),
            MAT_WOOD_DARK,
            parent,
            rotation=(0.0, -math.atan2(dz, dx), 0.0),
            bevel=0.035,
        )


def build_living_room(root, scene):
    add_room_shell(root)
    add_room_door(root, "DoorOutside", -3.55, MAT_WOOD)
    add_room_door(root, "DoorBedroom", 3.55, MAT_WOOD_LIGHT)
    add_stairs(root, "StairsDown", 0.0, 0.45)
    add_box("FireplaceBody", (1.65, 0.65, 2.35), (0.0, 2.62, 1.18), MAT_STONE_DARK, root)
    add_box("FireplaceOpening", (0.92, 0.18, 1.0), (0.0, 2.27, 0.62), MAT_WOOD_DARK, root)
    add_placeholder_group(root, scene, [
        ("FurnitureSlot_Table", (2.2, 1.45, 1.0), (-2.1, 0.2, 0.52)),
        ("FurnitureSlot_Chair", (1.0, 1.0, 1.4), (2.0, 0.1, 0.70)),
    ])


def build_bedroom(root, scene):
    add_room_shell(root, wall_mat=MAT_PLASTER)
    add_room_door(root, "DoorLiving", -3.75, MAT_WOOD_LIGHT)
    add_cylinder(
        "BedroomWindow",
        0.72,
        0.12,
        (2.85, 2.92, 2.20),
        MAT_GLASS,
        root,
        vertices=16,
        rotation=(math.pi / 2.0, 0.0, 0.0),
    )
    add_torus("BedroomWindowTrim", (2.85, 2.78, 2.20), (0.80, 0.80, 1.0), MAT_WOOD_LIGHT, root)
    add_box("BedFrame", (3.6, 2.15, 0.45), (1.45, 0.72, 0.28), MAT_WOOD_DARK, root)
    add_box("BedMattress", (3.25, 1.90, 0.42), (1.45, 0.72, 0.68), MAT_FABRIC_LIGHT, root)
    add_box("BedBlanket", (1.75, 1.94, 0.16), (2.10, 0.72, 0.96), MAT_FABRIC, root)
    add_placeholder_group(root, scene, [
        ("FurnitureSlot_Wardrobe", (1.5, 0.85, 2.8), (-1.75, 2.55, 1.40)),
        ("FurnitureSlot_Nightstand", (0.85, 0.85, 0.9), (3.65, 1.65, 0.46)),
    ])


def build_basement(root, scene):
    add_room_shell(root, wall_mat=MAT_BASEMENT, floor_mat=MAT_STONE_DARK)
    add_stairs(root, "StairsUp", -3.55, 1.55, ascending=True)
    for index, x in enumerate((-0.8, 0.55, 1.9)):
        add_box(f"StorageCrate_{index + 1}", (1.05, 1.05, 1.05), (x, 1.95, 0.54), MAT_WOOD_DARK, root)
    add_cylinder("StorageBarrel", 0.62, 1.25, (3.65, 2.10, 0.62), MAT_WOOD, root, vertices=12)
    add_placeholder_group(root, scene, [
        ("FurnitureSlot_Workbench", (2.6, 0.95, 1.25), (1.0, -0.75, 0.64)),
        ("FurnitureSlot_Shelves", (1.8, 0.72, 2.6), (4.05, 2.70, 1.30)),
    ])


def create_scene():
    generated_objects = []
    for obj in bpy.data.objects:
        ancestor = obj
        while ancestor:
            if ancestor.get("house_stage_root"):
                generated_objects.append(obj)
                break
            ancestor = ancestor.parent
    for obj in generated_objects:
        bpy.data.objects.remove(obj, do_unlink=True)

    old_scene = bpy.data.scenes.get(SCENE_NAME)
    if old_scene:
        for obj in list(old_scene.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.scenes.remove(old_scene, do_unlink=True)
    scene = bpy.data.scenes.new(SCENE_NAME)
    bpy.context.window.scene = scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0

    stage_roots = [make_root(name, scene) for name in ("Placeholder", "Stage1", "Stage2", "Stage3", "Stage4")]
    room_roots = [make_root(name, scene) for name in ("LivingRoom", "Bedroom", "Basement")]
    build_placeholder(stage_roots[0])
    build_stage_1(stage_roots[1])
    build_stage_2(stage_roots[2])
    build_stage_3(stage_roots[3])
    build_stage_4(stage_roots[4])
    build_living_room(room_roots[0], scene)
    build_bedroom(room_roots[1], scene)
    build_basement(room_roots[2], scene)

    roots = stage_roots + room_roots
    for root in roots:
        root.hide_viewport = True
        root.hide_render = True
    stage_roots[-1].hide_viewport = False
    stage_roots[-1].hide_render = False
    return scene, roots, stage_roots, room_roots


def export(scene, roots):
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    bpy.context.window.scene = scene
    bpy.ops.object.select_all(action="DESELECT")
    for root in roots:
        root.hide_viewport = False
        root.hide_render = False
        root.select_set(True)
        for child in root.children_recursive:
            child.select_set(True)
    bpy.context.view_layer.objects.active = roots[-1]
    bpy.ops.export_scene.gltf(
        filepath=str(GLB_PATH),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_cameras=False,
        export_lights=False,
        export_extras=True,
    )
    for root in roots:
        root.hide_viewport = True
        root.hide_render = True
    roots[4].hide_viewport = False
    roots[4].hide_render = False
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_PATH))


scene, export_roots, stage_roots, room_roots = create_scene()
export(scene, export_roots)

mesh_objects = [obj for obj in scene.objects if obj.type == "MESH"]
result = {
    "blend_path": str(BLEND_PATH),
    "glb_path": str(GLB_PATH),
    "stage_roots": [root.name for root in stage_roots],
    "room_roots": [root.name for root in room_roots],
    "mesh_count": len(mesh_objects),
    "vertex_count": sum(len(obj.data.vertices) for obj in mesh_objects),
    "polygon_count": sum(len(obj.data.polygons) for obj in mesh_objects),
}
