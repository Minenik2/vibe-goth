"""Hand-placed level additions promoted from the edited ink_stair.blend.

The 2026-12-27 Blender edit added one untextured mesh ("Cube") containing two
separate boxes:

  * a full-height wall closing the Atrium's east gateway, where the east loop
    corridor meets the atrium (Blender x 17.93..18.90, y -11.06..-5.00,
    z -0.44..20.94);
  * a floor platform bridging the Scriptorium's north doorway (x 28.4..33.6)
    to the east loop corridor (Blender x 28.30..33.68, y -28.62..-26.62,
    z -0.28..-0.03).

This module rebuilds both boxes with the level's palette, ENV_* visual groups
and dedicated COL_* trimesh colliders so ink_stair.gd turns each into its own
StaticBody3D.  No markers or lights are added, so the marker/light numbering
stays untouched.
"""
from ink_layout import *


def build_manual_additions(b, kit):
    # ---- East-gateway wall: full-height block across the Atrium east gate ----
    # The wall's own collider matches the visible box exactly.
    wall_c = ((EGW_X0 + EGW_X1) * 0.5, (EGW_Y0 + EGW_Y1) * 0.5, (EGW_Z0 + EGW_Z1) * 0.5)
    wall_s = (EGW_X1 - EGW_X0, EGW_Y1 - EGW_Y0, EGW_Z1 - EGW_Z0)
    b.box(wall_c, wall_s, "StonePale", "ENV_AtriumEastGateWall", col=True,
          col_name="COL_AtriumEastGateWall")

    # ---- Scriptorium north-door threshold platform (doorway -> east loop) ----
    # The visual keeps the hand-placed box exactly; the collider is a solid box
    # whose walking surface sits at z = 0.0 like every other floor collider
    # (the visual top is ~2.7 cm below that, matching the level's -0.014 floors).
    plat_c = ((SCRN_X0 + SCRN_X1) * 0.5, (SCRN_Y0 + SCRN_Y1) * 0.5, (SCRN_Z0 + SCRN_Z1) * 0.5)
    plat_s = (SCRN_X1 - SCRN_X0, SCRN_Y1 - SCRN_Y0, SCRN_Z1 - SCRN_Z0)
    b.box(plat_c, plat_s, "StonePale", "ENV_ScriptoriumNorthPlatform")
    col_box(b, "COL_ScriptoriumNorthPlatform",
            (plat_c[0], plat_c[1], SCRN_Z0 * 0.5),
            (plat_s[0], plat_s[1], -SCRN_Z0))
