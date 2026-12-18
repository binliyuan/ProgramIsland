"""Build the articulated game mesh with the two project's original drawings as UV maps.

Run from any directory with Python 3.9+. All construction coordinates are in the
front design's scale, x right, y down, z toward the viewer. The output is Y up.
No network access, packages, external models, or image conversion required.
"""
import json
import math
import struct
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "art-source/xiaoya"
OUT = ROOT / "assets/characters/xiaoya/xiaoya.glb"
SCALE = 1.85 / 1485
FLOOR = 1502
PI = math.pi
sin, cos = math.sin, math.cos
PIVOTS = {
    "Xiaoya": (None, (512, FLOOR, 0)),
    "Body": ("Xiaoya", (512, 780, 0)),
    "Head": ("Body", (520, 426, 0)),
    "Sprout": ("Head", (515, 111, 0)),
    "ScarfL": ("Body", (594, 475, -114)),
    "ScarfR": ("Body", (424, 475, -114)),
    "ArmL": ("Body", (639, 529, 0)),
    "ArmR": ("Body", (391, 529, 0)),
    "LegL": ("Xiaoya", (591, 851, 0)),
    "LegR": ("Xiaoya", (428, 851, 0)),
}


def diff(a, b):
    return tuple(x - y for x, y in zip(a, b))


def gltf(point, origin):
    x, y, z = diff(point, origin)
    return x * SCALE, -y * SCALE, z * SCALE


def normal(a, b):
    x, y, z = a
    u, v, w = b
    n = y * w - z * v, z * u - x * w, x * v - y * u
    length = math.sqrt(sum(k*k for k in n)) or 1.0
    return tuple(k/length for k in n)


def clamp(x, lo, hi):
    return max(lo, min(hi, x))


def proj(x, y, z):
    return x, y


def reverse(x, y, z):
    return 1230 - (x - 513) * 0.645, 16 + y * 0.65


def sample(x, y):
    return lambda *_: (x, y)


def affine(cx, cy, sx=0.95, sy=0.99):
    return lambda x, y, z: (cx + (x - cx) * sx, cy + (y - cy) * sy)


class Surface:
    def __init__(self):
        self.points = []
        self.normals = []
        self.coords = []
        self.faces = []


parts = defaultdict(Surface)


def skin(node, rows, uv=proj, rear=None, mirrored=False):
    """Join transverse rings. Split the seam for the back UV chart, not normals."""
    length = len(rows)
    n = len(rows[0])
    pivot = PIVOTS[node][1]
    pts = [[gltf(p, pivot) for p in ring] for ring in rows]
    for back in (False, True):
        uvmap = rear if back and rear else uv
        backside = back and rear is reverse
        target = parts[node, int(backside)]
        width, height = (1536, 1024) if backside else (1024, 1536)
        stride = n // 2 + 1
        start = len(target.points)
        for j in range(length):
            for i in range(stride):
                idx = (i + back * (n//2)) % n
                p = pts[j][idx]
                down = diff(pts[min(j + 1, length - 1)][idx], pts[max(j - 1, 0)][idx])
                across = diff(pts[j][(idx + 1) % n], pts[j][idx - 1])
                target.points.append(p)
                target.normals.append(normal(across, down) if mirrored else normal(down, across))
                u, v = uvmap(*rows[j][idx])
                target.coords.append((u/width, v/height))
                if i and j:
                    a = start + (j-1) * stride + i-1
                    b = a + stride
                    target.faces.extend([(a, a+1, b), (b, a+1, b+1)] if mirrored else
                                        [(a, b, a+1), (b, b+1, a+1)])


def interpolate(values, count=2):
    """Smooth through art-directed profiles, constraining overshoot near edges."""
    for i, (p, q) in enumerate(zip(values, values[1:])):
        before, after = values[max(0, i-1)], values[min(i+2, len(values)-1)]
        yield p
        for j in range(1, count):
            t = j/count
            result = []
            for a, b, c, d in zip(before, p, q, after):
                k = b + 0.5*t*((c-a) + t*((2*a-5*b+4*c-d) + t*(3*b-a-3*c+d)))
                result.append(clamp(k, min(b, c), max(b, c)))
            yield tuple(result)
    yield values[-1]


def rings(node, control, uv=proj, rear=None, tilt=0, shape=None, n=28, steps=2):
    # Sections are center x, center y, center z, lateral radius, depth radius.
    angle = math.radians(tilt)
    rows = []
    for cx, cy, cz, rx, rz in interpolate(control, steps):
        row = []
        for k in range(n):
            theta = -PI/2 + 2*PI*k/n
            s, f = sin(theta), cos(theta)
            x, y, z = cx + s*rx*cos(angle), cy - s*rx*sin(angle), cz + f*rz
            if shape:
                x, y, z = shape(x, y, z, s, f, cx, cy, cz)
            row.append((x, y, z))
        rows.append(row)
    skin(node, rows, uv, rear)


def ball(node, center, radii, uv, tilt=0, n=18):
    x, y, z = center
    w, h, d = radii
    a = math.radians(tilt)
    control = []
    for i in range(13):
        t = PI*(i + 0.015)/12.03
        control.append((x - h*cos(t)*sin(a), y - h*cos(t)*cos(a), z, w*sin(t), d*sin(t)))
    rings(node, control, uv, tilt=tilt, n=n, steps=1)


def head():
    # A rounded cranium and an independent open fringe surround the cheeks.
    rings("Head", [(519,140,-19,1,1),(519,176,-29,111,110),(518,225,-32,154,133),
                   (518,285,-43,165,124),(518,333,-51,149,106),(517,371,-60,116,81),
                   (514,408,-48,74,52),(514,421,-47,25,26),(516,425,-45,1,1)],
          lambda x,y,z:(385 + (x-351)*.08, 265 + (y-180)*.24), reverse, n=40)
    def cheeks(x,y,z,s,f,*_):
        nose = 9*math.exp(-((x-528)/10)**2-((y-350)/10)**2)
        return x,y,z + nose*max(0,f)
    rings("Head", [(522,198,38,10,21),(523,232,36,84,82),(523,273,26,107,103),
                   (524,312,22,113,118),(525,331,23,111,119),(526,344,25,108,116),
                   (526,351,22,106,117),(526,364,25,100,111),(525,383,29,87,102),
                   (526,398,40,73,82),(527,414,55,41,56),(528,423,71,9,20),
                   (528,424,76,1,1)], affine(523,330,.97,.98), sample(454,370), shape=cheeks, n=52)
    for x in [427,622]:
        ball("Head",(x,357,65),(26,30,28),affine(x,357,.72,.71))
    rings("Body",[(525,375,13,33,47),(525,428,14,35,46),(525,466,8,52,52)],
          lambda x,y,z:(clamp(x,501,551),clamp(y,423,439)))
    # Each fringe segment tapers to a curled tip. Surface colour follows the
    # hair in the drawing, with independent depth between overlapping locks.
    def hair(x, y, z):
        return (x, y) if y < 315 else (x, 305 + (y-315)*.25)
    bangs = [
        [(519,172,98,11,5),(516,214,137,54,34),(511,244,147,43,33),
         (510,280,151,28,19),(524,310,152,13,9),(545,325,153,1,1)],
        [(549,181,89,20,9),(563,213,129,26,27),(569,243,141,15,23),
         (578,275,144,8,10),(573,290,144,1,1)],
        [(469,201,85,14,7),(450,246,119,27,29),(425,270,116,24,22),
         (385,280,95,22,18),(353,275,74,1,1)],
        [(459,219,79,15,6),(433,256,90,26,35),(424,295,86,24,33),
         (428,328,89,15,16),(445,359,83,1,1)],
        [(593,201,89,12,6),(611,230,105,30,24),(639,253,99,25,23),
         (663,257,82,19,17),(689,245,51,1,1)],
        [(583,204,92,14,6),(602,246,111,24,27),(621,286,92,19,29),
         (618,324,86,16,20),(605,356,82,1,1)]
    ]
    for lock in bangs:
        rings("Head", lock, hair, sample(402,305), n=18)
    for side in [-1,1]:
        for i in range(4):
            x = 519 + side * (130-6*i)
            y = 215 + 21*i
            for z in (31,-44):
                rings("Head",[(x-side*35,y,z,8,10),(x,y+31,z,35,48),
                              (x+side*11,y+48,z,28,39),(x+side*30,y+61,z,14,19),
                              (x+side*46,y+51,z,1,1)],
                      lambda a,b,c:(clamp(a,383,655),clamp(b,260,318)),sample(391,300),n=16)
        for i in range(4):
            x = 519 + side * (126 - 22*i)
            y = 334+14*i
            rings("Head",[(x,y-50,-51,20,36),(x,y,-36,26,46),
                          (x-side*4,y+22,-32,16,29),(x+side*18,y+40,-35,1,1)],
                  sample(385,290),sample(385,290),n=14)
    # A sloping beret brim, fullest at the back.
    def cap(x,y,z,s,f,cx,cy,cz):
        depth = (cy-96)/190
        return x, y - 31*s*depth - (73*f if f > 0 else 29*f)*depth - 14*max(0,f)*depth*s, z
    rings("Head", [(513,96,-8,1,1),(501,104,-11,75,69),(501,127,-18,125,115),
                   (500,160,-25,159,143),(498,201,-25,178,166),(497,232,-25,183,180),
                   (497,259,-22,177,180),(500,276,-16,165,170),(507,280,-13,147,142),
                   (510,264,-16,122,115)], affine(501,189,.965,.94),reverse, shape=cap,n=56)
    rings("Sprout",[(517,84,11,6,6),(514,94,7,8,8),(514,113,5,8,8)],
          sample(512,101),n=12)
    for side in [-1,1]:
        leaves = []
        for k in range(23):
            t = (k+.01)/22.02
            spread = max(.004,sin(PI*t))**1.2
            row=[]
            for j in range(16):
                a = -PI/2 + j*PI/8
                x = 515 + side*t*(132 if side<0 else 112)
                y = 95 - (38 if side<0 else 70) * math.sqrt(t) - 18*sin(PI*t)
                y += side * 19*spread*sin(a)
                z = 8 + 17*sin(PI*t) + 6*spread*cos(a) + 12*spread*abs(sin(a))
                row.append((x,y,z))
            leaves.append(row)
        skin("Sprout",leaves,lambda x,y,z:(448 + (x-518)*.18,clamp(57+(y-56)*.3,43,70)))


def torso():
    def vest(x,y,z):
        # Keep the satchel and side tails out of the shirt's UVs.
        return clamp(x,451 if y>762 else 409,605),clamp(y,492,804)
    rings("Body",[(519,448,0,73,66),(518,505,0,137,93),(515,582,0,125,107),
                  (516,696,0,110,100),(517,762,0,126,111),(518,777,0,118,103),
                  (519,797,0,127,105),(519,827,0,128,110),(519,830,0,75,65)],
          vest, reverse,n=36)
    def cape(x,y,z,s,f,cx,cy,cz):
        fold = 4*sin(s*PI*5)
        drop = clamp((y-490)/177,0,1)
        return x,y - drop*90*abs(s)**2.6,z+fold
    rings("Body",[(518,456,-10,85,77),(518,487,-7,130,118),(517,525,-4,156,136),
                  (516,584,-2,191,143),(516,647,-5,226,148),(516,685,-4,243,152),
                  (516,689,-5,238,148),(516,680,-5,214,126)],
          affine(516,561,.961,.957), sample(396,555),shape=cape,n=56)
    def wool(x,y,z,s,f,cx,cy,cz):
        return x,y+18*(1-abs(s))*f,z
    rings("Body",[(521,426,1,41,69),(520,430,-5,86,91),(521,452,1,105,112),
                  (523,457,0,109,118),(522,471,2,121,134),(521,482,4,128,138),
                  (519,489,4,119,133),(521,490,4,92,112)],
          affine(522,461,.91,.93),reverse,shape=wool,n=40)
    for side, x in [("L",566),("R",485)]:
        ball("Body",(x,526,133),(10,12,7),affine(x,526,.92,.93))
    ball("Body",(526,525,136),(7,10,7),sample(528,530))
    # The satchel sits on the right hip, in front of the knee.
    rings("Body",[(385,742,91,10,10),(380,752,100,50,47),(377,770,108,69,55),
                  (366,826,119,71,52),(355,879,118,64,46),(354,900,119,57,43),
                  (355,917,121,36,26),(355,919,123,1,1)],
          lambda x,y,z:(366+0.85*(x-370),clamp(832+0.90*(y-830),769,900)),sample(355,883),n=32)
    rings("Body",[(422,795,129,5,6),(416,845,144,8,6),(420,860,155,12,10),
                  (424,871,168,13,15),(424,891,172,29,26),(424,915,167,33,29),
                  (424,938,156,20,17),(424,946,155,1,1)],
          lambda x,y,z:(clamp(x,401,448),clamp(y,790,930)),sample(422,929),n=24)
    rings("Body",[(516,768,0,76,77),(515,794,0,125,93),(509,845,0,137,100),
                  (509,890,0,137,92),(509,919,0,113,72),(509,933,0,38,32)],
          lambda x,y,z:(551+0.43*(x-509),clamp(y,838,928)),sample(603,910),n=32)


def limb(sign, suffix):
    def u(side_x):
        return side_x if sign == -1 else 1024-side_x

    def sweep(part, centers, mapping=proj, rear=None, tilt=0, n=22):
        rings(part+suffix, [(u(x),y,z,w,d) for x,y,z,w,d in centers],
              mapping,rear,tilt=sign*tilt,n=n)

    # Scarf ends fan behind the coat with individual gold fringes.
    def cloth(x,y,z):
        return 269+0.57*(x-269)+max(0,903-y)*.01,clamp(y,910,970)
    def scarf(x,y,z):
        return (281, 900) if y<897 else cloth(1024-x if sign>0 else x,y,z)
    sweep("Scarf",[(455,473,-87,22,16),(410,525,-133,42,20),(392,649,-166,46,16),
                   (351,752,-122,48,15),(307,838,-114,54,14),(274,902,-122,55,13),
                   (270,942,-136,54,10),(269,974,-144,55,9)],scarf,scarf,tilt=19,n=18)
    for i in range(5):
        x,y=227+22*i,961+7*i
        sweep("Scarf",[(x,y,-144,5,5),(x-5,y+13,-143,4,4),(x-7,y+19,-142,6,6),
                       (x-12,y+44,-141,9,8),(x-17,y+65,-139,10,8)],
              sample(310,954),tilt=17,n=10)

    # Each arm has its pivot in the shoulder, under the cape.
    sweep("Arm",[(415,531,-2,16,24),(373,582,-6,36,52),(336,631,-3,60,65),
                 (308,656,2,69,69),(285,693,3,58,50),(272,699,3,37,38)],
          lambda x,y,z:(clamp(u(x),258,326),clamp(y,642,689)),sample(308,665),tilt=37)
    sweep("Arm",[(282,682,4,36,33),(274,693,6,43,42),(254,721,6,44,39),
                 (252,728,7,36,36),(252,726,8,23,28)],
          affine(u(266),710,.88,.80),sample(263,707),tilt=39)
    arm_uv=lambda x,y,z:(195 + 0.08*(u(x)-195), clamp(y,778,806))
    sweep("Arm",[(264,709,3,30,30),(238,740,7,27,27),(213,767,8,21,23),
                 (194,790,11,19,21),(173,815,16,23,19),(158,836,16,21,14),
                 (151,843,15,13,9)],arm_uv,arm_uv,tilt=39)
    sweep("Arm",[(190,807,19,11,10),(193,824,26,12,10),(188,851,31,9,8),
                 (184,868,29,7,7),(184,873,28,2,2)],sample(186,831),tilt=-8,n=12)
    for finger in range(4):
        x=146+9*finger
        y=824+6*finger
        tip=882 + (0,17,16,5)[finger]
        sweep("Arm",[(x,y,14,7,8),(x-14,y+22,14,7,7),
                     (x-28,tip-9,12,5,6),(x-31,tip,13,3,4)],
              sample(159,836),tilt=24,n=10)

    # Puffed breeches, calves, sock cuffs, buckle boots and rounded soles.
    pants=lambda x,y,z:(590+0.60*(429-u(x)),clamp(y,844,983))
    sweep("Leg",[(435,812,0,44,59),(433,842,0,74,88),(428,907,0,84,93),
                 (419,958,0,81,91),(420,1005,0,74,80),(421,1022,0,62,63)],
          pants,pants,n=26)
    sweep("Leg",[(422,986,0,67,78),(421,993,0,82,87),(419,1033,0,82,87),
                 (419,1042,0,80,86),(418,1046,0,58,63)],
          lambda x,y,z:(clamp(u(x),349,488),clamp(y,1005,1034)),sample(442,1020),tilt=6)
    sweep("Leg",[(426,1017,1,47,52),(423,1070,2,43,47),(416,1099,5,42,44),
                 (410,1125,0,42,45),(405,1171,0,42,43),(402,1218,0,36,38)],
          lambda x,y,z:(413+0.31*(u(x)-412), clamp(y,1055,1164)),sample(403,1127))
    sweep("Leg",[(401,1174,0,39,46),(401,1180,0,46,50),(400,1197,0,45,50),
                 (401,1234,0,41,45),(400,1262,0,43,48)],
          lambda x,y,z:(clamp(u(x),366,436),clamp(y,1189,1233)),sample(405,1209))
    boot=lambda x,y,z:(clamp(u(x),347,424),clamp(y,1246,1462))
    sweep("Leg",[(393,1234,-4,41,49),(392,1244,-5,53,58),(393,1262,0,52,59),
                 (392,1272,0,55,60),(391,1280,0,57,62),(390,1298,0,54,61),
                 (390,1351,5,48,59),(389,1392,15,52,77),(386,1415,31,55,92),
                 (384,1432,46,58,108),(382,1459,51,61,111),(382,1471,51,58,108)],
          boot,sample(363,1362),n=32)
    sweep("Leg",[(383,1460,51,58,106),(382,1466,50,64,116),(382,1488,50,64,116),
                 (382,1499,50,61,112),(382,1502,50,48,93),(382,1502,50,1,1)],
          lambda x,y,z:(clamp(u(x),336,431),clamp(y,1470,1497)),sample(399,1487),n=26)


def glb():
    doc = {
        "asset": {"version":"2.0","generator":"Sprout Island | tools/build_xiaoya.py"},
        "scene":0, "scenes":[{"nodes":[0]}], "nodes":[], "meshes":[], "accessors":[],
        "bufferViews":[], "images":[], "textures":[], "materials":[],
    }
    data = bytearray()

    def view(payload):
        n = len(doc["bufferViews"])
        doc["bufferViews"].append({"buffer":0,"byteOffset":len(data),"byteLength":len(payload)})
        data.extend(payload)
        data.extend(b"\0" * (-len(data) % 4))
        return n

    def accessor(rows, kind):
        index = kind == "SCALAR"
        pack = struct.Struct("<3I" if index else "<%sf" % len(rows[0])).pack
        n = len(doc["accessors"])
        attr = {
            "bufferView":view(b"".join(pack(*row) for row in rows)),
            "componentType":5125 if index else 5126,
            "count":3*len(rows) if index else len(rows), "type":kind,
        }
        if kind == "VEC3":
            attr["min"] = list(map(min,zip(*rows)))
            attr["max"] = list(map(max,zip(*rows)))
        doc["accessors"].append(attr)
        return n

    for i, label in enumerate(["front", "turnaround"]):
        path = ART / ("xiaoya-" + label + ".png")
        doc["images"].append({"name":path.stem,"bufferView":view(path.read_bytes()),"mimeType":"image/png"})
        doc["textures"].append({"source":i})
        doc["materials"].append({"name":"Sprout-"+label,
                                 "pbrMetallicRoughness":{"baseColorTexture":{"index":i},
                                                          "baseColorFactor":[0.64,0.64,0.64,1.0],
                                                          "metallicFactor":0,"roughnessFactor":0.9},
                                 "emissiveTexture":{"index":i},"emissiveFactor":[0.17,0.17,0.17]})
    for node, (parent,pivot) in PIVOTS.items():
        item = {"name":node}
        if parent:
            item["translation"] = gltf(pivot, PIVOTS[parent][1])
        children = [i for i,(p,_) in enumerate(PIVOTS.values()) if p == node]
        if children:
            item["children"] = children
        primitives = []
        for (owner,tex),part in parts.items():
            if owner == node:
                primitives.append({
                    "attributes":{"POSITION":accessor(part.points,"VEC3"),
                                  "NORMAL":accessor(part.normals,"VEC3"),
                                  "TEXCOORD_0":accessor(part.coords,"VEC2")},
                    "indices":accessor(part.faces,"SCALAR"),"material":tex,
                })
        if primitives:
            item["mesh"]=len(doc["meshes"])
            doc["meshes"].append({"name":node,"primitives":primitives})
        doc["nodes"].append(item)
    doc["buffers"]=[{"byteLength":len(data)}]
    meta=json.dumps(doc,separators=(",",":")).encode()
    meta+=b" "*(-len(meta)%4)
    header=struct.pack("<4sIII4s",b"glTF",2,28+len(meta)+len(data),len(meta),b"JSON")
    OUT.parent.mkdir(exist_ok=True,parents=True)
    OUT.write_bytes(header+meta+struct.pack("<I4s",len(data),b"BIN\0")+data)
    print(OUT.name, sum(len(item.faces) for item in parts.values()), "triangles")


if __name__ == "__main__":
    head()
    torso()
    limb(-1, "R")
    limb(1, "L")
    glb()
