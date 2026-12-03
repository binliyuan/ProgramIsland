"""Bind the Tripo character GLB to the game's animation joints."""
import argparse
import json
import struct
from pathlib import Path

import numpy as np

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


def rig(source: Path, destination: Path) -> None:
    raw = source.read_bytes()
    magic, version, total = struct.unpack_from("<4sII", raw)
    if (magic, version, total) != (b"glTF", 2, len(raw)):
        raise ValueError("Expected a complete GLB 2.0 file")
    json_length, json_type = struct.unpack_from("<I4s", raw, 12)
    binary_length, binary_type = struct.unpack_from("<I4s", raw, 20 + json_length)
    if json_type != b"JSON" or binary_type != b"BIN\0":
        raise ValueError("Expected JSON and BIN chunks")
    document = json.loads(raw[20:20 + json_length])
    binary = bytearray(raw[28 + json_length:28 + json_length + binary_length])
    nodes = document["nodes"]
    if len(nodes) != 1 or nodes[0] != {"name": nodes[0]["name"], "mesh": 0}:
        raise ValueError("Expected the original single-mesh Tripo asset")
    primitive, = document["meshes"][0]["primitives"]
    position_info = document["accessors"][primitive["attributes"]["POSITION"]]
    view = document["bufferViews"][position_info["bufferView"]]
    if position_info["componentType"] != 5126:
        raise ValueError("Use the dequantized Tripo GLB")
    start = view.get("byteOffset", 0) + position_info.get("byteOffset", 0)
    position_data = np.ndarray((position_info["count"], 3), dtype="<f4", buffer=binary,
                               offset=start, strides=(view.get("byteStride", 12), 4))
    points = position_data.copy()
    minimum, maximum = points.min(axis=0), points.max(axis=0)
    # The bind joints use feet at ground level and +X forward, matching this asset.
    center = (minimum + maximum) / 2
    center[1] = minimum[1]
    points = (points - center) * (1.36 / (maximum[1] - minimum[1]))
    position_data[:] = points
    del position_data
    position_info["min"] = points.min(axis=0).tolist()
    position_info["max"] = points.max(axis=0).tolist()

    def accessor(data, dtype, component_type, kind):
        values = np.asarray(data, dtype=dtype)
        binary.extend(bytes(-len(binary) % 4))
        document["bufferViews"].append(
            {"buffer": 0, "byteOffset": len(binary), "byteLength": values.nbytes}
        )
        binary.extend(values.tobytes())
        document["accessors"].append(
            {"bufferView": len(document["bufferViews"]) - 1, "componentType": component_type,
             "count": len(values), "type": kind}
        )
        return len(document["accessors"]) - 1

    joints, weights = paint_weights(points)
    primitive["attributes"]["JOINTS_0"] = accessor(joints, "<u2", 5123, "VEC4")
    primitive["attributes"]["WEIGHTS_0"] = accessor(weights, "<f4", 5126, "VEC4")
    bind = np.tile(np.eye(4, dtype=np.float32), (len(BONES), 1, 1))
    bind[:, :3, 3] = -np.asarray(list(BONES.values()))
    inverse_bind = accessor(bind.transpose(0, 2, 1), "<f4", 5126, "MAT4")
    indices = list(range(3, 3 + len(BONES)))
    document["nodes"] = [
        {"name": "TripoBlueFin", "children": [1, 2]},
        {"name": "TripoMesh", "mesh": 0, "skin": 0},
        {"name": "MotionRig", "children": indices},
        *({"name": name, "translation": list(position)} for name, position in BONES.items()),
    ]
    document["skins"] = [{"skeleton": 2, "joints": indices, "inverseBindMatrices": inverse_bind}]
    document["scenes"] = [{"nodes": [0]}]
    document["scene"] = 0
    binary.extend(bytes(-len(binary) % 4))
    document["buffers"] = [{"byteLength": len(binary)}]
    header = json.dumps(document, separators=(",", ":")).encode()
    header += b" " * (-len(header) % 4)
    destination.write_bytes(
        struct.pack("<4sII", b"glTF", 2, 28 + len(header) + len(binary))
        + struct.pack("<I4s", len(header), b"JSON") + header
        + struct.pack("<I4s", len(binary), b"BIN\0") + binary
    )
    print(f"Wrote {destination} with {len(BONES)} bones and {len(points):,} skinned vertices")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    rig(args.input, args.output)
