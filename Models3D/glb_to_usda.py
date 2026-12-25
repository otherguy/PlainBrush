"""Writes the named meshes of a GLB file as USDA. RealityKit reads USD, which Sculta does not write."""
import json
import struct
import sys

ITEM = {5123: "H", 5125: "I", 5126: "f"}
WIDTH = {"SCALAR": 1, "VEC3": 3}


def bristle_coordinate(point, normal):
    """Places the end of a bristle in the left 20 mm of a map of 33 x 35 mm, and its side in the right 13 mm.

    The map shows an end from the front. It shows a side with the length of the bristle from left to right.
    """
    x, height, depth = (1000 * value for value in point)
    if normal[2] > 0.7:
        return (x + 10) / 33, (height - 250) / 35
    along = x + 267 if abs(normal[1]) > abs(normal[0]) else height
    return (20 + depth - 1.2) / 33, (along - 250) / 35


def main(source, target):
    data = open(source, "rb").read()
    json_length = struct.unpack_from("<I", data, 12)[0]
    document = json.loads(data[20:20 + json_length])
    binary = data[28 + json_length:]

    def values(index):
        accessor = document["accessors"][index]
        view = document["bufferViews"][accessor["bufferView"]]
        code = ITEM[accessor["componentType"]]
        count = accessor["count"] * WIDTH[accessor["type"]]
        assert "byteStride" not in view, "interleaved data is not supported"
        return struct.unpack_from(f"<{count}{code}", binary, view.get("byteOffset", 0) + accessor.get("byteOffset", 0))

    def triples(numbers):
        return [numbers[i:i + 3] for i in range(0, len(numbers), 3)]

    def vectors(items):
        return ", ".join("(" + ", ".join("%.6g" % value for value in item) + ")" for item in items)

    meshes = [(node, *document["meshes"][node["mesh"]]["primitives"]) for node in document["nodes"]]
    points = {node["name"]: triples(values(primitive["attributes"]["POSITION"])) for node, primitive in meshes}
    low, high = ([edge(point[axis] for part in points.values() for point in part) for axis in range(2)] for edge in (min, max))

    def coordinates(name, normals):
        if name.startswith("tufts"):
            return [bristle_coordinate(*pair) for pair in zip(points[name], normals)]
        # The position in the front view of the model, so that the app can print on a part or colour it by height.
        return [[(point[axis] - low[axis]) / (high[axis] - low[axis]) for axis in range(2)] for point in points[name]]

    lines = ['#usda 1.0', '(', '    defaultPrim = "Model"', '    metersPerUnit = 1', '    upAxis = "Y"', ')', '', 'def Xform "Model"', '{']
    for node, primitive in meshes:
        assert not {"translation", "rotation", "scale", "matrix"} & node.keys(), "node transforms are not supported"
        indices = values(primitive["indices"])
        normals = triples(values(primitive["attributes"]["NORMAL"]))
        lines += [
            f'    def Mesh "{node["name"]}"', '    {',
            '        uniform token subdivisionScheme = "none"',
            f'        int[] faceVertexCounts = [{", ".join(["3"] * (len(indices) // 3))}]',
            f'        int[] faceVertexIndices = [{", ".join(map(str, indices))}]',
            f'        point3f[] points = [{vectors(points[node["name"]])}]',
            f'        normal3f[] normals = [{vectors(normals)}] (interpolation = "vertex")',
            f'        texCoord2f[] primvars:st = [{vectors(coordinates(node["name"], normals))}] (interpolation = "vertex")',
            '    }',
        ]
    open(target, "w").write("\n".join(lines + ["}", ""]))


main(*sys.argv[1:])
