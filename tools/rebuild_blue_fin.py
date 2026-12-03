"""Build a textured, skinned GLB from the approved orthographic turnaround.

Requires Pillow, numpy, scipy and scikit-image in the Python environment.
Usage: python tools/rebuild_blue_fin.py TURNAROUND.png OUTPUT.glb
"""
import argparse
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes

# Camera projections for the approved 1536×1024 sheet: front, right, rear.
FRAMES = ((0, 540, 285), (551, 969, 809), (1000, 1536, 1272))
FLOOR = 971
PIXELS = 690.0
BONES = {
    "Torso": (0, 0.54, 0), "Head": (0.045, 0.846, 0),
    "Hem": (0, 0.667, 0), "Bow": (0.147, 0.808, 0),
    "Tail": (-0.145, 0.594, 0), "Tuft": (-0.049, 1.218, 0),
    **{
        name + side: (x, y, z * sign)
        for side, sign in (("Left", -1), ("Right", 1))
        for name, x, y, z in (
            ("Hair", -0.075, 0.93, 0.195),
            ("Leg", 0, 0.410, 0.087), ("Ankle", 0.01, 0.157, 0.091),
            ("Arm", -0.018, 0.778, 0.132), ("Wrist", 0.014, 0.58, 0.251),
        )
    },
}


def extract_views(image):
    views = []
    for camera_index, (left, right, center) in enumerate(FRAMES):
        crop = image[:, left:right]
        # Neutral studio gradient varies with height. Identify colored and bright regions,
        # then fill enclosed foreground areas so white details are retained.
        background = np.median(np.concatenate((crop[:, :10], crop[:, -10:]), axis=1), axis=1)
        color_distance = np.linalg.norm(crop - background[:, None], axis=2)
        chroma = np.ptp(crop, axis=2)
        candidate = (color_distance > 20) | (chroma > 19)
        candidate[716:] |= (crop[716:, :, 0] - crop[716:, :, 2]) > 5.5
        shoe_ranges = [[(181, 277), (292, 388)], [(731, 893)], [(1139, 1257), (1281, 1390)]]
        shoe_zone = np.zeros(right - left, dtype=bool)
        for first, last in shoe_ranges[camera_index]:
            shoe_zone[first - left:last - left] = True
        candidate[926:] &= shoe_zone
        candidate[972:] = False
        regions, _ = ndi.label(ndi.binary_closing(candidate, iterations=3))
        areas = np.bincount(regions.ravel())
        areas[0] = 0
        silhouette = ndi.binary_fill_holes(areas[regions] > 600)
        signed_distance = ndi.distance_transform_edt(silhouette) - ndi.distance_transform_edt(~silhouette)
        views.append((crop, silhouette, signed_distance, center - left))
    return views


def rebuild_surface(views):
    pitch = 0.0063
    axes = [
        np.arange(-0.395, 0.256, pitch),
        np.arange(-0.025, 1.400, pitch),
        np.arange(-0.385, 0.390, pitch),
    ]
    x, y, z = np.meshgrid(*axes, indexing="ij", sparse=True)
    rows = np.broadcast_to(FLOOR - y * PIXELS, tuple(map(len, axes)))
    columns = [
        np.broadcast_to(views[0][3] - z * PIXELS, rows.shape),
        np.broadcast_to(views[1][3] + x * PIXELS, rows.shape),
        np.broadcast_to(views[2][3] + z * PIXELS, rows.shape),
    ]
    projections = [
        ndi.map_coordinates(view[2], [rows, column], order=1, mode="constant", cval=-35)
        for view, column in zip(views, columns)
    ]
    # Preserve the front silhouette while allowing the back view to define the rear hair and tail.
    rear_share = np.clip((-x - 0.004) / 0.18, 0, 1)
    front_to_back = projections[0] * (1 - rear_share) + projections[2] * rear_share
    volume = np.minimum(front_to_back, projections[1])
    volume = ndi.gaussian_filter(np.clip(volume, -22, 22), 0.85)
    vertices, indices, _, _ = marching_cubes(volume, level=0, spacing=(pitch,) * 3)
    vertices += np.array([axis[0] for axis in axes])
    gradient = np.gradient(volume)
    coords = ((vertices - [axis[0] for axis in axes]) / pitch).T
    normals = -np.stack([ndi.map_coordinates(channel, coords, order=1) for channel in gradient], axis=1)
    normals /= np.maximum(1e-7, np.linalg.norm(normals, axis=1, keepdims=True))
    face_direction = np.cross(vertices[indices[:, 1]] - vertices[indices[:, 0]],
                              vertices[indices[:, 2]] - vertices[indices[:, 0]])
    if np.median(np.sum(face_direction * normals[indices[:, 0]], axis=1)) < 0:
        indices = indices[:, [0, 2, 1]]
    return vertices, indices, normals


def paint_vertices(views, points, normals):
    row = FLOOR - points[:, 1] * PIXELS
    coords = [-points[:, 2], points[:, 0], points[:, 2]]
    facing = np.column_stack((normals[:, 0], np.abs(normals[:, 2]), -normals[:, 0]))
    weights = np.maximum(0, facing) ** 3 + 0.003
    x, y, z = points.T
    face = np.clip((x - 0.035) / 0.065, 0, 1) * np.clip((y - 0.82) / 0.075, 0, 1)
    face *= np.clip((1.095 - y) / 0.060, 0, 1) * np.clip((0.205 - np.abs(z)) / 0.060, 0, 1)
    # Keep one frontal expression across the face instead of cross-fading a second profile eye.
    weights[:, 0] += face * 2.8
    weights[:, 1] *= 1 - face * 0.97
    samples = []
    for view_index, ((crop, mask, distance, center), axis) in enumerate(zip(views, coords)):
        col = center + axis * PIXELS
        # Project to actual foreground pixels, avoiding background picked up at silhouette seams.
        valid = ndi.map_coordinates(distance, [row, col], order=1, cval=-100)
        mask_points = np.column_stack(np.nonzero(mask))
        sample_coords = np.column_stack((row, col))
        bad = valid < 2.5
        if np.any(bad):
            inside = np.column_stack(np.nonzero(distance > 2.5))
            tree = cKDTree(inside if len(inside) else mask_points)
            _, closest = tree.query(sample_coords[bad], workers=-1)
            sample_coords[bad] = (inside if len(inside) else mask_points)[closest]
        depth = [x, np.abs(z), -x][view_index]
        pixel_row = np.clip(np.rint(row).astype(int) // 4, 0, (crop.shape[0] - 1) // 4)
        pixel_col = np.clip(np.rint(col).astype(int) // 4, 0, (crop.shape[1] - 1) // 4)
        shape = ((crop.shape[0] + 3) // 4, (crop.shape[1] + 3) // 4)
        depth_map = np.full(shape, -np.inf)
        np.maximum.at(depth_map, (pixel_row, pixel_col), depth)
        front_depth = ndi.maximum_filter(depth_map, size=3)[pixel_row, pixel_col]
        visibility = np.exp(-np.maximum(0, front_depth - depth - 0.028) / 0.078)
        weights[:, view_index] *= np.exp(np.minimum(valid, 0) / 35) * visibility
        samples.append(np.stack([ndi.map_coordinates(crop[:, :, n], sample_coords.T, order=1)
                                 for n in range(3)], axis=1))
    srgb = np.einsum("nv,vnc->nc", weights, np.stack(samples)) / weights.sum(axis=1, keepdims=True) / 255
    linear = np.where(srgb > 0.04045, ((srgb + 0.055) / 1.055) ** 2.4, srgb / 12.92)
    return np.power(linear, 0.87)


def paint_weights(points):
    x, y, z = points.T
    lateral = np.abs(z)
    table = np.zeros((len(points), len(BONES)))
    ids = {name: index for index, name in enumerate(BONES)}

    def ramp(value, lo, hi):
        value = np.clip((value - lo) / (hi - lo), 0, 1)
        return value * value * (3 - 2 * value)

    table[:, ids["Torso"]] = 0.9
    table[:, ids["Head"]] = 4.0 * ramp(y, 0.825, 0.89)
    table[:, ids["Tuft"]] = 9.0 * ramp(y, 1.205, 1.31)
    table[:, ids["Hem"]] = 5.0 * ramp(0.65 - y, 0.0, 0.07) * ramp(y, 0.34, 0.43)
    table[:, ids["Tail"]] = 11.0 * ramp(-x, 0.13, 0.29) * ramp(y, 0.29, 0.35) * ramp(0.69 - y, 0, 0.09)
    table[:, ids["Bow"]] = 2.5 * ramp(x, 0.049, 0.115) * np.exp(-((y - 0.81) / 0.035) ** 2 - (z / 0.089) ** 2)
    for side, sign in (("Left", -1), ("Right", 1)):
        half = ramp(z * sign, -0.028, 0.028)
        table[:, ids["Leg" + side]] = 8 * ramp(0.47 - y, 0, 0.07) * half
        table[:, ids["Ankle" + side]] = 14 * ramp(0.19 - y, 0, 0.10) * half
        arm_zone = ramp(y, 0.49, 0.55) * ramp(0.87 - y, 0, 0.08) * ramp(lateral, 0.14, 0.23)
        arm_zone *= ramp(x, -0.15, -0.04)
        table[:, ids["Arm" + side]] = 8 * arm_zone * half
        table[:, ids["Wrist" + side]] = 13 * arm_zone * ramp(lateral, 0.234, 0.31) * ramp(0.68 - y, 0, 0.11) * half
        hair_zone = ramp(y, 0.58, 0.68) * ramp(1.17 - y, 0, 0.13)
        hair_zone *= np.maximum(ramp(-x, 0.04, 0.2), ramp(lateral, 0.18, 0.28))
        table[:, ids["Hair" + side]] = 10 * hair_zone * half
    joint_ids = np.argsort(table, axis=1)[:, -4:][:, ::-1]
    weights = np.take_along_axis(table, joint_ids, axis=1)
    weights /= weights.sum(axis=1, keepdims=True)
    return joint_ids, weights


def export(output, points, triangles, normals, colors, joints, weights):
    spec = {"asset": {"version": "2.0", "generator": "Blue Fin orthographic reconstruction"},
            "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [], "bufferViews": [], "accessors": []}
    binary = bytearray()

    def accessor(data, dtype, component_type, kind, with_range=False):
        array = np.asarray(data, dtype=dtype)
        raw = array.tobytes()
        spec["bufferViews"].append({"buffer": 0, "byteOffset": len(binary), "byteLength": len(raw)})
        binary.extend(raw)
        binary.extend(bytes(-len(binary) % 4))
        info = {"bufferView": len(spec["bufferViews"]) - 1, "componentType": component_type,
                "count": len(array), "type": kind}
        if with_range:
            info.update(min=array.min(axis=0).tolist(), max=array.max(axis=0).tolist())
        spec["accessors"].append(info)
        return len(spec["accessors"]) - 1

    matrices = np.tile(np.eye(4, dtype=np.float32), (len(BONES), 1, 1))
    matrices[:, :3, 3] = -np.asarray(list(BONES.values()))
    spec["nodes"] = [
        {"name": "BlueFinRebuilt", "children": [1, 2]},
        {"name": "ReconstructedMesh", "mesh": 0, "skin": 0},
        {"name": "MotionRig", "children": list(range(3, 3 + len(BONES)))},
        *({"name": name, "translation": list(location)} for name, location in BONES.items()),
    ]
    spec["skins"] = [{"joints": list(range(3, 3 + len(BONES))), "skeleton": 2,
                      "inverseBindMatrices": accessor(matrices.transpose(0, 2, 1), "<f4", 5126, "MAT4")}]
    spec["materials"] = [{"name": "Turnaround baked color", "extensions": {"KHR_materials_unlit": {}}}]
    spec["extensionsUsed"] = ["KHR_materials_unlit"]
    spec["meshes"] = [{"primitives": [{
        "attributes": {
            "POSITION": accessor(points, "<f4", 5126, "VEC3", True),
            "NORMAL": accessor(normals, "<f4", 5126, "VEC3"),
            "COLOR_0": accessor(colors, "<f4", 5126, "VEC3"),
            "JOINTS_0": accessor(joints, "<u2", 5123, "VEC4"),
            "WEIGHTS_0": accessor(weights, "<f4", 5126, "VEC4"),
        },
        "indices": accessor(triangles.ravel(), "<u4", 5125, "SCALAR"),
        "material": 0,
    }]}]
    spec["buffers"] = [{"byteLength": len(binary)}]
    json_bytes = json.dumps(spec, separators=(",", ":")).encode("utf-8")
    json_bytes += b" " * (-len(json_bytes) % 4)
    output.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(json_bytes) + len(binary))
                       + struct.pack("<I4s", len(json_bytes), b"JSON") + json_bytes
                       + struct.pack("<I4s", len(binary), b"BIN\0") + binary)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    image = Image.open(args.reference).convert("RGB")
    if image.size != (1536, 1024):
        parser.error("Expected the approved 1536×1024 front/right/rear turnaround.")
    views = extract_views(np.asarray(image, dtype=np.float32))
    points, triangles, normals = rebuild_surface(views)
    colors = paint_vertices(views, points, normals)
    export(args.output, points, triangles, normals, colors, *paint_weights(points))
    print(f"{args.output}: {len(points):,} vertices, {len(triangles):,} triangles, {len(BONES)} bones")


if __name__ == "__main__":
    main()
