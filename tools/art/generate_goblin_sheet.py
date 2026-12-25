#!/usr/bin/env python3
"""Generate a game-ready pixel-art sprite sheet for a goblin peon.

Grid: 4 columns (down, left, right, up) x 8 rows (actions).
Cell: 64x64, transparent background. Output: 256x512 PNG + preview + json.
No external art dependencies beyond Pillow.
"""
from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
import json

CELL = 64
COLS = ["down", "left", "right", "up"]
ROWS = ["idle", "walk", "carry", "melee", "throw", "gather", "flee", "rest"]

OUT = (30, 33, 25, 255)
SKIN = (112, 156, 85, 255)
SKIN_L = (143, 185, 108, 255)
SKIN_D = (80, 119, 62, 255)
SKIN_SH = (66, 98, 51, 255)
EAR = (156, 101, 89, 255)
CLOTH = (137, 92, 55, 255)
CLOTH_D = (98, 64, 38, 255)
BELT = (70, 46, 27, 255)
EYE = (244, 228, 156, 255)
PUPIL = (24, 22, 18, 255)
TOOTH = (246, 241, 222, 255)
WOOD = (170, 126, 76, 255)
WOOD_D = (116, 82, 48, 255)
STONE = (160, 163, 168, 255)
STONE_L = (214, 216, 220, 255)
BAND = (238, 231, 208, 255)
GOLD = (245, 203, 74, 255)
GOLD_D = (170, 120, 32, 255)
SWEAT = (160, 220, 240, 255)
FANG = TOOTH

def ellipse_outline(d, box, fill, width=2):
    d.ellipse(box, fill=fill, outline=OUT, width=width)

def poly(d, pts, fill, width=2):
    d.polygon(pts, fill=fill)
    d.line(list(pts) + [pts[0]], fill=OUT, width=width, joint="curve")

def limb(d, pts, color, w=4):
    d.line(pts, fill=OUT, width=w + 2, joint="curve")
    d.line(pts, fill=color, width=w, joint="curve")

def hand(d, x, y, r=2, color=SKIN):
    d.ellipse((x - r - 1, y - r - 1, x + r + 1, y + r + 1), fill=OUT)
    d.ellipse((x - r, y - r, x + r, y + r), fill=color)

def foot(d, x, y, facing=0, w=8, h=5, dark=False):
    # facing: 0 front/back, 1 right foot extends right, -1 left
    c = SKIN_D if dark else SKIN
    x0 = x - w // 2 + facing * 1
    box = (x0, y - h // 2, x0 + w, y + h // 2)
    ellipse_outline(d, box, c, 2)
    # toes (tiny dots)
    if facing == 0:
        d.point((x0 + 2, y + h // 2 - 1), fill=OUT)
        d.point((x0 + w - 3, y + h // 2 - 1), fill=OUT)
    else:
        tx = x0 + w - 2 if facing > 0 else x0 + 2
        d.point((tx, y - 1), fill=OUT)
        d.point((tx, y + 1), fill=OUT)

def club(d, hx, hy, tx, ty):
    d.line((hx, hy, tx, ty), fill=OUT, width=7)
    d.line((hx, hy, tx, ty), fill=WOOD, width=3)
    d.ellipse((tx - 5, ty - 5, tx + 5, ty + 5), fill=OUT)
    d.ellipse((tx - 3, ty - 3, tx + 3, ty + 3), fill=WOOD_D)
    d.ellipse((tx - 2, ty - 3, tx + 1, ty - 1), fill=WOOD)
    # small spikes
    d.point((tx + 5, ty - 2), fill=STONE_L)
    d.point((tx - 4, ty + 4), fill=STONE_L)

def stone(d, x, y):
    d.ellipse((x - 4, y - 4, x + 4, y + 4), fill=OUT)
    d.ellipse((x - 3, y - 3, x + 3, y + 3), fill=STONE)
    d.ellipse((x - 2, y - 2, x + 0, y + 0), fill=STONE_L)

def coin(d, x, y):
    d.ellipse((x - 4, y - 2, x + 4, y + 3), fill=OUT)
    d.ellipse((x - 3, y - 1, x + 3, y + 2), fill=GOLD)
    d.point((x - 1, y), fill=GOLD_D)

def tuft(d, cx, cy):
    d.polygon([(cx - 4, cy - 8), (cx - 5, cy - 14), (cx - 1, cy - 10), (cx, cy - 15),
               (cx + 2, cy - 10), (cx + 5, cy - 13), (cx + 4, cy - 8)], fill=(48, 42, 32, 255))

def ear(d, pts, inner):
    poly(d, pts, SKIN, width=2)
    d.line(inner, fill=SKIN_D, width=1)

def eye(d, x, y, w=4, h=5, pupil_dx=0, pupil_dy=1, angry=0, closed=False, wide=False):
    if closed:
        d.line((x, y + h // 2, x + w, y + h // 2), fill=OUT, width=1)
        return
    if wide:
        box = (x - 1, y - 1, x + w + 1, y + h + 1)
    else:
        box = (x, y, x + w, y + h)
    d.ellipse(box, fill=EYE, outline=OUT, width=1)
    px = x + w // 2 - 1 + pupil_dx
    py = y + h // 2 - 1 + pupil_dy
    if wide:
        px -= 1
        d.rectangle((px, py, px + 1, py + 2), fill=PUPIL)
    else:
        d.rectangle((px, py, px + 2, py + 2), fill=PUPIL)
    if angry:
        d.line((x - 1, y - 1, x + w, y + 1), fill=OUT, width=2)

def head_front(d, dy=0, expression="normal", back=False, bandage=False):
    cy = 27 + dy
    # ears behind head
    ear(d, [(24, cy - 1), (12, cy - 8), (15, cy + 2), (24, cy + 6)],
        [(22, cy), (15, cy - 5), (18, cy + 1)])
    ear(d, [(40, cy - 1), (52, cy - 8), (49, cy + 2), (40, cy + 6)],
        [(42, cy), (49, cy - 5), (46, cy + 1)])
    # head
    ellipse_outline(d, (22, cy - 9, 42, cy + 9), SKIN, 2)
    # top highlight / jaw shade
    d.arc((24, cy - 7, 40, cy + 7), 200, 260, fill=SKIN_L, width=2)
    d.arc((24, cy + 1, 40, cy + 9), 20, 160, fill=SKIN_D, width=2)
    if back:
        # back of head shade
        d.arc((25, cy - 4, 39, cy + 9), 20, 160, fill=SKIN_D, width=2)
        tuft(d, 32, cy)
        return
    tuft(d, 32, cy)
    if expression == "flee":
        eye(d, 25, cy - 3, 4, 5, wide=True)
        eye(d, 35, cy - 3, 4, 5, pupil_dx=1, pupil_dy=0, wide=True)
        d.ellipse((29, cy + 4, 35, cy + 9), fill=(60, 26, 24, 255), outline=OUT, width=1)
        d.point((31, cy + 6), fill=TOOTH)
        d.point((33, cy + 6), fill=TOOTH)
        d.ellipse((45, cy - 9, 49, cy - 5), fill=SWEAT)
    elif expression == "rest":
        eye(d, 25, cy - 1, 4, 3, closed=True)
        eye(d, 34, cy - 1, 4, 3, closed=True)
        d.line((29, cy + 5, 35, cy + 5), fill=OUT, width=1)
        d.point((29, cy + 5), fill=OUT)
    elif expression in ("angry", "effort"):
        eye(d, 25, cy - 2, 4, 5, angry=1)
        eye(d, 34, cy - 2, 4, 5, pupil_dx=-1, angry=1)
        d.line((27, cy + 4, 37, cy + 4), fill=OUT, width=2)
        d.polygon([(28, cy + 5), (30, cy + 8), (31, cy + 5)], fill=TOOTH)
        d.polygon([(34, cy + 5), (36, cy + 8), (37, cy + 5)], fill=TOOTH)
    else:
        eye(d, 25, cy - 2, 4, 5)
        eye(d, 34, cy - 2, 4, 5, pupil_dx=-1)
        d.line((25, cy - 4, 29, cy - 3), fill=OUT, width=1)
        d.line((39, cy - 4, 35, cy - 3), fill=OUT, width=1)
        # nose
        d.ellipse((30, cy + 1, 34, cy + 4), fill=SKIN_D)
        d.point((32, cy + 3), fill=SKIN_SH)
        # mouth + fangs
        d.line((27, cy + 5, 37, cy + 5), fill=OUT, width=1)
        d.polygon([(28, cy + 5), (30, cy + 8), (31, cy + 5)], fill=TOOTH)
        d.polygon([(34, cy + 5), (36, cy + 8), (37, cy + 5)], fill=TOOTH)
    if bandage:
        d.rectangle((29, cy - 9, 39, cy - 6), fill=BAND)
        d.line((29, cy - 6, 39, cy - 6), fill=(196, 186, 160, 255), width=1)
        d.line((33, cy - 9, 35, cy - 7), fill=(180, 70, 60, 255), width=1)

def head_side(d, dy=0, expression="normal", back_ear=0):
    # facing right
    cy = 27 + dy
    ear(d, [(27, cy - 2), (11, cy - 9), (16, cy + 2), (27, cy + 6)],
        [(24, cy - 1), (15, cy - 6), (19, cy + 1)])
    # nose protrusion
    npoly = [(39, cy - 1), (49, cy + 2), (46, cy + 5), (39, cy + 5)]
    poly(d, npoly, SKIN, 2)
    d.point((47, cy + 3), fill=SKIN_D)
    # head
    ellipse_outline(d, (23, cy - 9, 43, cy + 9), SKIN, 2)
    d.arc((25, cy - 7, 41, cy + 7), 200, 260, fill=SKIN_L, width=2)
    d.arc((25, cy + 1, 41, cy + 9), 20, 160, fill=SKIN_D, width=2)
    tuft(d, 32, cy)
    if expression == "flee":
        eye(d, 33, cy - 3, 4, 5, wide=True)
        d.ellipse((36, cy + 4, 43, cy + 9), fill=(60, 26, 24, 255), outline=OUT, width=1)
        d.point((39, cy + 6), fill=TOOTH)
        d.ellipse((21, cy - 11, 25, cy - 7), fill=SWEAT)
    elif expression == "rest":
        eye(d, 33, cy - 1, 4, 3, closed=True)
        d.line((37, cy + 5, 43, cy + 4), fill=OUT, width=1)
    elif expression in ("angry", "effort"):
        eye(d, 33, cy - 2, 4, 5, angry=1)
        d.line((36, cy + 5, 43, cy + 4), fill=OUT, width=1)
        d.polygon([(38, cy + 5), (40, cy + 8), (41, cy + 5)], fill=TOOTH)
    else:
        eye(d, 33, cy - 2, 4, 5)
        d.line((32, cy - 4, 37, cy - 3), fill=OUT, width=1)
        d.line((37, cy + 5, 43, cy + 4), fill=OUT, width=1)
        d.polygon([(39, cy + 5), (41, cy + 8), (42, cy + 5)], fill=TOOTH)

def torso_front(d, dy, back=False, crouch=False):
    ellipse_outline(d, (23, 37 + dy, 41, 52 + dy), SKIN, 2)
    # belly highlight
    d.arc((25, 38 + dy, 39, 50 + dy), 205, 255, fill=SKIN_L, width=2)
    if back:
        # ragged vest on back
        poly(d, [(25, 38 + dy), (39, 38 + dy), (41, 46 + dy), (36, 47 + dy),
                 (33, 45 + dy), (29, 47 + dy), (23, 46 + dy)], CLOTH_D, 1)
        d.line((29, 39 + dy, 35, 46 + dy), fill=CLOTH, width=2)
    # ragged skirt / loincloth
    poly(d, [(23, 45 + dy), (41, 45 + dy), (42, 51 + dy), (38, 50 + dy),
             (35, 53 + dy), (31, 50 + dy), (27, 53 + dy), (23, 51 + dy)], CLOTH, 2)
    d.line((23, 45 + dy, 41, 45 + dy), fill=BELT, width=2)
    d.rectangle((30, 46 + dy, 33, 49 + dy), fill=GOLD_D)

def torso_side(d, dy):
    # facing right, slight forward belly
    ellipse_outline(d, (24, 37 + dy, 41, 52 + dy), SKIN, 2)
    d.arc((26, 38 + dy, 39, 50 + dy), 205, 255, fill=SKIN_L, width=2)
    poly(d, [(25, 45 + dy), (42, 45 + dy), (43, 51 + dy), (38, 50 + dy),
             (34, 53 + dy), (29, 51 + dy), (24, 51 + dy)], CLOTH, 2)
    d.line((25, 45 + dy, 42, 45 + dy), fill=BELT, width=2)
    d.rectangle((33, 46 + dy, 36, 49 + dy), fill=GOLD_D)

def legs_frontback(d, dy, action, back=False):
    if action in ("gather", "rest"):
        # crouched / folded feet
        foot(d, 25, 56 + dy, 0, 8, 5)
        foot(d, 39, 56 + dy, 0, 8, 5)
        return
    if action == "walk":
        limb(d, [(28, 49 + dy), (26, 55 + dy)], SKIN, 4)
        limb(d, [(36, 49 + dy), (39, 54 + dy)], SKIN_D, 4)
        foot(d, 25, 57 + dy, 0, 8, 5)
        foot(d, 40, 56 + dy, 0, 8, 5, dark=True)
        return
    if action == "flee":
        limb(d, [(28, 50 + dy), (22, 54 + dy)], SKIN, 4)
        limb(d, [(36, 50 + dy), (43, 53 + dy)], SKIN_D, 4)
        foot(d, 20, 56 + dy, 0, 8, 5)
        foot(d, 45, 55 + dy, 0, 8, 5, dark=True)
        # speed marks behind
        if back:
            d.line((12, 42 + dy, 18, 42 + dy), fill=(230, 230, 220, 160), width=1)
            d.line((10, 47 + dy, 16, 47 + dy), fill=(230, 230, 220, 160), width=1)
        return
    # idle / carry / melee / throw
    limb(d, [(28, 49 + dy), (27, 55 + dy)], SKIN, 4)
    limb(d, [(36, 49 + dy), (37, 55 + dy)], SKIN, 4)
    foot(d, 26, 57 + dy, 0, 8, 5)
    foot(d, 38, 57 + dy, 0, 8, 5)

def legs_side(d, dy, action):
    # facing right
    if action in ("gather", "rest"):
        foot(d, 32, 56 + dy, 1, 9, 5)
        foot(d, 24, 56 + dy, -1, 8, 5, dark=True)
        return
    if action == "walk":
        limb(d, [(32, 49 + dy), (27, 55 + dy)], SKIN_D, 4)
        limb(d, [(34, 49 + dy), (41, 54 + dy)], SKIN, 4)
        foot(d, 25, 57 + dy, -1, 9, 5, dark=True)
        foot(d, 42, 56 + dy, 1, 9, 5)
        return
    if action == "flee":
        limb(d, [(32, 50 + dy), (23, 54 + dy)], SKIN_D, 4)
        limb(d, [(35, 50 + dy), (45, 53 + dy)], SKIN, 4)
        foot(d, 21, 56 + dy, -1, 9, 5, dark=True)
        foot(d, 47, 55 + dy, 1, 9, 5)
        d.line((10, 42 + dy, 18, 42 + dy), fill=(230, 230, 220, 160), width=1)
        d.line((8, 47 + dy, 16, 47 + dy), fill=(230, 230, 220, 160), width=1)
        return
    limb(d, [(32, 49 + dy), (30, 55 + dy)], SKIN_D, 4)
    limb(d, [(34, 49 + dy), (37, 55 + dy)], SKIN, 4)
    foot(d, 28, 57 + dy, -1, 8, 5, dark=True)
    foot(d, 39, 57 + dy, 1, 9, 5)

def draw_front(d, action, back=False):
    dy = -1 if action in ("walk", "flee") else 0
    if action in ("gather", "rest"):
        dy = 6 if action == "gather" else 5
    if action == "rest":
        # sitting: no long legs drawn beyond feet; torso lower
        foot(d, 22, 57, 0, 8, 5)
        foot(d, 42, 57, 0, 8, 5)
    else:
        legs_frontback(d, dy, action, back)
    if action == "carry" and back:
        # pole mostly hidden behind torso; ends and hands visible
        d.line((11, 43 + dy, 53, 43 + dy), fill=OUT, width=7)
        d.line((11, 43 + dy, 53, 43 + dy), fill=WOOD, width=3)
    torso_front(d, dy, back)
    b = dy
    if action == "idle":
        limb(d, [(24, 40 + b), (19, 49 + b)], SKIN, 4)
        limb(d, [(40, 40 + b), (45, 49 + b)], SKIN, 4)
        hand(d, 18, 50 + b, 2)
        hand(d, 46, 50 + b, 2)
    elif action == "walk":
        limb(d, [(24, 40 + b), (18, 46 + b)], SKIN, 4)
        limb(d, [(40, 40 + b), (46, 47 + b)], SKIN, 4)
        hand(d, 17, 47 + b, 2)
        hand(d, 47, 48 + b, 2)
    elif action == "carry":
        if not back:
            d.line((12, 43 + b, 52, 43 + b), fill=OUT, width=7)
            d.line((12, 43 + b, 52, 43 + b), fill=WOOD, width=3)
            d.line((14, 42 + b, 50, 42 + b), fill=WOOD_D, width=1)
        limb(d, [(24, 40 + b), (19, 43 + b)], SKIN, 4)
        limb(d, [(40, 40 + b), (45, 43 + b)], SKIN, 4)
        hand(d, 18, 43 + b, 2)
        hand(d, 46, 43 + b, 2)
    elif action == "melee":
        # left arm braces, right arm raises club
        limb(d, [(24, 40 + b), (18, 47 + b)], SKIN, 4)
        hand(d, 17, 48 + b, 2)
        limb(d, [(40, 40 + b), (45, 33 + b)], SKIN, 4)
        hand(d, 45, 32 + b, 2)
        club(d, 45, 32 + b, 50 + (1 if back else 0), 17 + b)
    elif action == "throw":
        # right arm cocked with stone, left points forward
        limb(d, [(24, 40 + b), (17, 44 + b)], SKIN, 4)
        hand(d, 16, 45 + b, 2)
        limb(d, [(40, 40 + b), (45, 29 + b)], SKIN, 4)
        hand(d, 45, 28 + b, 2)
        stone(d, 47, 24 + b)
    elif action == "gather":
        # bent down, reaching toward a coin on the ground
        limb(d, [(24, 44 + b), (17, 53 + b)], SKIN, 4)
        hand(d, 16, 54 + b, 2)
        limb(d, [(40, 44 + b), (46, 55 + b)], SKIN, 4)
        hand(d, 46, 55 + b, 2)
        coin(d, 48, 58)
    elif action == "flee":
        limb(d, [(24, 40 + b), (16, 30 + b)], SKIN, 4)
        limb(d, [(40, 40 + b), (48, 30 + b)], SKIN, 4)
        hand(d, 15, 28 + b, 2)
        hand(d, 49, 28 + b, 2)
    elif action == "rest":
        # seated, bandaged arm, tiny bandage on head
        limb(d, [(24, 44 + b), (20, 52 + b)], SKIN, 4)
        limb(d, [(40, 44 + b), (44, 52 + b)], SKIN, 4)
        hand(d, 19, 53 + b, 2)
        hand(d, 45, 53 + b, 2)
        d.rectangle((42, 47 + b, 47, 50 + b), fill=BAND)
        d.line((42, 49 + b, 47, 49 + b), fill=(190, 70, 60, 255), width=1)
    expression = {"melee": "angry", "throw": "effort", "carry": "effort",
                  "flee": "flee", "rest": "rest", "gather": "effort",
                  "walk": "normal", "idle": "normal"}[action]
    head_front(d, dy, expression, back=back, bandage=(action == "rest" and not back))
    if action == "flee":
        # open mouth is in head; add arms trembling marks
        d.point((10, 36 + b), fill=SWEAT)
        d.point((54, 36 + b), fill=SWEAT)

def draw_side(d, action):
    # facing right; caller mirrors for left
    dy = -1 if action in ("walk", "flee") else 0
    if action in ("gather", "rest"):
        dy = 6 if action == "gather" else 5
    # far arm behind body for most actions
    b = dy
    if action in ("idle", "walk", "carry", "gather", "rest"):
        limb(d, [(27, 40 + b), (24, 48 + b)], SKIN_D, 4)
        hand(d, 23, 49 + b, 2, SKIN_D)
    if action == "carry":
        # pole sticking back and forward
        d.line((17, 41 + b, 56, 42 + b), fill=OUT, width=7)
        d.line((17, 41 + b, 56, 42 + b), fill=WOOD, width=3)
        d.line((19, 40 + b, 54, 41 + b), fill=WOOD_D, width=1)
    if action == "rest":
        foot(d, 35, 57, 1, 9, 5)
        foot(d, 24, 57, -1, 8, 5, dark=True)
    else:
        legs_side(d, dy, action)
    torso_side(d, b)
    if action == "idle":
        limb(d, [(36, 40 + b), (39, 49 + b)], SKIN, 4)
        hand(d, 40, 50 + b, 2)
    elif action == "walk":
        limb(d, [(36, 40 + b), (41, 46 + b)], SKIN, 4)
        hand(d, 42, 47 + b, 2)
    elif action == "carry":
        limb(d, [(36, 40 + b), (43, 42 + b)], SKIN, 4)
        hand(d, 43, 42 + b, 2)
        # second hand further along pole
        hand(d, 49, 42 + b, 2)
        limb(d, [(30, 40 + b), (36, 42 + b)], SKIN_D, 3)
    elif action == "melee":
        limb(d, [(36, 40 + b), (43, 32 + b)], SKIN, 4)
        hand(d, 44, 31 + b, 2)
        club(d, 44, 31 + b, 52, 16 + b)
        # back arm counterbalance
        limb(d, [(28, 40 + b), (20, 44 + b)], SKIN_D, 3)
        hand(d, 19, 45 + b, 2, SKIN_D)
    elif action == "throw":
        # throwing arm pulled back behind head
        limb(d, [(28, 40 + b), (21, 27 + b)], SKIN_D, 4)
        hand(d, 20, 26 + b, 2, SKIN_D)
        stone(d, 19, 21 + b)
        limb(d, [(36, 41 + b), (46, 39 + b)], SKIN, 4)
        hand(d, 47, 39 + b, 2)
    elif action == "gather":
        limb(d, [(36, 44 + b), (45, 55 + b)], SKIN, 4)
        hand(d, 46, 56 + b, 2)
        coin(d, 49, 58)
        limb(d, [(28, 44 + b), (22, 52 + b)], SKIN_D, 3)
    elif action == "flee":
        limb(d, [(36, 40 + b), (45, 29 + b)], SKIN, 4)
        hand(d, 46, 28 + b, 2)
        limb(d, [(28, 40 + b), (19, 31 + b)], SKIN_D, 4)
        hand(d, 18, 30 + b, 2, SKIN_D)
    elif action == "rest":
        limb(d, [(36, 44 + b), (42, 52 + b)], SKIN, 4)
        hand(d, 43, 53 + b, 2)
        d.rectangle((38, 47 + b, 43, 50 + b), fill=BAND)
        d.line((38, 49 + b, 43, 49 + b), fill=(190, 70, 60, 255), width=1)
    expression = {"melee": "angry", "throw": "effort", "carry": "effort",
                  "flee": "flee", "rest": "rest", "gather": "effort",
                  "walk": "normal", "idle": "normal"}[action]
    head_side(d, b, expression)
    if action == "flee":
        d.point((10, 34 + b), fill=SWEAT)
        d.point((5, 40 + b), fill=SWEAT)

def make_cell(action, facing):
    img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if facing == "down":
        draw_front(d, action, back=False)
    elif facing == "up":
        draw_front(d, action, back=True)
    elif facing == "right":
        draw_side(d, action)
    elif facing == "left":
        # reuse right and mirror
        tmp = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
        td = ImageDraw.Draw(tmp)
        draw_side(td, action)
        img = tmp.transpose(Image.FLIP_LEFT_RIGHT)
    return img

def main():
    root = Path(__file__).resolve().parents[2]
    out_dir = root / "assets" / "sprites" / "goblins" / "goblin_peon"
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet = Image.new("RGBA", (CELL * len(COLS), CELL * len(ROWS)), (0, 0, 0, 0))
    for r, action in enumerate(ROWS):
        for c, facing in enumerate(COLS):
            sheet.paste(make_cell(action, facing), (c * CELL, r * CELL))
    path = out_dir / "goblin_peon_sheet.png"
    sheet.save(path)
    meta = {
        "name": "goblin_peon",
        "category": "goblins",
        "author": "procedural pixel art fallback (AI image providers unavailable: billing/security policy)",
        "cell": [CELL, CELL],
        "columns": COLS,
        "rows": ROWS,
        "grid": [len(COLS), len(ROWS)],
        "pivot": "bottom-center (x=32, y=57)",
        "transparent": True,
        "order": "row-major, column = facing, row = action",
    }
    (out_dir / "goblin_peon_sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")
    # preview with grid and labels on dark background
    scale = 2
    pw = CELL * len(COLS) * scale + 80
    ph = CELL * len(ROWS) * scale + 40
    prev = Image.new("RGBA", (pw, ph), (30, 38, 32, 255))
    big = sheet.resize((CELL * len(COLS) * scale, CELL * len(ROWS) * scale), Image.NEAREST)
    # checker-ish neutral tint rows for readability
    for r in range(len(ROWS)):
        if r % 2 == 0:
            pd = ImageDraw.Draw(prev)
            pd.rectangle((70, 30 + r * CELL * scale, pw - 5, 30 + (r + 1) * CELL * scale), fill=(39, 48, 41, 255))
    prev.alpha_composite(big, (70, 30))
    pd = ImageDraw.Draw(prev)
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 12)
        font_b = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 13)
    except Exception:
        font = ImageFont.load_default()
        font_b = font
    for c, facing in enumerate(COLS):
        cx = 70 + c * CELL * scale + CELL * scale // 2
        pd.text((cx, 10), facing, fill=(230, 235, 210), font=font_b, anchor="ma")
    for r, action in enumerate(ROWS):
        cy = 30 + r * CELL * scale + CELL * scale // 2
        pd.text((35, cy), action, fill=(230, 235, 210), font=font_b, anchor="mm")
    # cell separators
    for c in range(len(COLS) + 1):
        x = 70 + c * CELL * scale
        pd.line((x, 30, x, 30 + len(ROWS) * CELL * scale), fill=(70, 86, 72, 255), width=1)
    for r in range(len(ROWS) + 1):
        y = 30 + r * CELL * scale
        pd.line((70, y, 70 + len(COLS) * CELL * scale, y), fill=(70, 86, 72, 255), width=1)
    prev.convert("RGB").save(out_dir / "goblin_peon_preview.png")
    print("saved", path, sheet.size)
    print("saved preview", out_dir / "goblin_peon_preview.png", prev.size)

if __name__ == "__main__":
    main()
