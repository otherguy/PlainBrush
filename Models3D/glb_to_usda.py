"""Writes the named meshes of a GLB file as USDA. RealityKit reads USD, which Sculta does not write."""
import json
import struct
import sys

ITEM = {5123: ("H", 2), 5125: ("I", 4), 5126: ("f", 4)}
WIDTH = {"SCALAR": 1, "VEC3": 3}


def main(source, target):
    data = open(source, "rb").read()
    json_length = struct.unpack_from("<I", data, 12)[0]
    document = json.loads(data[20:20 + json_length])
    binary = data[28 + json_length:]

    def values(index):
        accessor = document["accessors"][index]
        view = document["bufferViews"][accessor["bufferView"]]
        code, size = ITEM[accessor["componentType"]]
        count = accessor["count"] * WIDTH[accessor["type"]]
        assert "byteStride" not in view, "interleaved data is not supported"
        return struct.unpack_from(f"<{count}{code}", binary, view.get("byteOffset", 0) + accessor.get("byteOffset", 0))

    def vectors(numbers):
        return ", ".join("(%.6g, %.6g, %.6g)" % numbers[i:i + 3] for i in range(0, len(numbers), 3))

    meshes = [(node, *document["meshes"][node["mesh"]]["primitives"]) for node in document["nodes"]]
    points = {node["name"]: values(primitive["attributes"]["POSITION"]) for node, primitive in meshes}
    top = max(max(numbers[1::3]) for numbers in points.values())

    lines = ['#usda 1.0', '(', '    defaultPrim = "Model"', '    metersPerUnit = 1', '    upAxis = "Y"', ')', '', 'def Xform "Model"', '{']
    for node, primitive in meshes:
        assert not {"translation", "rotation", "scale", "matrix"} & node.keys(), "node transforms are not supported"
        indices = values(primitive["indices"])
        lines += [
            f'    def Mesh "{node["name"]}"', '    {',
            '        uniform token subdivisionScheme = "none"',
            f'        int[] faceVertexCounts = [{", ".join(["3"] * (len(indices) // 3))}]',
            f'        int[] faceVertexIndices = [{", ".join(map(str, indices))}]',
            f'        point3f[] points = [{vectors(points[node["name"]])}]',
            f'        normal3f[] normals = [{vectors(values(primitive["attributes"]["NORMAL"]))}] (interpolation = "vertex")',
            # The height as texture coordinate, so that the app can colour a part with a gradient.
            f'        texCoord2f[] primvars:st = [{", ".join("(0.5, %.4g)" % (y / top) for y in points[node["name"]][1::3])}] (interpolation = "vertex")',
            '    }',
        ]
    open(target, "w").write("\n".join(lines + ["}", ""]))


main(*sys.argv[1:])
