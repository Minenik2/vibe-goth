"""Hall of the Long Margin: a looping 5x4 hedge-maze of stone walls on the
gallery level, with a west annex and a long east annex hall that loops the
east side of the maze."""
import math
import random
from mathutils import Vector
from builder import TAU, PI, D2R
import ornaments as orn
from ink_layout import *
from ink_deco import (wall_vine_on_line, rose_xy, brazier_with_col,
                      lantern_with_col, gate_arch_line)

MZ_SEED = 137
MZ_EXTRA_LOOPS = 5
MZ_DOOR = (-1.6, 1.6)


def maze_graph(seed=MZ_SEED, extra_loops=MZ_EXTRA_LOOPS):
    """Seeded DFS spanning tree over the 5x4 cell grid plus a few extra
    openings for loops / shortcuts.  Returns (v_open, h_open):
      v_open: set of (i, r) -> opening in vertical wall line i (1..4) at row r
      h_open: set of (c, j) -> opening in horizontal wall line j (1..4) at col c
    The south entry is cell (2, 0); the north exit is cell (2, 3)."""
    rnd = random.Random(seed)
    cols, rows = 5, 4
    start = (2, 0)
    visited = {start}
    stack = [start]
    v_open = set()
    h_open = set()
    while stack:
        c, r = stack[-1]
        nb = []
        for dc, dr in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            cc, rr = c + dc, r + dr
            if 0 <= cc < cols and 0 <= rr < rows and (cc, rr) not in visited:
                nb.append((cc, rr))
        if not nb:
            stack.pop()
            continue
        cc, rr = rnd.choice(nb)
        visited.add((cc, rr))
        if cc != c:
            v_open.add((max(c, cc), r))
        else:
            h_open.add((c, max(r, rr)))
        stack.append((cc, rr))
    cand = [("v", i, r) for i in range(1, cols) for r in range(rows) if (i, r) not in v_open]
    cand += [("h", c, j) for c in range(cols) for j in range(1, rows) if (c, j) not in h_open]
    rnd.shuffle(cand)
    added = 0
    for kind, a, bb in cand:
        if added >= extra_loops:
            break
        if kind == "v":
            v_open.add((a, bb))
        else:
            h_open.add((a, bb))
        added += 1
    return v_open, h_open


def _maze_wall(b, axis, fixed, a0, a1, gaps, z0, z1):
    wall_run(b, axis, fixed, a0, a1, gaps, z0, z1, MZ_T, "StoneAsh", "ENV_Maze", "COL_MazeWalls",
             base_mat="StoneDark", cap_mat="InkBlack", base_h=0.5, cap_h=0.22)


def build_maze(b, kit):
    G = "ENV_Maze"
    z0 = GAL_Z
    z1 = GAL_Z + MZ_H
    v_open, h_open = maze_graph()
    # ---------------- floors ----------------
    floor_rect(b, MZ_OX0, MZ_OX1, MZ_OY0, MZ_OY1, GAL_Z - 0.006, "StoneDark", G,
               col_name="COL_MazeFloor", z_col=GAL_Z)
    # margin marks: a small pale seal at each cell centre
    for c in range(5):
        for r in range(4):
            cx, cy = MZ_XC[c], MZ_YC[r]
            b.annulus((cx, cy, GAL_Z - 0.002), 0.52, 0.60, "InkBlack", G, seg=24)
            b.annulus((cx, cy, GAL_Z - 0.002), 0.44, 0.47, "PaleGold", G, seg=24)
            for k in range(4):
                a = TAU * k / 4 + PI / 4
                b.plane_strip((cx, cy, GAL_Z - 0.004), (1, 0, 0), (0, 1, 0),
                              (math.cos(a) * 0.14, math.sin(a) * 0.14),
                              (math.cos(a) * 0.42, math.sin(a) * 0.42), 0.05, 0.004, "InkBlack", G, normal=(0, 0, 1))
    # ---------------- perimeter walls ----------------
    # south boundary (shared with the landing chambers), with the landing mouth
    # and the two chamber doorways into the maze's south row
    _maze_wall(b, 'x', MZ_YL[0], ANX_X0 - 0.5, MZ_OX1,
               [MZ_DOOR, LCH_MAZE_DOOR_W, LCH_MAZE_DOOR_E], z0, z1)
    # north boundary with the exit mouth
    _maze_wall(b, 'x', MZ_YL[4], -MZ_OX1, MZ_OX1, [MZ_DOOR], z0, z1)
    # west boundary (west annex door) and east boundary (east annex doorways)
    _maze_wall(b, 'y', MZ_XL[0], MZ_YL[0], MZ_YL[4], [(ANX_DOOR_Y0, ANX_DOOR_Y1)], z0, z1)
    _maze_wall(b, 'y', MZ_XL[5], MZ_YL[0], MZ_YL[4], EANX_DOOR_Y, z0, z1)
    # ---------------- interior walls ----------------
    for i in range(1, 5):
        for r in range(4):
            if (i, r) in v_open:
                continue
            _maze_wall(b, 'y', MZ_XL[i], MZ_YL[r], MZ_YL[r + 1], [], z0, z1)
    for j in range(1, 4):
        for c in range(5):
            if (c, j) in h_open:
                continue
            _maze_wall(b, 'x', MZ_YL[j], MZ_XL[c], MZ_XL[c + 1], [], z0, z1)

    # ---------------- moss / thorns in the dead ends ----------------
    dead_ends = []
    for c in range(5):
        for r in range(4):
            deg = 0
            if (c, r) == (2, 0):
                deg += 1          # south mouth
            if (c, r) == (2, 3):
                deg += 1          # north mouth
            if c + 1 < 5 and (c + 1, r) in v_open:
                deg += 1
            if c - 1 >= 0 and (c, r) in v_open:
                deg += 1
            if r + 1 < 4 and (c, r + 1) in h_open:
                deg += 1
            if r - 1 >= 0 and (c, r) in h_open:
                deg += 1
            if deg <= 1:
                dead_ends.append((c, r))

    # ---------------- rib lattice over the maze (visual only) ----------------
    for c in range(5):
        for r in range(4):
            cx, cy = MZ_XC[c], MZ_YC[r]
            orn.arch_rib(b, (MZ_XL[c], cy, z1), (MZ_XL[c + 1], cy, z1), 1.55,
                         mat="InkBlack", group="ENV_MazeRibs", thick=0.13, second=True, finial=False)
            orn.arch_rib(b, (cx, MZ_YL[r], z1), (cx, MZ_YL[r + 1], z1), 1.35,
                         mat="InkBlack", group="ENV_MazeRibs", thick=0.13, second=True, finial=False)
    # gold finial studs at interior wall junctions
    for i in range(1, 5):
        for j in range(1, 4):
            b.sphere((MZ_XL[i], MZ_YL[j], z1 + 0.14), 0.17, "PaleGold", G, u=8, v=5)
            b.cone_between((MZ_XL[i], MZ_YL[j], z1 + 0.25), (MZ_XL[i], MZ_YL[j], z1 + 0.95), 0.1,
                           "InkBlack", G, seg=5)
    # pointed arches at both mouths
    orn.arch_rib(b, (MZ_DOOR[0] - 0.35, MZ_YL[0], z1 - 0.55), (MZ_DOOR[1] + 0.35, MZ_YL[0], z1 - 0.55), 1.2,
                 mat="InkBlack", group="ENV_Arches", thick=0.17, second=True)
    orn.arch_rib(b, (MZ_DOOR[0] - 0.35, MZ_YL[4], z1 - 0.55), (MZ_DOOR[1] + 0.35, MZ_YL[4], z1 - 0.55), 1.2,
                 mat="InkBlack", group="ENV_Arches", thick=0.17, second=True)
    # small rose high above the south mouth (on the wall band over the entry)
    b.box((0.0, MZ_YL[0] - 0.42, z1 + 0.42), (MZ_DOOR[1] - MZ_DOOR[0] + 1.5, 0.5, 0.72), "InkBlack", G)
    rose_xy(b, (0.0, MZ_YL[0] - 0.68, z1 + 0.42), "S", 0.34, spokes=8, scrolls=0)

    # ---------------- west annex (quiet candle-lit side room) ----------------
    AG = "ENV_MazeAnnex"
    ax0, ax1 = ANX_X0, ANX_X1
    ay0, ay1 = ANX_Y0, ANX_Y1
    az1 = GAL_Z + ANX_H
    floor_rect(b, ax0 - 0.45, ax1 + 0.2, ay0 - 0.4, ay1 + 0.45, GAL_Z - 0.004, "StoneAsh", AG,
               col_name="COL_MazeAnnexFloor", z_col=GAL_Z)
    # west + north walls of the annex
    wall_run(b, 'y', ax0 - 0.225, ay0 - 0.25, ay1 + 0.45, [], GAL_Z, az1, MZ_T, "StoneAsh", AG,
             "COL_MazeWalls", base_mat="StoneDark", cap_mat="InkBlack", base_h=0.45, cap_h=0.2)
    wall_run(b, 'x', ay1 + 0.225, ax0 - 0.45, ax1 + 0.1, [], GAL_Z, az1, MZ_T, "StoneAsh", AG,
             "COL_MazeWalls", base_mat="StoneDark", cap_mat="InkBlack", base_h=0.45, cap_h=0.2)
    # ceiling slab
    b.box(((ax0 - 0.45 + ax1) * 0.5, (ay0 - 0.2 + ay1 + 0.45) * 0.5, az1 + 0.17),
          (ax1 - ax0 + 0.5, ay1 - ay0 + 0.7, 0.3), "StoneDark", AG)
    # door frame: pilasters + pointed arch over the annex door
    for yy in (ANX_DOOR_Y0 - 0.3, ANX_DOOR_Y1 + 0.3):
        b.box((MZ_XL[0] + 0.28, yy, GAL_Z + ANX_H * 0.5), (0.3, 0.6, ANX_H), "StonePale", AG)
        b.box((MZ_XL[0] + 0.3, yy, GAL_Z + ANX_H - 0.3), (0.36, 0.76, 0.3), "InkBlack", AG)
    orn.arch_rib(b, (MZ_XL[0] + 0.26, ANX_DOOR_Y0, GAL_Z + 2.35), (MZ_XL[0] + 0.26, ANX_DOOR_Y1, GAL_Z + 2.35),
                 0.72, mat="InkBlack", group="ENV_Arches", thick=0.15, second=True)
    # annex interior: rose on the west wall, candles, vines and a lantern
    rose_xy(b, (ax0 + 0.06, (ay0 + ay1) * 0.5 + 0.35, GAL_Z + 2.15), "E", 0.95, spokes=12, scrolls=6, seed=41)
    wall_vine_on_line(b, (ax0 + 0.03, ay0 + 0.5, GAL_Z + 1.0), (0, 1, 0), (0, 0, 1), (1, 0, 0), 3.1, 1.9,
                      flip=1, waves=1.2, curls=2, curl_r=0.35)
    wall_vine_on_line(b, (ax0 + 0.9, ay1 - 0.05, GAL_Z + 1.0), (1, 0, 0), (0, 0, 1), (0, -1, 0), 4.0, 1.9,
                      flip=1, waves=1.3, curls=2, curl_r=0.36)
    # low stone bench at the back of the room
    b.box((ax0 + 0.85, ay0 + 2.85, GAL_Z + 0.32), (0.62, 2.0, 0.64), "StoneAsh", AG)
    b.box((ax0 + 0.85, ay0 + 2.85, GAL_Z + 0.68), (0.76, 2.14, 0.08), "StonePale", AG)
    col_box(b, "COL_Props", (ax0 + 0.85, ay0 + 2.85, GAL_Z + 0.36), (0.72, 2.06, 0.72))
    orn.candle_cluster(b, (ax0 + 1.9, ay0 + 1.9, GAL_Z), count=6, spread=0.4, seed=11, scale=0.85)
    orn.candle_cluster(b, (ax0 + 0.85, ay0 + 2.2, GAL_Z + 0.72), count=5, spread=0.3, seed=13, scale=0.75)
    lantern_with_col(kit, b, (ax1 - 0.65, ay1 - 0.75, GAL_Z), scale=0.85, height=2.65, tag="MazeAnnex")
    kit.light("Moon", ((ax0 + ax1) * 0.5 - 0.3, (ay0 + ay1) * 0.5, GAL_Z + 3.1), tag="MazeAnnex")

    # ---------------- east annex (long hall looping the east of the maze) ----------------
    EG = "ENV_MazeEastAnnex"
    ex0, ex1 = MZ_XL[5], EANX_XC        # 10.375 .. 18.0
    ey0, ey1 = MZ_YL[0], MZ_YL[4]       # 18.3 .. 32.1
    ex_in = EANX_X_IN                   # 17.775
    ez1 = GAL_Z + EANX_H
    floor_rect(b, ex0 + MZ_T * 0.5, ex1 + 0.35, ey0 - 0.25, ey1 + 0.25, GAL_Z - 0.006, "StoneAsh", EG,
               col_name="COL_MazeEastAnnexFloor", z_col=GAL_Z)
    # outer east wall + south / north returns that continue the maze perimeter
    wall_run(b, 'y', ex1, ey0 - MZ_T * 0.5, ey1 + MZ_T * 0.5, [], GAL_Z, ez1, MZ_T, "StoneAsh", EG,
             "COL_MazeWalls", base_mat="StoneDark", cap_mat="InkBlack", base_h=0.5, cap_h=0.22)
    wall_run(b, 'x', ey0, MZ_OX1, ex1 + MZ_T * 0.5, [], GAL_Z, ez1, MZ_T, "StoneAsh", EG,
             "COL_MazeWalls", base_mat="StoneDark", cap_mat="InkBlack", base_h=0.5, cap_h=0.22)
    wall_run(b, 'x', ey1, MZ_OX1, ex1 + MZ_T * 0.5, [], GAL_Z, ez1, MZ_T, "StoneAsh", EG,
             "COL_MazeWalls", base_mat="StoneDark", cap_mat="InkBlack", base_h=0.5, cap_h=0.22)
    # door frames + arches on the two doorways from the maze's east column
    for dy0, dy1 in EANX_DOOR_Y:
        for yy in (dy0 - 0.3, dy1 + 0.3):
            b.box((ex0 + MZ_T * 0.5 + 0.14, yy, GAL_Z + EANX_H * 0.5), (0.3, 0.6, EANX_H), "StonePale", EG)
            b.box((ex0 + MZ_T * 0.5 + 0.16, yy, ez1 - 0.3), (0.36, 0.76, 0.3), "InkBlack", EG)
        orn.arch_rib(b, (ex0 + MZ_T * 0.5 + 0.1, dy0, GAL_Z + 2.8),
                     (ex0 + MZ_T * 0.5 + 0.1, dy1, GAL_Z + 2.8), 0.8,
                     mat="InkBlack", group="ENV_Arches", thick=0.15, second=True)
    # floor seal + ink ties
    ecx = (MZ_OX1 + ex_in) * 0.5
    ecy = 25.2
    b.annulus((ecx, ecy, GAL_Z - 0.002), 1.25, 1.55, "InkBlack", EG, seg=32)
    b.annulus((ecx, ecy, GAL_Z - 0.002), 1.62, 1.7, "PaleGold", EG, seg=32)
    b.annulus((ecx, ecy, GAL_Z - 0.002), 0.5, 0.62, "InkBlack", EG, seg=24)
    for yy in (21.2, 23.0, 27.4, 29.2):
        b.plane_strip((0, 0, GAL_Z - 0.004), (1, 0, 0), (0, 1, 0), (ecx - 0.55, yy), (ecx + 0.55, yy),
                      0.12, 0.005, "InkBlack", EG, normal=(0, 0, 1))
    # overhead ribs
    for yy in (20.6, 24.2, 27.6, 30.8):
        orn.arch_rib(b, (ex0 + MZ_T * 0.5, yy, ez1), (ex_in, yy, ez1), 1.45,
                     mat="InkBlack", group="ENV_MazeRibs", thick=0.13, second=True, finial=False)
    orn.arch_rib(b, (ecx, ey0 + MZ_T * 0.5, ez1), (ecx, ey1 - MZ_T * 0.5, ez1), 1.35,
                 mat="InkBlack", group="ENV_MazeRibs", thick=0.13, second=True, finial=False)
    # east wall rose, vines, banners
    rose_xy(b, (ex_in - 0.02, ecy, GAL_Z + 2.3), "W", 1.1, spokes=16, scrolls=8, seed=53)
    wall_vine_on_line(b, (ex_in - 0.02, 19.0, GAL_Z + 1.1), (0, 1, 0), (0, 0, 1), (-1, 0, 0),
                      4.2, 2.2, flip=1, waves=1.3, curls=2, curl_r=0.46)
    wall_vine_on_line(b, (ex_in - 0.02, 28.4, GAL_Z + 1.1), (0, 1, 0), (0, 0, 1), (-1, 0, 0),
                      3.4, 2.2, flip=1, waves=1.2, curls=2, curl_r=0.44)
    wall_vine_on_line(b, (11.2, ey0 + MZ_T * 0.5 + 0.02, GAL_Z + 1.1), (1, 0, 0), (0, 0, 1), (0, 1, 0),
                      3.0, 2.1, flip=1, waves=1.2, curls=2, curl_r=0.42)
    wall_vine_on_line(b, (13.4, ey1 - MZ_T * 0.5 - 0.02, GAL_Z + 1.1), (1, 0, 0), (0, 0, 1), (0, -1, 0),
                      3.2, 2.1, flip=1, waves=1.2, curls=2, curl_r=0.42)
    orn.banner(b, (ex_in - 0.04, 21.2, GAL_Z + 3.6), 1.0, 2.0, group="ENV_Props",
               normal=(-1, 0, 0), style=1)
    orn.banner(b, (ex_in - 0.04, 29.1, GAL_Z + 3.6), 1.0, 2.0, group="ENV_Props",
               normal=(-1, 0, 0), style=0)
    # stone benches along the south and north returns, clear of the doorways
    b.box((ecx, 19.0, GAL_Z + 0.28), (3.2, 0.62, 0.56), "StoneAsh", EG)
    b.box((ecx, 19.0, GAL_Z + 0.6), (3.34, 0.74, 0.08), "StonePale", EG)
    col_box(b, "COL_MazeAnnexProps", (ecx, 19.0, GAL_Z + 0.32), (3.26, 0.68, 0.64))
    orn.candle_cluster(b, (ecx - 1.0, 19.0, GAL_Z + 0.65), count=5, spread=0.28, seed=45, scale=0.85)
    orn.candle_cluster(b, (ecx + 1.05, 19.0, GAL_Z + 0.65), count=4, spread=0.26, seed=47, scale=0.8)
    b.box((ecx - 0.6, 31.5, GAL_Z + 0.28), (2.8, 0.56, 0.56), "StoneAsh", EG)
    b.box((ecx - 0.6, 31.5, GAL_Z + 0.6), (2.94, 0.68, 0.08), "StonePale", EG)
    col_box(b, "COL_MazeAnnexProps", (ecx - 0.6, 31.5, GAL_Z + 0.32), (2.86, 0.62, 0.64))
    # props along the east wall
    lantern_with_col(kit, b, (16.9, 20.1, GAL_Z), scale=0.9, height=2.75, tag="MazeEast",
                     col_name="COL_MazeAnnexProps")
    brazier_with_col(kit, b, (16.9, 26.6, GAL_Z), scale=0.88, tag="MazeEast",
                     col_name="COL_MazeAnnexProps")
    lantern_with_col(kit, b, (16.9, 30.7, GAL_Z), scale=0.9, height=2.75, tag="MazeEast",
                     col_name="COL_MazeAnnexProps")
    kit.light("Moon", (ecx, ecy, GAL_Z + 5.6), tag="MazeEast")

    # ---------------- maze props ----------------
    lantern_with_col(kit, b, (-4.15, 23.4, GAL_Z), scale=0.9, height=2.75, tag="Maze")
    brazier_with_col(kit, b, (-8.35, 27.15, GAL_Z), scale=0.88, tag="Maze")
    lantern_with_col(kit, b, (4.15, 27.35, GAL_Z), scale=0.9, height=2.75, tag="Maze")
    brazier_with_col(kit, b, (8.3, 20.3, GAL_Z), scale=0.88, tag="Maze")
    lantern_with_col(kit, b, (-4.15, 30.15, GAL_Z), scale=0.9, height=2.75, tag="Maze")
    # bone-white thorn bundles in a few dead ends
    for idx, (c, r) in enumerate(dead_ends[:6]):
        if (c, r) in ((2, 0), (2, 3)):
            continue
        cx, cy = MZ_XC[c], MZ_YC[r]
        for k in range(3):
            a = 0.7 + k * 2.1 + idx
            base = Vector((cx + math.cos(a) * 0.85, cy + math.sin(a) * 0.85, GAL_Z))
            tip = base + Vector((math.cos(a) * 0.45, math.sin(a) * 0.45, 0.9 + 0.3 * k))
            b.cone_between(base, tip, 0.13, "InkBlack", "ENV_MazeThorns", seg=5)
            b.cone_between(base + Vector((0, 0, 0.35)), base + Vector((math.cos(a + 0.5) * 0.8, math.sin(a + 0.5) * 0.8, 1.25)),
                           0.09, "InkBlack", "ENV_MazeThorns", seg=4)
        col_tube(b, "COL_MazeThorns", (cx, cy, GAL_Z), (cx, cy, GAL_Z + 1.0), 0.45, seg=6)
    # candles in the south-east cell
    orn.candle_cluster(b, (9.3, 26.9, GAL_Z), count=5, spread=0.35, seed=17, scale=0.8)
    kit.light("Moon", (0.0, 25.2, GAL_Z + 6.4), tag="Maze")
    kit.enemy("Maze", "ghoul", (-8.3, 29.8, GAL_Z + 0.05))
