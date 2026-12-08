"""Create original, provenance-labelled vector illustrations for uncovered records.

The artwork is drawn from local catalog names/instructions with hand-curated
movement/food scene selectors. No third-party image bytes are used. This script
only reads SQLite and writes SVG/HTML plus an import manifest under tmp/.
"""

from __future__ import annotations

import argparse
import html
import json
import pathlib
import re
import sqlite3
import sys
import urllib.parse


EXERCISE_SCENES = {
    "21s Bicep Curl": "curl",
    "Band Ankle Eversion": "ankle_eversion",
    "Band Ankle Inversion": "ankle_inversion",
    "Batwing Row": "row_hold",
    "Bayesian Cable Curl": "cable_curl",
    "Bayesian Curl": "cable_curl",
    "Behind the Back Wrist Curl": "wrist_curl",
    "Bent Knee Calf Raise": "bent_calf",
    "Block Pull": "block_pull",
    "Cable Chest Supported Row": "chest_row",
    "Cable Hip Abduction": "hip_abduction",
    "Cable Kickback": "glute_kickback",
    "Cable Side Bend": "side_bend",
    "California Press": "lying_extension",
    "Chest Supported Rear Delt Row": "rear_delt_row",
    "Cuban Rotation": "cuban_rotation",
    "Decline Cable Fly": "cable_fly",
    "French Press": "lying_extension",
    "Guillotine Press": "lying_press",
    "Helms Row": "chest_row",
    "High Cable Fly": "cable_fly",
    "Hip Airplane": "hip_airplane",
    "Internal Rotation": "internal_rotation",
    "Jefferson Deadlift": "deadlift",
    "Kroc Row": "row",
    "Lean Away Cable Lateral Raise": "lateral_raise",
    "Low Cable Fly": "cable_fly",
    "Lu Raise": "lu_raise",
    "McGill Curl Up": "curl_up",
    "Neck Curl": "neck_curl",
    "Neck Isometric Extension": "neck_static",
    "Neck Isometric Flexion": "neck_static",
    "Neck Rotation Isometric": "neck_static",
    "Nordic Hip Hinge": "nordic_hinge",
    "Peterson Step Up": "step_up",
    "Rolling Tricep Extension": "rolling_extension",
    "Rubber Band Finger Extension": "finger_extension",
    "Scapular Push Up": "scapular_pushup",
    "Seated Hip Flexion": "seated_hip_flex",
    "Seated Hip Internal Rotation": "hip_internal",
    "Serratus Punch": "serratus_punch",
    "Short Foot Exercise": "foot_arch",
    "Shrugs": "shrug",
    "Single Arm Cable Press": "cable_press",
    "Single Arm Cable Pushdown": "pushdown",
    "Sled Pull": "sled_pull",
    "Spanish Squat": "spanish_squat",
    "Squat": "squat",
    "Standing Cable Hip Flexion": "standing_hip_flex",
    "Standing Tibialis Raise Weighted": "tibialis_raise",
    "Toe Yoga": "toe_yoga",
    "Tricep Dips": "dips",
    "Viking Press": "landmine_press",
    "Waiter Curl": "waiter_curl",
    "Wall Slide": "wall_slide",
    "Woodchoppers": "woodchopper",
    "Yates Row": "row",
    "Z Press": "z_press",
}

ISOMETRIC_EXERCISES = {
    "Neck Isometric Extension",
    "Neck Isometric Flexion",
    "Neck Rotation Isometric",
}


def esc(value: str) -> str:
    return html.escape(value, quote=True)


def svg_shell(title: str, content: str) -> str:
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" role="img" aria-label="{esc(title)}">
<title>{esc(title)}</title>
<defs>
 <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#fbfbff"/><stop offset="1" stop-color="#f1f0fa"/></linearGradient>
 <linearGradient id="navy" x1="0" y1="0" x2="0.8" y2="1"><stop stop-color="#526078"/><stop offset="1" stop-color="#26334a"/></linearGradient>
 <linearGradient id="accent" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#f5b53b"/><stop offset="1" stop-color="#e59500"/></linearGradient>
 <filter id="shadow" x="-30%" y="-30%" width="160%" height="170%"><feDropShadow dx="0" dy="8" stdDeviation="9" flood-color="#26334a" flood-opacity=".12"/></filter>
 <marker id="arrow" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0L10 5L0 10Z" fill="#e59500"/></marker>
 <pattern id="grain" width="26" height="22" patternUnits="userSpaceOnUse"><ellipse cx="8" cy="8" rx="4" ry="2.4" fill="#caa16a"/><ellipse cx="19" cy="16" rx="4" ry="2.3" fill="#e4c898"/></pattern>
</defs>
<rect width="512" height="512" rx="32" fill="url(#bg)"/>
<circle cx="256" cy="252" r="196" fill="#fff" opacity=".46"/>
<path d="M35 457H477" stroke="#e4e4ef" stroke-width="2"/>
{content}
</svg>'''


def line(a: tuple[float, float], b: tuple[float, float], color="#344258", width=19, extra="") -> str:
    return f'<path d="M{a[0]} {a[1]}L{b[0]} {b[1]}" fill="none" stroke="{color}" stroke-width="{width}" stroke-linecap="round" {extra}/>'


def circle(x: float, y: float, r: float, fill: str, extra="") -> str:
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" {extra}/>'


def exercise_pose(scene: str, phase: str, equipment: str, exercise_name: str) -> str:
    """A schematic exercise-specific pose, not a generic stock substitute."""
    end = phase == "end"
    # Default front/three-quarter standing figure.
    head, sh, hip = (292, 74), (292, 148), (292, 270)
    elbows = [(250, 218), (334, 218)]
    wrists = [(244, 286), (342, 286)]
    knees = [(267, 358), (318, 358)]
    ankles = [(265, 444), (322, 444)]
    posture = "standing"
    active = (342, 220, 342, 286)
    detail = ""

    if scene in {"curl", "cable_curl", "waiter_curl"}:
        active = (341, 219, 342, 183 if end else 286)
        if scene == "cable_curl":
            active = (337, 216, 388, 179 if end else 302)
    elif scene == "wrist_curl":
        elbows[1] = (310, 245); wrists[1] = (310, 296 if not end else 272); active = (310, 245, 310, wrists[1][1])
    elif scene in {"ankle_eversion", "ankle_inversion", "bent_calf", "tibialis_raise", "foot_arch", "toe_yoga"}:
        posture = "foot"
        detail = scene
    elif scene == "finger_extension":
        posture = "hand"
        detail = scene
    elif scene in {"row", "row_hold", "chest_row", "rear_delt_row"}:
        posture = "hinge" if scene in {"row", "row_hold"} else "prone"
        if posture == "hinge":
            head, sh, hip = (174, 153), (218, 194), (302, 278)
            elbows = [(270, 252), (274, 253)]
            wrists = [(245 if not end else 305, 306 if not end else 243), (266 if not end else 319, 307 if not end else 244)]
            knees, ankles = [(344, 362), (377, 360)], [(339, 444), (389, 442)]
        else:
            head, sh, hip = (405, 213), (355, 225), (226, 238)
            elbows = [(330, 201), (330, 252)]
            wrists = [(305 if not end else 355, 196 if not end else 185), (305 if not end else 355, 254 if not end else 263)]
            knees, ankles = [(155, 298), (190, 297)], [(113, 322), (138, 324)]
        active = (elbows[1][0], elbows[1][1], wrists[1][0], wrists[1][1])
    elif scene in {"block_pull", "deadlift", "nordic_hinge"}:
        if scene == "nordic_hinge":
            posture = "kneeling"
            head, sh, hip = ((190, 138) if end else (156, 169)), ((226, 182) if end else (205, 201)), (296, 282)
            knees, ankles = [(260, 365), (300, 365)], [(258, 432), (301, 432)]
            elbows = [(236, 245), (268, 250)]; wrists = [(240, 315), (275, 316)]
        else:
            posture = "hinge"
            head, sh, hip = ((288, 88) if end else (175, 155)), ((292, 153) if end else (222, 195)), ((292, 270) if end else (304, 283))
            elbows = [(269, 227), (306, 228)]; wrists = [(270, 319), (305, 319)]
            knees, ankles = [(270, 360), (327, 360)], [(267, 444), (329, 444)]
            active = (285, 320, 285, 316 if end else 325)
    elif scene in {"cable_fly", "cable_press", "pushdown", "lying_extension", "lying_press", "rolling_extension", "serratus_punch"}:
        if scene in {"lying_extension", "lying_press", "rolling_extension", "serratus_punch"}:
            posture = "supine"
            head, sh, hip = (411, 236), (353, 239), (226, 247)
            knees, ankles = [(183, 298), (209, 300)], [(127, 335), (148, 336)]
            if scene == "serratus_punch":
                elbows = [(354, 203), (354, 273)]; wrists = [(358, 163 if end else 193), (356, 251 if end else 276)]
            elif scene == "lying_extension":
                elbows = [(350, 188), (350, 282)]; wrists = [(356, 165 if end else 222), (355, 254 if end else 290)]
            elif scene == "rolling_extension":
                elbows = [(348, 191), (348, 277)]; wrists = [(375 if end else 346, 162 if end else 226), (375 if end else 346, 252 if end else 290)]
            else:
                elbows = [(342, 198), (342, 274)]; wrists = [(343, 166 if end else 209), (344, 239 if end else 286)]
        elif scene == "cable_fly":
            elbows = [(236, 197), (349, 197)] if not end else [(266, 178), (324, 178)]
            wrists = [(190, 235), (400, 235)] if not end else [(267, 208), (326, 208)]
        elif scene == "cable_press":
            elbows = [(331, 211), (260, 220)]; wrists = [(350 if end else 308, 198), (258, 286)]
        else:
            elbows = [(263, 207), (337, 206)]; wrists = [(250, 275), (340, 174 if end else 256)]
        active = (elbows[1][0], elbows[1][1], wrists[1][0], wrists[1][1])
    elif scene in {"hip_abduction", "glute_kickback", "standing_hip_flex", "seated_hip_flex", "hip_internal", "hip_airplane", "step_up"}:
        if scene in {"seated_hip_flex", "hip_internal"}:
            posture = "seated"
            head, sh, hip = (292, 78), (292, 151), (286, 269)
            knees, ankles = ([(344, 253), (382, 262)] if not end else [(306, 217), (383, 262)]), ([(414, 377), (430, 383)])
            elbows = [(253, 212), (332, 212)]; wrists = [(246, 282), (343, 282)]
        elif scene == "hip_airplane":
            posture = "balance"
            head, sh, hip = ((290, 90) if end else (206, 137)), ((292, 152) if end else (227, 192)), (302, 280)
            knees = [(296, 360), (372 if end else 270, 350)]; ankles = [(296, 444), (410 if end else 239, 425)]
            elbows = [(239, 218), (338, 213)]; wrists = [(200 if end else 197, 206), (370 if end else 365, 200)]
        elif scene == "step_up":
            posture = "step"
            knees = [(306, 336), (357 if end else 330, 333)]; ankles = [(307, 438), (405 if end else 330, 432)]
            elbows = [(250, 218), (336, 218)]; wrists = [(246, 286), (343, 286)]
        else:
            knees = [(268, 357), (320, (334 if end else 357))]
            ankles = [(266, 444), (338 if scene == "glute_kickback" and end else 323, (404 if scene == "standing_hip_flex" and end else 444))]
            if scene == "glute_kickback" and end: knees[1] = (363, 344)
            elbows = [(250, 218), (334, 218)]; wrists = [(244, 286), (342, 286)]
        active = (knees[1][0], knees[1][1], ankles[1][0], ankles[1][1])
    elif scene in {"squat", "spanish_squat"}:
        posture = "squat"
        if end:
            head, sh, hip = (291, 125), (292, 183), (290, 295)
            knees, ankles = [(230, 352), (352, 352)], [(215, 444), (363, 444)]
        elbows = [(253, 205), (333, 205)]; wrists = [(247, 217), (341, 217)]
    elif scene in {"side_bend", "woodchopper", "hip_airplane"}:
        if scene == "side_bend":
            if end: head, sh, hip = (357, 88), (337, 157), (287, 272)
            elbows = [(250, 218), (335, 218)]; wrists = [(245, 290), (372, 265)]
        elif scene == "woodchopper":
            elbows = [(235, 199 if not end else 236), (340, 208 if not end else 256)]
            wrists = [(226, 145 if not end else 309), (354, 150 if not end else 320)]
    elif scene == "cuban_rotation":
        elbows = [(246, 159), (342, 159)]; wrists = [(246, 222 if not end else 111), (342, 222 if not end else 111)]
    elif scene == "lateral_raise":
        elbows = [(264, 203), (336 if end else 330, 152 if end else 222)]
        wrists = [(251, 266), (367 if end else 339, 120 if end else 285)]
    elif scene == "lu_raise":
        elbows = [(246, 196), (337, 196)]; wrists = [(233, 241 if not end else 164), (350, 241 if not end else 164)]
    elif scene == "shrug":
        if end: sh = (292, 132)
        elbows = [(250, 214), (334, 214)]; wrists = [(244, 284), (342, 284)]
    elif scene in {"curl_up", "neck_curl"}:
        posture = "supine"
        if scene == "neck_curl":
            head = (410, 206 if end else 237)
        else:
            head = (400, 208 if end else 238); sh = (356, 238 if end else 242)
        sh, hip = (353, 239), (226, 247)
        knees, ankles = [(183, 298), (209, 300)], [(127, 335), (148, 336)]
        elbows = [(341, 263), (361, 262)]; wrists = [(395, 273), (418, 270)]
    elif scene == "neck_static":
        posture = "seated"
        if "Extension" in exercise_name: elbows, wrists = [(269, 211), (323, 207)], [(270, 117), (327, 118)]
        elif "Flexion" in exercise_name: elbows, wrists = [(270, 208), (325, 209)], [(286, 83), (320, 123)]
        else: elbows, wrists = [(252, 208), (337, 206)], [(326, 101), (369, 123)]
    elif scene == "scapular_pushup":
        posture = "plank"
        head, sh, hip = (96, 212), ((174, 220) if not end else (185, 210)), (316, 255)
        elbows, wrists = [(200, 236), (202, 252)], [(251, 275), (256, 281)]
        knees, ankles = [(350, 263), (365, 274)], [(428, 280), (447, 292)]
    elif scene == "dips":
        posture = "dips"
        elbows = [(236, 215 if end else 244), (354, 215 if end else 244)]
        wrists = [(226, 290), (364, 290)]
        knees, ankles = [(270, 355), (320, 354)], [(327, 413), (362, 410)]
    elif scene == "wall_slide":
        elbows = [(363, 188 if not end else 110), (371, 205 if not end else 124)]
        wrists = [(409, 195 if not end else 67), (414, 215 if not end else 78)]
    elif scene == "sled_pull":
        posture = "hinge"
        head, sh, hip = (181, 158), (220, 198), (300, 282)
        elbows = [(250, 228), (257, 246)]; wrists = [(210 if not end else 170, 245), (215 if not end else 175, 263)]
        knees = [(330, 350), (369, 347)]; ankles = [(320, 437), (382, 431)]
    elif scene == "landmine_press":
        elbows = [(247, 202), (331, 196 if not end else 150)]
        wrists = [(240, 245), (348, 173 if not end else 88)]
    elif scene == "z_press":
        posture = "seated_floor"
        head, sh, hip = (286, 83), (292, 151), (286, 264)
        knees, ankles = [(357, 277), (398, 279)], [(435, 333), (471, 340)]
        elbows = [(250, 191), (334, 193)]; wrists = [(247, 235 if not end else 92), (342, 235 if not end else 92)]
    elif scene == "hip_internal":
        posture = "seated"
        knees = [(335, 284), (390, 284)] if not end else [(356, 274), (377, 300)]
        ankles = [(397, 377), (422, 381)]
    elif scene in {"ankle_eversion", "ankle_inversion", "tibialis_raise", "bent_calf", "foot_arch", "toe_yoga"}:
        posture = "foot"
    elif scene == "finger_extension":
        posture = "hand"

    if posture == "foot":
        return draw_foot_scene(scene, phase, equipment)
    if posture == "hand":
        return draw_hand_scene(phase)

    body = []
    body.append(draw_equipment(equipment, scene, phase, active))
    if posture in {"hinge", "prone"}:
        body.append('<path d="M90 389L418 389" stroke="#c7cbd7" stroke-width="5" stroke-dasharray="8 12"/>')
    # Base limbs behind torso.
    shoulder_l = (sh[0] - 13, sh[1] + 9); shoulder_r = (sh[0] + 15, sh[1] + 9)
    hip_l = (hip[0] - 12, hip[1]); hip_r = (hip[0] + 12, hip[1])
    for point_a, elbow, wrist in [(shoulder_l, elbows[0], wrists[0]), (shoulder_r, elbows[1], wrists[1])]:
        body.extend([line(point_a, elbow, "url(#navy)", 20), line(elbow, wrist, "url(#navy)", 17)])
        body.extend([circle(*elbow, 12, "#dfb395"), circle(*wrist, 10, "#dfb395")])
    for point_a, knee, ankle in [(hip_l, knees[0], ankles[0]), (hip_r, knees[1], ankles[1])]:
        body.extend([line(point_a, knee, "url(#navy)", 23), line(knee, ankle, "url(#navy)", 19)])
        body.extend([circle(*knee, 12, "#dfb395"), circle(*ankle, 10, "#dfb395")])
        body.append(line(ankle, (ankle[0] + 22, ankle[1] + 2), "#344258", 12))
    # Torso and head.
    body.append(f'<path d="M{sh[0]-18} {sh[1]} Q{sh[0]} {sh[1]-12} {sh[0]+18} {sh[1]} L{hip[0]+22} {hip[1]} Q{hip[0]} {hip[1]+20} {hip[0]-22} {hip[1]}Z" fill="url(#navy)"/>')
    body.append(line((sh[0], sh[1] + 3), (hip[0], hip[1] - 1), "#f5f6fa", 4, 'opacity=".35"'))
    body.append(line((head[0], head[1] + 27), (sh[0], sh[1] + 3), "#344258", 16))
    body.append(circle(*head, 28, "#dfb395", 'stroke="#fff" stroke-width="4"'))
    # Targeted movement cue, with a soft orange rather than a fake anatomy claim.
    if scene in {"hip_abduction", "glute_kickback", "standing_hip_flex", "seated_hip_flex", "hip_internal", "hip_airplane", "step_up", "deadlift", "block_pull", "nordic_hinge", "squat", "spanish_squat", "bent_calf", "tibialis_raise"}:
        target_a, target_b = hip, knees[1]
    elif scene in {"neck_curl", "neck_static"}:
        target_a, target_b = head, sh
    elif scene in {"side_bend", "woodchopper", "curl_up"}:
        target_a, target_b = sh, hip
    else:
        target_a, target_b = shoulder_r, elbows[1]
    body.append(line(target_a, target_b, "#e59500", 7, 'opacity=".68"'))
    body.append(draw_motion_arrow(scene, phase, active, head, sh, hip, knees, wrists))
    if posture == "prone": body.append(draw_bench())
    if posture == "seated" or posture == "seated_floor": body.append(draw_seat(posture))
    return ''.join(body)


def draw_motion_arrow(scene, phase, active, head, sh, hip, knees, wrists):
    if phase == "start":
        return '<path d="M362 297 Q405 255 364 211" fill="none" stroke="#e59500" stroke-width="7" stroke-dasharray="7 8" marker-end="url(#arrow)" opacity=".86"/>'
    return '<path d="M360 203 Q406 244 364 294" fill="none" stroke="#e59500" stroke-width="4" stroke-dasharray="5 10" opacity=".35"/>'


def draw_bench():
    return '<g filter="url(#shadow)"><path d="M143 295L397 295L411 316L146 316Z" fill="#d9ddea"/><path d="M183 316L171 368M375 316L389 368" stroke="#65738b" stroke-width="9" stroke-linecap="round"/></g>'


def draw_seat(posture):
    if posture == "seated_floor": return '<path d="M212 414H460" stroke="#cbd0dc" stroke-width="8" stroke-linecap="round"/>'
    return '<g><path d="M258 292H353V305H258Z" fill="#d5dbe7"/><path d="M275 305L266 390M341 305L350 390" stroke="#728097" stroke-width="8" stroke-linecap="round"/></g>'


def draw_equipment(equipment, scene, phase, active):
    equipment = (equipment or "").lower()
    parts = []
    if "cable" in equipment or scene in {"cable_curl", "cable_fly", "cable_press", "pushdown", "woodchopper", "side_bend", "hip_abduction", "glute_kickback", "standing_hip_flex"}:
        parts.append('<g><rect x="42" y="104" width="38" height="301" rx="12" fill="#dce1ed" stroke="#8d98ac" stroke-width="5"/><path d="M61 119V384M44 151H77M44 351H77" stroke="#7f8ba0" stroke-width="7"/><circle cx="61" cy="172" r="12" fill="#fff" stroke="#e59500" stroke-width="5"/><path d="M61 172Q150 187 236 218" fill="none" stroke="#66758e" stroke-width="4"/></g>')
    if "barbell" in equipment or "ez" in equipment or scene in {"squat", "deadlift", "block_pull", "lying_press", "lying_extension", "viking_press", "z_press", "guillotine_press"}:
        y = 185 if scene in {"lying_press", "lying_extension", "z_press", "landmine_press"} else 324
        if scene in {"squat", "spanish_squat"}: y = 169
        parts.append(f'<g filter="url(#shadow)"><path d="M140 {y}H428" stroke="#56647b" stroke-width="9" stroke-linecap="round"/><rect x="154" y="{y-31}" width="18" height="62" rx="6" fill="#8d98ac"/><rect x="184" y="{y-23}" width="13" height="46" rx="5" fill="#b6bfce"/><rect x="393" y="{y-23}" width="13" height="46" rx="5" fill="#b6bfce"/><rect x="415" y="{y-31}" width="18" height="62" rx="6" fill="#8d98ac"/></g>')
    if "dumbbell" in equipment or scene in {"curl", "wrist_curl", "cuban_rotation", "lateral_raise", "lu_raise", "shrug", "row", "row_hold", "chest_row", "rear_delt_row", "waiter_curl", "serratus_punch"}:
        parts.append('<g><path d="M383 180H429" stroke="#58657b" stroke-width="10" stroke-linecap="round"/><rect x="376" y="164" width="13" height="32" rx="5" fill="#e59500"/><rect x="425" y="164" width="13" height="32" rx="5" fill="#e59500"/></g>')
    if "band" in equipment or scene in {"ankle_eversion", "ankle_inversion", "finger_extension", "hip_abduction", "seated_hip_flex", "hip_internal", "spanish_squat"}:
        parts.append('<path d="M70 400Q176 368 320 415" fill="none" stroke="#8a63d9" stroke-width="8" stroke-linecap="round" stroke-dasharray="5 5"/>')
    if "machine" in equipment or scene == "bent_calf":
        parts.append('<g><path d="M407 307V390H466V307" fill="none" stroke="#8793a9" stroke-width="9"/><rect x="395" y="291" width="82" height="24" rx="9" fill="#c4ccda"/><path d="M420 390V421M455 390V421" stroke="#8793a9" stroke-width="9"/></g>')
    if "sled" in equipment or scene == "sled_pull":
        parts.append('<g filter="url(#shadow)"><path d="M65 408H193L177 447H78Z" fill="#b8c3d4" stroke="#68768e" stroke-width="5"/><rect x="94" y="375" width="68" height="31" rx="7" fill="#77869f"/><path d="M126 375L242 248" stroke="#526078" stroke-width="5"/></g>')
    if "bench" in equipment or scene in {"chest_row", "rear_delt_row", "lying_press", "lying_extension", "rolling_extension", "serratus_punch"}:
        parts.append(draw_bench())
    if "parallel" in equipment or scene == "dips":
        parts.append('<g><path d="M223 201V416M371 201V416M206 202H242M353 202H388" stroke="#8d98ac" stroke-width="9" stroke-linecap="round"/></g>')
    if scene == "wall_slide": parts.append('<path d="M432 60V447" stroke="#c6cbd7" stroke-width="16"/>')
    if scene == "step_up": parts.append('<path d="M348 380H432V447H348Z" fill="#d5dbe7" stroke="#8d98ac" stroke-width="5"/>')
    if scene == "spanish_squat": parts.append('<path d="M190 197Q230 203 264 225" fill="none" stroke="#8a63d9" stroke-width="8" stroke-dasharray="5 5"/>')
    return ''.join(parts)


def draw_foot_scene(scene, phase, equipment):
    end = phase == "end"
    detail = []
    # A dedicated lower-leg close-up makes the ankle/foot movement the subject.
    toe_y = 300 if scene == "tibialis_raise" and end else 355
    heel_y = 342 if scene == "bent_calf" and end else 355
    detail.append(f'<path d="M227 92Q270 88 293 112L279 287Q273 317 298 333L399 {toe_y}Q429 363 423 391Q416 416 384 412L248 {heel_y+36}Q207 {heel_y+30} 199 348L202 259Z" fill="url(#navy)" filter="url(#shadow)"/>')
    detail.append('<path d="M220 93Q250 62 286 83Q312 101 295 137Q276 162 235 145Q208 131 220 93Z" fill="#dfb395"/>')
    if scene in {"ankle_eversion", "ankle_inversion"}:
        angle = 15 if end else -12
        detail.append(f'<path d="M{304+angle} 352L{416+angle} 378" stroke="#e59500" stroke-width="16" stroke-linecap="round"/><path d="M108 396Q170 347 296 365" fill="none" stroke="#8a63d9" stroke-width="8" stroke-dasharray="7 6"/><path d="M295 357Q337 326 371 347" fill="none" stroke="#e59500" stroke-width="5" marker-end="url(#arrow)"/>')
    elif scene in {"bent_calf", "tibialis_raise"}:
        detail.append('<path d="M252 323Q323 294 398 353" fill="none" stroke="#e59500" stroke-width="7" marker-end="url(#arrow)"/>')
        if scene == "tibialis_raise": detail.append('<rect x="352" y="324" width="46" height="28" rx="8" fill="#8c97aa" transform="rotate(14 375 338)"/>')
        else:
            detail.append('<path d="M292 372Q347 320 414 352" fill="none" stroke="#fff" stroke-width="9" opacity=".7"/>')
            if end: detail.append('<path d="M300 355Q354 324 414 337" fill="none" stroke="#e59500" stroke-width="5" stroke-dasharray="5 7" opacity=".8"/>')
    elif scene == "foot_arch":
        arch_height = 319 if end else 354
        detail.append(f'<path d="M284 380Q321 {arch_height} 366 374" fill="none" stroke="#e59500" stroke-width="10" stroke-linecap="round"/><path d="M281 407Q332 420 384 406" fill="none" stroke="#8d98ac" stroke-width="4" stroke-dasharray="5 8"/>')
    else:
        big_y = 350 if end else 372
        detail.append(f'<path d="M396 359Q429 {big_y} 452 {big_y-10}" fill="none" stroke="#dfb395" stroke-width="17" stroke-linecap="round"/><path d="M388 379Q424 386 449 378M379 393Q410 405 435 400M363 406Q393 420 414 416" fill="none" stroke="#dfb395" stroke-width="11" stroke-linecap="round"/><path d="M418 337Q444 325 460 347" fill="none" stroke="#e59500" stroke-width="5" marker-end="url(#arrow)"/>')
    return ''.join(detail)


def draw_hand_scene(phase):
    end = phase == "end"
    tip = 142 if end else 202
    return f'''<g filter="url(#shadow)"><path d="M130 391Q161 347 183 301L206 218Q214 190 232 197Q252 202 245 230L232 280L270 180Q282 151 301 161Q321 170 307 199L278 283L333 194Q350 169 368 183Q384 198 365 223L318 292L359 251Q380 232 395 252Q410 273 390 292L312 384Q287 414 238 425L156 426Z" fill="#dfb395" stroke="#f8f8fc" stroke-width="8"/></g><path d="M205 215Q253 {tip} 316 174" fill="none" stroke="#8a63d9" stroke-width="9" stroke-dasharray="7 7"/><path d="M287 144Q333 113 363 145" fill="none" stroke="#e59500" stroke-width="6" marker-end="url(#arrow)"/>'''


def movement_svg(exercise, phase, scene, equipment):
    art = exercise_pose(scene, phase, equipment, exercise)
    if scene == "neck_static":
        caption = "Setup position" if phase == "start" else "Isometric hold · no joint range of motion"
        if phase == "end":
            art += '<path d="M252 104H280M360 104H332" fill="none" stroke="#e59500" stroke-width="6" marker-end="url(#arrow)"/><circle cx="306" cy="104" r="24" fill="none" stroke="#e59500" stroke-width="3" stroke-dasharray="4 6" opacity=".72"/>'
    else:
        caption = "Original movement reference"
    # The lower caption discloses the schematic nature without pretending to be a photograph.
    content = f'<g filter="url(#shadow)">{art}</g><text x="256" y="482" text-anchor="middle" font-family="Arial,sans-serif" font-size="14" font-weight="600" fill="#66738a">{esc(caption)}</text>'
    return svg_shell(exercise, content)


def food_kind(name: str, category: str) -> str:
    n = name.lower()
    if "yogurt" in n:
        return "yogurt"
    if any(x in n for x in ("protein", "creatine", "maltodextrin", "dextrose", "milk powder")) and "yogurt" not in n:
        return "supplement"
    if "molasses" in n:
        return "syrup"
    if any(x in n for x in ("latte", "cappuccino", "coffee", "drink", "coconut water")):
        return "drink"
    if any(x in n for x in ("fattah", "koshari", "hawawshi", "shawarma fattah", "moussaka", "om ali", "rice pudding", "pasta with", "pizza")):
        return "dish"
    if any(x in n for x in ("liver", "heart", "shawarma", "kebab", "kofta", "turkey deli", "ground beef", "chicken")):
        return "protein"
    if any(x in n for x in ("taameya", "stuffed cabbage", "stuffed zucchini", "grape leaves", "molokhia", "fava beans", "black-eyed peas", "split peas", "moussaka")):
        return "legume_dish"
    if any(x in n for x in ("rice", "wheat bran", "wheat germ", "oat crackers", "corn flakes", "crackers", "biscuits", "popcorn", "flatbread")):
        return "grain"
    if any(x in n for x in ("tabbouleh", "fattoush", "salad", "green onion", "molokhia")):
        return "greens"
    if "nuts" in n or "hemp seeds" in n:
        return "nuts"
    if "omelette" in n:
        return "egg"
    if "coconut water" in n:
        return "drink"
    if "coconut" in n:
        return "coconut"
    if "oil" in n:
        return "oil"
    if "grapes" in n:
        return "fruit"
    if "mashed potatoes" in n:
        return "potato"
    if "yogurt" in n:
        return "yogurt"
    if "corn" in n:
        return "grain"
    if category.lower() in {"vegetables", "fruits", "salads"}:
        return "greens"
    if category.lower() == "beverages":
        return "drink"
    raise ValueError(f"No reviewed original food illustration scene for {name!r} ({category})")


def food_art(food: dict) -> str:
    name = food["name_en"]
    n = name.lower()
    kind = food_kind(name, food.get("category", ""))
    shapes = []
    # Clean studio plate/bowl, with consistent soft shadow and accent edge.
    shapes.append('<ellipse cx="256" cy="342" rx="176" ry="45" fill="#dfe2eb" opacity=".55"/>')
    shapes.append('<ellipse cx="256" cy="314" rx="176" ry="105" fill="#fff" stroke="#dfe2eb" stroke-width="7" filter="url(#shadow)"/>')
    shapes.append('<ellipse cx="256" cy="306" rx="137" ry="72" fill="#f7f7fb" stroke="#f0eff6" stroke-width="4"/>')
    if kind == "supplement":
        label = "UNBRANDED NUTRITION POWDER"
        lower_name = name.lower()
        bag_color = next((color for word, color in (
            ("whey protein isolate", "#4d7fa8"), ("whey protein concentrate", "#bd7850"),
            ("casein", "#7965a9"), ("plant", "#528b67"), ("egg white", "#c49a42"),
            ("creatine", "#c46f4c"), ("soy", "#98724c"), ("pea protein", "#5c8a56"),
            ("skim milk", "#748ca3"), ("maltodextrin", "#657078"), ("dextrose", "#b5646d"),
        ) if word in lower_name), "#65728a")
        shapes = ['<path d="M130 116Q256 93 382 116L365 354Q256 389 147 354Z" fill="#fff" stroke="#d9dce6" stroke-width="7" filter="url(#shadow)"/>',
                  f'<path d="M130 116Q256 93 382 116L377 175H135Z" fill="{bag_color}"/>',
                  f'<path d="M157 202H355V321H157Z" fill="{bag_color}" opacity=".10"/>',
                  '<path d="M202 278Q207 237 256 232Q305 237 310 278L300 326H212Z" fill="#f4f2fa" stroke="#dedbea" stroke-width="4"/>',
                  '<path d="M198 287Q213 251 249 263L225 306Q206 313 198 287Z" fill="#fff" stroke="#d8dce6" stroke-width="4"/>',
                  '<path d="M302 277Q329 267 340 292L330 309L300 304Z" fill="#e8dfcd" stroke="#c6b69a" stroke-width="4"/>',
                  f'<path d="M194 218H318M194 231H282" stroke="{bag_color}" stroke-width="5" opacity=".55"/>',
                  '<text x="256" y="154" text-anchor="middle" font-family="Arial" font-size="15" font-weight="700" fill="#fff">'+esc(label)+'</text>',
                  '<text x="256" y="367" text-anchor="middle" font-family="Arial" font-size="11" fill="#66738a">NO BRAND OR PRODUCT CLAIM</text>']
        if "creatine" in lower_name: shapes.append('<path d="M220 282L244 253L256 285L278 250L296 291" fill="none" stroke="#e59500" stroke-width="8" stroke-linecap="round"/>')
    elif kind == "drink":
        color = "#4a2a1f" if "coffee" in name.lower() or "molasses" in name.lower() else "#c79158" if "latte" in name.lower() or "cappuccino" in name.lower() else "#6ab9c1" if "coconut" in name.lower() or "sports" in name.lower() else "#8c5c40"
        if "chocolate milk" in name.lower():
            shapes = ['<path d="M184 150L224 113H330L360 151V383L256 410L152 383V184Z" fill="#f6f1e7" stroke="#cbd2df" stroke-width="7" filter="url(#shadow)"/>',
                      '<path d="M184 151L224 114H330L360 151V220H184Z" fill="#71523f"/>',
                      '<path d="M184 218H360V383L256 410L152 383V250Z" fill="#fff"/>',
                      '<path d="M210 282Q256 246 306 283Q328 313 290 335Q250 351 219 327Z" fill="#79583f"/>',
                      '<path d="M210 282Q256 264 304 282" fill="none" stroke="#d7b07a" stroke-width="8"/>',
                      '<rect x="253" y="94" width="49" height="27" rx="5" fill="#6a4b3a"/>']
        else:
            shapes = [f'<path d="M166 141H346L327 388Q256 415 185 388Z" fill="#fff" stroke="#d6dbe5" stroke-width="7" filter="url(#shadow)"/><path d="M178 207H334L321 376Q256 397 192 376Z" fill="{color}"/>',
                      '<path d="M344 194Q412 184 402 263Q394 306 332 296" fill="none" stroke="#d6dbe5" stroke-width="17"/>',
                      '<ellipse cx="256" cy="208" rx="78" ry="18" fill="#f6eee3"/>']
        if "cappuccino" in name.lower(): shapes.append('<path d="M208 207Q231 164 256 207Q282 163 303 207" fill="none" stroke="#fff" stroke-width="9"/>')
        if "latte" in name.lower(): shapes.append('<path d="M229 205Q256 184 284 205" fill="none" stroke="#fff" stroke-width="8"/>')
        if "black coffee" in name.lower(): shapes.append('<ellipse cx="256" cy="208" rx="77" ry="15" fill="#352019"/>')
        if "coconut water" in name.lower(): shapes.append('<path d="M109 334Q123 255 190 257Q218 260 226 295Q211 351 164 368Q123 365 109 334Z" fill="#815c3c" stroke="#5f432e" stroke-width="5"/><ellipse cx="168" cy="311" rx="26" ry="36" fill="#fff6e9"/>')
        if "sports drink" in name.lower(): shapes.append('<path d="M248 130H280V154H248Z" fill="#e59500"/><path d="M257 139V164" stroke="#fff" stroke-width="5"/>')
    elif kind == "syrup":
        shapes = ['<path d="M207 130H305V166L340 200V386Q256 407 172 386V200L207 166Z" fill="#754226" stroke="#512d1b" stroke-width="7" filter="url(#shadow)"/>',
                  '<rect x="211" y="116" width="90" height="35" rx="8" fill="#e2d6bb" stroke="#c4b89b" stroke-width="5"/>',
                  '<path d="M183 276Q256 246 329 276" fill="none" stroke="#c78a47" stroke-width="9"/>',
                  '<path d="M210 311Q256 331 302 311" fill="none" stroke="#a76a38" stroke-width="7"/>']
    elif kind in {"dish", "protein", "legume_dish", "grain", "greens", "nuts", "egg", "coconut", "oil", "fruit", "potato", "yogurt"}:
        if kind == "oil":
            shapes = ['<path d="M218 114H292V155L318 190V388Q256 406 194 388V190L218 155Z" fill="#f2bf50" stroke="#d59a23" stroke-width="7" filter="url(#shadow)"/>',
                      '<path d="M223 108H287V144H223Z" fill="#fff" stroke="#d6dbe5" stroke-width="5"/>',
                      '<path d="M212 267Q256 240 300 267" fill="none" stroke="#fff4c7" stroke-width="8"/>']
        elif kind == "coconut":
            shapes = ['<path d="M143 286Q150 168 255 149Q357 162 369 281Q356 374 255 390Q156 377 143 286Z" fill="#7c5638" stroke="#62432e" stroke-width="7" filter="url(#shadow)"/>',
                      '<ellipse cx="256" cy="277" rx="82" ry="111" fill="#fff6e8"/>',
                      '<path d="M201 230Q256 196 311 230" fill="none" stroke="#fff" stroke-width="9"/>']
        elif kind in {"grain", "nuts", "fruit"}:
            base = "#cba66c" if kind == "grain" else "#9d6842" if kind == "nuts" else "#4e9b64"
            shapes = [f'<path d="M101 316Q138 179 256 184Q374 179 411 316Q384 388 256 397Q128 388 101 316Z" fill="{base}" opacity=".17"/>']
            if kind == "grain":
                if "rice" in n:
                    shapes += ['<path d="M115 309Q128 236 256 219Q384 236 397 309Q374 376 256 383Q138 376 115 309Z" fill="#6f7d8f"/>',
                               '<path d="M125 295Q256 223 387 295Q367 356 256 366Q145 356 125 295Z" fill="#f7f1df"/>']
                    if "brown" in n: rice_color = "#a97f51"
                    elif "basmati" in n: rice_color = "#fbf5e4"
                    elif "jasmine" in n: rice_color = "#f0dfbb"
                    else: rice_color = "#efe4cd"
                    for i in range(32):
                        x=148+(i*41)%216; y=255+(i*29)%83
                        shapes.append(f'<ellipse cx="{x}" cy="{y}" rx="10" ry="4" transform="rotate({(i*31)%60-30} {x} {y})" fill="{rice_color}" stroke="#d4c6aa" stroke-width="1.4"/>')
                    shapes.append('<path d="M183 259Q256 234 329 259" fill="none" stroke="#fff" stroke-width="6" opacity=".7"/>')
                elif "corn flakes" in n:
                    shapes += ['<path d="M110 285Q256 223 402 285L373 368Q256 399 139 368Z" fill="#c4d4df" stroke="#8f9fb0" stroke-width="6"/>',
                               '<ellipse cx="256" cy="286" rx="145" ry="53" fill="#fbf7ec"/>']
                    for i in range(19):
                        x=143+(i*37)%225; y=263+(i*23)%63
                        shapes.append(f'<path d="M{x} {y}q8 -17 21 -7l2 16q-13 12 -23 -9" fill="{("#e3b953" if i%2 else "#f0cf7a")}" stroke="#d09d37" stroke-width="2"/>')
                elif "flatbread" in n:
                    shapes += ['<ellipse cx="256" cy="322" rx="146" ry="42" fill="#c28c4e"/>',
                               '<ellipse cx="256" cy="299" rx="146" ry="42" fill="#e8c47d" stroke="#c69b5a" stroke-width="5"/>',
                               '<ellipse cx="248" cy="279" rx="137" ry="39" fill="#f0d796" stroke="#cda967" stroke-width="5"/>',
                               '<path d="M141 277Q251 241 369 277" fill="none" stroke="#f8ebc8" stroke-width="8"/>']
                elif "popcorn" in n:
                    for i in range(24):
                        x=136+(i*41)%240; y=256+(i*31)%96
                        color = "#fff0c8" if "oil" not in n else ("#e9c86d" if i%2 else "#fff0c8")
                        shapes.append(f'<path d="M{x-13} {y}Q{x-17} {y-14} {x-4} {y-16}Q{x-2} {y-30} {x+10} {y-22}Q{x+22} {y-27} {x+19} {y-9}Q{x+31} {y+3} {x+13} {y+12}Q{x-3} {y+16} {x-13} {y}" fill="{color}" stroke="#dfc27e" stroke-width="2"/>')
                    if "oil" in n:
                        shapes.append('<path d="M178 259Q256 237 334 259" fill="none" stroke="#d7ad45" stroke-width="7" opacity=".8"/>')
                elif "crackers" in n or "biscuits" in n:
                    if "oat" in n:
                        shape = 'M145 261L198 248L226 270L215 319L160 331L137 305Z'
                        second = 'M258 270L314 251L353 275L343 326L288 340L259 313Z'
                        color = "#c9a66d"
                    else:
                        shape = 'M150 261Q170 239 197 253L214 286Q207 317 174 321Q144 310 150 261Z'
                        second = 'M266 257Q295 237 323 252L344 284Q338 315 304 322Q272 309 266 257Z'
                        color = "#d9b67c"
                    shapes += [f'<path d="{shape}" fill="{color}" stroke="#b78b53" stroke-width="6"/>', f'<path d="{second}" fill="{color}" stroke="#b78b53" stroke-width="6"/>']
                    for x,y in [(174,277),(190,296),(296,276),(318,294)]: shapes.append(f'<circle cx="{x}" cy="{y}" r="4" fill="#986f40"/>')
                    if "oat" in n:
                        for x,y in [(162,269),(183,290),(198,310),(290,270),(319,309)]: shapes.append(f'<ellipse cx="{x}" cy="{y}" rx="6" ry="3" fill="#f1dfb2"/>')
                elif "wheat bran" in n or "wheat germ" in n:
                    bowl_color = "#aa7d49" if "bran" in n else "#d3aa65"
                    shapes += ['<path d="M126 301Q256 359 386 301L361 369Q256 414 151 369Z" fill="#c3cad7" stroke="#8e98a9" stroke-width="6"/>',
                               f'<ellipse cx="256" cy="299" rx="130" ry="48" fill="{bowl_color}"/>']
                    for i in range(28):
                        x=152+(i*37)%202; y=276+(i*17)%48
                        shapes.append(f'<ellipse cx="{x}" cy="{y}" rx="7" ry="4" fill="{("#d5b67f" if i%2 else "#8f693c")}"/>')
                    shapes.append('<path d="M365 282Q373 213 355 166M369 231Q402 205 393 184M364 249Q329 226 333 203" fill="none" stroke="#79925b" stroke-width="6" stroke-linecap="round"/>')
                else:
                    for i in range(24):
                        x=140+(i*47)%232; y=245+(i*31)%104
                        shapes.append(f'<ellipse cx="{x}" cy="{y}" rx="12" ry="6" transform="rotate({(i*23)%80-40} {x} {y})" fill="{("#d5b67f" if i%2 else "#b58c53")}"/>')
            elif kind == "nuts":
                if "hemp" in n:
                    for i in range(45):
                        x=140+(i*47)%232; y=248+(i*31)%100
                        shapes.append(f'<ellipse cx="{x}" cy="{y}" rx="4" ry="7" transform="rotate({(i*23)%80-40} {x} {y})" fill="{("#607a59" if i%2 else "#c7ae77")}"/>')
                else:
                    for i in range(11):
                        x=148+(i*61)%215; y=244+(i*43)%110
                        shapes.append(f'<path d="M{x-23} {y}Q{x-18} {y-24} {x+4} {y-22}L{x+22} {y-3}Q{x+8} {y+20} {x-14} {y+17}Z" fill="{("#a8784b" if i%2 else "#c3925c")}" stroke="#70472e" stroke-width="3"/>')
                        shapes.append(f'<path d="M{x-10} {y-14}L{x+5} {y+10}" stroke="#e6c995" stroke-width="2" opacity=".7"/>')
            else:
                for i in range(11):
                    x=185+(i%4)*42; y=251+(i//4)*38
                    shapes.append(f'<circle cx="{x}" cy="{y}" r="19" fill="#4d995e" stroke="#fff" stroke-width="3"/>')
                    shapes.append(f'<path d="M{x-8} {y-16}Q{x+6} {y-34} {x+13} {y-19}" fill="none" stroke="#497d3c" stroke-width="5"/>')
                    shapes.append(f'<circle cx="{x+14}" cy="{y-13}" r="3" fill="#e9d9ac"/>')
        elif kind == "egg":
            shapes = ['<ellipse cx="256" cy="309" rx="139" ry="76" fill="#dfdfeb"/>',
                      '<path d="M140 302Q168 224 256 230Q344 224 373 302Q363 370 256 379Q149 370 140 302Z" fill="#f3d15b" stroke="#e7ae2e" stroke-width="8"/>',
                      '<ellipse cx="272" cy="292" rx="42" ry="32" fill="#fff1a5" opacity=".75"/>']
        elif kind == "yogurt":
            shapes = ['<path d="M167 195H345L320 376Q256 399 192 376Z" fill="#fff" stroke="#cbd2df" stroke-width="7" filter="url(#shadow)"/>',
                      '<ellipse cx="256" cy="197" rx="91" ry="23" fill="#f4f2f7" stroke="#cbd2df" stroke-width="6"/>',
                      '<path d="M195 281Q256 256 317 281" fill="none" stroke="#e59500" stroke-width="8"/>']
        elif kind == "potato":
            shapes = ['<path d="M111 315Q127 217 213 223Q256 192 302 223Q390 219 401 315Q384 390 256 395Q130 389 111 315Z" fill="#e9d3a6" stroke="#c8aa77" stroke-width="6"/>',
                      '<path d="M160 308Q190 277 222 309Q255 267 284 305Q318 268 354 308" fill="none" stroke="#fff2d7" stroke-width="15"/>',
                      '<circle cx="256" cy="337" r="12" fill="#e59500"/>']
        else:
            # plated mixed meals, legumes, greens and proteins each get distinct ingredient marks.
            base = {"dish":"#dfb85f","protein":"#b86047","legume_dish":"#72a95d","greens":"#5d9b6d","grain":"#d6bd91"}.get(kind,"#c9975b")
            shapes.extend([f'<ellipse cx="256" cy="302" rx="128" ry="66" fill="{base}"/>'])
            n=name.lower()
            if "koshari" in n:
                shapes += ['<path d="M150 298Q200 246 244 294T337 293" fill="none" stroke="#f3e2bd" stroke-width="20"/>',
                           '<circle cx="203" cy="281" r="18" fill="#6a4532"/><circle cx="282" cy="312" r="18" fill="#6a4532"/>',
                           '<path d="M181 258Q256 229 330 263" fill="none" stroke="#bd5738" stroke-width="14"/>',
                           '<path d="M182 283Q241 262 319 283" fill="none" stroke="#b28a47" stroke-width="8"/>']
            elif "fattah" in n:
                shapes += ['<path d="M154 315H358" stroke="#f0d4a4" stroke-width="24"/>',
                           '<path d="M170 287Q256 258 340 287" fill="none" stroke="#d8b25e" stroke-width="21"/>',
                           '<path d="M191 270Q256 243 320 270" fill="none" stroke="#bb4a36" stroke-width="13"/>',
                           '<path d="M214 243L242 233L269 243L293 230L319 243" fill="none" stroke="#995b40" stroke-width="18"/>']
                if "shawarma" in n:
                    for i in range(5):
                        x=193+i*28; y=247+(i%2)*12
                        shapes.append(f'<path d="M{x} {y}q12 -15 25 -1l-4 14l-19 4Z" fill="#8e4937"/>')
            elif "hawawshi" in n:
                shapes += ['<path d="M151 304Q166 246 255 237Q348 245 361 304Q340 354 256 360Q173 354 151 304Z" fill="#d8a65f" stroke="#b77c3d" stroke-width="6"/>',
                           '<path d="M186 296Q255 264 326 296" fill="none" stroke="#a95039" stroke-width="9"/>']
            elif "shawarma" in n or "kebab" in n or "kofta" in n or "liver" in n or "heart" in n or "turkey" in n or "ground beef" in n or "chicken" in n:
                if "kebab" in n:
                    shapes.append('<path d="M146 339L354 244M153 357L361 262" stroke="#795638" stroke-width="8" stroke-linecap="round"/>')
                    for x,y in [(188,318),(239,296),(292,275),(339,255)]:
                        shapes.append(f'<path d="M{x-18} {y-16}L{x+15} {y-20}L{x+21} {y+12}L{x-12} {y+18}Z" fill="#a65a3e" stroke="#80412e" stroke-width="4"/>')
                        shapes.append(f'<path d="M{x-13} {y-4}L{x+15} {y-6}" stroke="#d58a58" stroke-width="4"/>')
                elif "kofta" in n:
                    for i in range(3):
                        y=267+i*31
                        shapes.append(f'<path d="M160 {y}Q169 {y-22} 191 {y-16}L338 {y+5}Q357 {y+17} 340 {y+31}L184 {y+23}Q155 {y+17} 160 {y}Z" fill="#9a4d3b" stroke="#733c30" stroke-width="5"/>')
                        shapes.append(f'<path d="M185 {y+7}Q251 {y-1} 324 {y+12}" fill="none" stroke="#d68b5b" stroke-width="5"/>')
                elif "ground beef" in n:
                    shapes.append('<path d="M150 333Q168 253 256 243Q344 252 362 333Q323 377 256 376Q185 371 150 333Z" fill="#a84e43" stroke="#793a32" stroke-width="6"/>')
                    for i in range(24):
                        x=177+(i*31)%158; y=271+(i*23)%70
                        shapes.append(f'<circle cx="{x}" cy="{y}" r="5" fill="{("#f1d2ad" if i%3==0 else "#873c35")}"/>')
                elif "turkey" in n:
                    for i in range(5):
                        x=195+i*24; y=298-i*4
                        shapes.append(f'<ellipse cx="{x}" cy="{y}" rx="41" ry="29" fill="{("#e8a99a" if i%2 else "#f1c3b1")}" stroke="#cf8b7e" stroke-width="4"/>')
                        shapes.append(f'<ellipse cx="{x}" cy="{y}" rx="13" ry="9" fill="#fff1de"/>')
                elif "heart" in n:
                    shapes.append('<path d="M256 361Q137 301 170 256Q193 223 238 254Q256 220 296 231Q358 248 341 293Q326 324 256 361Z" fill="#9b403c" stroke="#71342f" stroke-width="7"/>')
                    shapes.append('<path d="M235 263Q256 291 257 340M283 244Q271 269 286 292" fill="none" stroke="#ce7161" stroke-width="8"/>')
                elif "shawarma" in n:
                    for i in range(10):
                        x=167+(i*37)%176; y=268+(i*25)%73
                        col="#b96d42" if "chicken" in n else "#934d3b"
                        shapes.append(f'<path d="M{x} {y}q16 -20 38 -1q3 9 -5 18l-27 9q-17 -7 -6 -26Z" fill="{col}" stroke="#814332" stroke-width="3"/>')
                        if "alexandrian" in n: shapes.append(f'<path d="M{x+4} {y+7}l23 -6" stroke="#e59500" stroke-width="3"/>')
                else:
                    for i in range(8):
                        x=176+(i*29)%165; y=272+(i*23)%70
                        col="#914637" if "liver" in n else "#b36a48"
                        shapes.append(f'<path d="M{x} {y}q17 -19 35 0q-4 21 -29 19q-13 -2 -6 -19" fill="{col}" stroke="#8d4838" stroke-width="3"/>')
                shapes.append('<path d="M177 247Q203 236 220 254M314 250Q340 236 353 256" fill="none" stroke="#5f9b53" stroke-width="8"/>')
            elif "taameya" in n:
                for x,y in [(202,287),(253,274),(302,300)]:
                    shapes.append(f'<circle cx="{x}" cy="{y}" r="29" fill="#688f41" stroke="#416b35" stroke-width="5"/>')
                    shapes.append(f'<circle cx="{x-8}" cy="{y-7}" r="5" fill="#d8bd7e"/><circle cx="{x+8}" cy="{y+8}" r="5" fill="#d8bd7e"/>')
            elif "molokhia" in n:
                if "cooked" in n:
                    shapes += ['<path d="M126 290Q256 371 386 290L360 361Q256 405 152 361Z" fill="#4d6079" stroke="#38495f" stroke-width="7"/>',
                               '<ellipse cx="256" cy="289" rx="130" ry="48" fill="#287c56"/>',
                               '<path d="M164 282Q256 246 348 282" fill="none" stroke="#62ad68" stroke-width="13"/>']
                    for i in range(13):
                        x=173+(i*37)%165; y=264+(i*17)%51
                        shapes.append(f'<path d="M{x} {y}q10 -18 22 0q-10 19 -22 0" fill="#5ca466"/>')
                else:
                    for i in range(8):
                        x=171+(i%4)*47; y=250+(i//4)*48
                        shapes.append(f'<path d="M{x} {y+18}Q{x-13} {y-10} {x+12} {y-18}Q{x+30} {y-1} {x+15} {y+25}Z" fill="#2c8050" stroke="#1f633e" stroke-width="4"/>')
                        shapes.append(f'<path d="M{x+4} {y+18}L{x+12} {y-10}" stroke="#a0bd72" stroke-width="3"/>')
            elif "moussaka" in n:
                shapes += ['<path d="M142 298Q256 234 370 298V340Q256 377 142 340Z" fill="#6c3e53"/>',
                           '<path d="M145 295Q256 255 367 295" fill="none" stroke="#d29a51" stroke-width="22"/>',
                           '<path d="M153 272Q255 242 359 272" fill="none" stroke="#bd583c" stroke-width="12"/>']
            elif "stuffed" in n or "grape leaves" in n:
                for i in range(6):
                    x=178+(i%3)*54; y=269+(i//3)*42
                    if "zucchini" in n:
                        shapes.append(f'<path d="M{x} {y+4}Q{x+8} {y-13} {x+47} {y-9}L{x+52} {y+13}Q{x+21} {y+23} {x} {y+4}Z" fill="#56874b" stroke="#3d673f" stroke-width="4"/>')
                        shapes.append(f'<ellipse cx="{x+48}" cy="{y+2}" rx="7" ry="11" fill="#f1e7c9" stroke="#b9c58e" stroke-width="3"/>')
                    elif "cabbage" in n:
                        shapes.append(f'<path d="M{x} {y+2}Q{x+5} {y-20} {x+47} {y-12}Q{x+55} {y+8} {x+40} {y+18}Q{x+8} {y+19} {x} {y+2}Z" fill="#bfd797" stroke="#839f67" stroke-width="4"/>')
                        shapes.append(f'<path d="M{x+5} {y+2}Q{x+24} {y-2} {x+45} {y+7}" fill="none" stroke="#f4f0dd" stroke-width="3"/>')
                    else:
                        shapes.append(f'<path d="M{x} {y+3}Q{x+8} {y-17} {x+48} {y-10}Q{x+55} {y+8} {x+40} {y+18}Q{x+8} {y+20} {x} {y+3}Z" fill="#456f43" stroke="#2e5636" stroke-width="4"/>')
                        shapes.append(f'<path d="M{x+6} {y+2}Q{x+26} {y-4} {x+46} {y+6}" fill="none" stroke="#9cba6b" stroke-width="3"/>')
            elif "tabbouleh" in n or "fattoush" in n or "salad" in n:
                for i in range(18):
                    x=156+(i*41)%200; y=265+(i*31)%78
                    shapes.append(f'<path d="M{x} {y}q13 -20 27 0q-12 23 -27 0" fill="{("#448b53" if i%2 else "#75ae5e")}"/>')
                for x,y in [(219,284),(290,316),(326,273)]: shapes.append(f'<circle cx="{x}" cy="{y}" r="8" fill="#d9684f"/>')
                if "fattoush" in n:
                    shapes += ['<path d="M178 321L207 295L227 316L205 340Z" fill="#d6ad66" stroke="#b48643" stroke-width="3"/>',
                               '<path d="M292 272L320 249L343 272L319 292Z" fill="#e0bd78" stroke="#b48643" stroke-width="3"/>',
                               '<circle cx="189" cy="277" r="10" fill="#85bb66"/><circle cx="344" cy="315" r="9" fill="#e9d4a8"/>']
            elif "green onion" in n or "scallion" in n:
                for i in range(7):
                    x=177+i*25
                    shapes.append(f'<path d="M{x} 343Q{x-9} 293 {x+5} 246Q{x+13} 220 {x+21} 192" fill="none" stroke="{("#3d8d4d" if i%2 else "#68a85c")}" stroke-width="14" stroke-linecap="round"/>')
                    shapes.append(f'<path d="M{x+3} 343Q{x+9} 312 {x+15} 287" fill="none" stroke="#f4f0d8" stroke-width="11" stroke-linecap="round"/>')
                shapes.append('<path d="M170 352Q256 372 344 352" fill="none" stroke="#6e8d52" stroke-width="6"/>')
            elif "omelette" in n:
                shapes.append('<ellipse cx="256" cy="300" rx="105" ry="52" fill="#efc94b" stroke="#dca92d" stroke-width="5"/>')
            elif "rice pudding" in n or "om ali" in n:
                if "om ali" in n:
                    shapes += ['<path d="M145 293Q256 257 367 293L346 347Q256 379 166 347Z" fill="#d9d1c6" stroke="#a9a2a0" stroke-width="5"/>',
                               '<path d="M158 287Q256 252 354 287L341 324Q256 353 171 324Z" fill="#f0d9aa"/>',
                               '<path d="M166 281L190 257L210 278L231 252L252 278L278 252L301 279L326 258L345 284" fill="none" stroke="#b9743c" stroke-width="14" stroke-linecap="round" stroke-linejoin="round"/>',
                               '<path d="M187 306Q256 287 326 306" fill="none" stroke="#9e5a3c" stroke-width="7"/>',
                               '<circle cx="217" cy="294" r="6" fill="#c88b49"/><circle cx="286" cy="299" r="6" fill="#c88b49"/>']
                else:
                    shapes += ['<ellipse cx="256" cy="285" rx="106" ry="55" fill="#f5e9d2"/>',
                               '<path d="M188 276Q256 244 326 277" fill="none" stroke="#d9b876" stroke-width="10"/>',
                               '<circle cx="222" cy="292" r="6" fill="#bd8f51"/><circle cx="282" cy="286" r="7" fill="#bd8f51"/><circle cx="304" cy="306" r="5" fill="#b86047"/>',
                               '<circle cx="245" cy="269" r="5" fill="#c88b49"/>']
            elif "pasta" in n:
                shapes += ['<path d="M177 307q32 -65 62 0t62 0t62 0" fill="none" stroke="#efcc7d" stroke-width="15"/>',
                           '<path d="M182 286Q256 248 330 286" fill="none" stroke="#c34f3d" stroke-width="18"/>']
            elif "pizza" in n:
                shapes += ['<path d="M157 341L256 211L355 341Q259 367 157 341Z" fill="#d9a44f" stroke="#b97d36" stroke-width="7"/>',
                           '<path d="M178 331L256 230L333 331Q258 350 178 331Z" fill="#cf5841"/>',
                           '<circle cx="240" cy="292" r="10" fill="#f2d99a"/><circle cx="285" cy="319" r="10" fill="#f2d99a"/>']
            elif "popcorn" in n:
                for i in range(18):
                    x=178+(i*23)%151; y=269+(i*31)%60
                    shapes.append(f'<circle cx="{x}" cy="{y}" r="13" fill="#fff0c8" stroke="#e2c886" stroke-width="3"/>')
            elif "biscuit" in n or "cracker" in n or "flatbread" in n:
                for i in range(4):
                    x=190+(i%2)*70; y=268+(i//2)*42
                    shapes.append(f'<rect x="{x}" y="{y}" width="55" height="33" rx="7" fill="#d4ac69" stroke="#b98b4e" stroke-width="4" transform="rotate({i*4-6} {x} {y})"/>')
            elif "fava" in n or "peas" in n or "beans" in n:
                if "black-eyed" in n:
                    for i in range(17):
                        x=171+(i*31)%170; y=264+(i*23)%72
                        shapes += [f'<ellipse cx="{x}" cy="{y}" rx="12" ry="9" fill="#f0e5c7" stroke="#c1b48e" stroke-width="2"/>',
                                   f'<circle cx="{x+5}" cy="{y-1}" r="3.4" fill="#3d3730"/>']
                elif "split peas" in n:
                    shapes += ['<path d="M131 286Q256 358 381 286L356 359Q256 404 156 359Z" fill="#d8c07c" stroke="#9c8b58" stroke-width="6"/>',
                               '<ellipse cx="256" cy="285" rx="125" ry="45" fill="#d7c36d"/>',
                               '<path d="M168 284Q256 249 344 284" fill="none" stroke="#f0df92" stroke-width="10"/>']
                else:
                    for i in range(18):
                        x=168+(i*29)%178; y=263+(i*25)%73
                        color = "#8a9845" if "fava" in n else "#75a24e"
                        shapes.append(f'<ellipse cx="{x}" cy="{y}" rx="13" ry="9" transform="rotate({(i*17)%34-17} {x} {y})" fill="{color}" stroke="#61783b" stroke-width="2"/>')
                    if "with tomato" in n:
                        for x,y in [(197,278),(265,303),(316,273),(229,324)]:
                            shapes.append(f'<path d="M{x-10} {y-7}Q{x} {y-17} {x+10} {y-7}L{x+8} {y+8}Q{x} {y+15} {x-9} {y+7}Z" fill="#c9493f" stroke="#9f3a32" stroke-width="2"/>')
                        shapes.append('<path d="M164 255Q189 242 211 254M301 326Q326 309 343 320" fill="none" stroke="#6c9650" stroke-width="7"/>')
                    elif "olive oil" in n:
                        shapes += ['<path d="M183 259Q256 232 329 259" fill="none" stroke="#d7b448" stroke-width="8"/>',
                                   '<circle cx="211" cy="294" r="5" fill="#d7b448"/><circle cx="286" cy="279" r="5" fill="#d7b448"/><circle cx="311" cy="313" r="5" fill="#d7b448"/>',
                                   '<path d="M199 252Q211 243 221 249M297 252Q311 241 321 249" fill="none" stroke="#56834a" stroke-width="6"/>']
                    else:
                        shapes.append('<path d="M182 260Q256 236 330 260" fill="none" stroke="#658b48" stroke-width="7"/>')
            elif "cereal" in n or "corn flakes" in n:
                for i in range(13):
                    x=183+(i*33)%145; y=267+(i*19)%66
                    shapes.append(f'<path d="M{x} {y}q8 -15 19 -3l-4 16q-14 6 -15 -13" fill="#d8ac52"/>')
            elif "omelette" in n: pass
            elif "butter" in n: shapes.append('<path d="M192 290L250 249L321 294L259 332Z" fill="#f1d67c"/>')
            elif "hemp" in n or "wheat" in n: 
                for i in range(18):
                    x=182+(i*31)%151; y=272+(i*22)%60
                    shapes.append(f'<ellipse cx="{x}" cy="{y}" rx="6" ry="11" fill="#b88a4e" transform="rotate({i*19} {x} {y})"/>')
            elif "omelette" in n: pass
            else:
                # Distinct item silhouette; category and source name remain visible in the record.
                for i in range(10):
                    x=173+(i*39)%166; y=272+(i*27)%62
                    shapes.append(f'<ellipse cx="{x}" cy="{y}" rx="17" ry="10" fill="{base}" stroke="#fff" stroke-width="2"/>')
        shapes.append('<path d="M97 317Q116 420 256 426Q396 420 415 317" fill="none" stroke="#e59500" stroke-width="6" opacity=".72"/>')
    title = name
    name_ar = food.get("name_ar") or ""
    content = ''.join(shapes)
    # The exact bilingual item name sits on the image, so similar-looking foods
    # cannot be mistaken for each other when cards are browsed.
    content += f'<rect x="48" y="424" width="416" height="42" rx="14" fill="#fff" stroke="#e2e2ec"/><text x="256" y="451" text-anchor="middle" font-family="Arial,sans-serif" font-size="16" font-weight="700" fill="#344258">{esc(name)}</text>'
    return svg_shell(title + " — " + name_ar, content)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--db", required=True, help="SQLite database to read (opened read-only)")
    parser.add_argument("--output-root", default="tmp/training-media-originals")
    args = parser.parse_args()
    db_path = pathlib.Path(args.db).resolve()
    out = pathlib.Path(args.output_root).resolve()
    svg_root = out / "svg"
    svg_root.mkdir(parents=True, exist_ok=True)
    db = sqlite3.connect(f"file:{db_path.as_posix()}?mode=ro", uri=True)
    db.row_factory = sqlite3.Row
    exercises = [dict(r) for r in db.execute("""
      SELECT e.* FROM training_exercises e
      WHERE e.id NOT IN (SELECT exercise_id FROM training_exercise_media)
      ORDER BY e.name_en
    """)]
    foods = [dict(r) for r in db.execute("""
      SELECT f.* FROM training_foods f
      WHERE f.id NOT IN (SELECT food_id FROM training_food_media)
      ORDER BY f.name_en
    """)]
    db.close()
    scenes_missing = sorted({r["name_en"] for r in exercises} - set(EXERCISE_SCENES))
    if scenes_missing:
        raise RuntimeError("Unreviewed exercise scene(s): " + ", ".join(scenes_missing))
    assets = {}
    entries = []
    notes = []
    cells = []
    provenance = {
        "source_name": "Logic Fit original training vector artwork",
        "source_url": None,
        "license_name": "Original project artwork — commercial use authorized for Logic Fit",
        "license_url": None,
        "attribution_text": "Original vector illustration authored for the Logic Fit training catalog from its local catalog record; no third-party artwork or image bytes were used.",
        "credit": "Logic Fit",
    }
    for exercise in exercises:
        name = exercise["name_en"]
        scene = EXERCISE_SCENES[name]
        roles = ["start", "end"]
        links = []
        for role in roles:
            key = f"logic-fit-original|exercises|{exercise['id']}|{role}"
            svg_path = svg_root / f"exercise-{exercise['id']}-{role}.svg"
            phase = role
            svg_path.write_text(movement_svg(name, phase, scene, exercise.get("equipment", "")), encoding="utf-8")
            asset = {
                "path": str(out / "png" / f"exercise-{exercise['id']}-{role}.png"),
                "svg_path": str(svg_path),
                "name_ar": f"{exercise['name_ar']} — {'وضعية البداية' if role == 'start' else 'وضعية النهاية'}",
                "name_en": f"{name} — {role}",
                "provenance": provenance,
            }
            assets[key] = asset
            cells.append({"key": key, "svg_path": str(svg_path), "asset_path": asset["path"]})
            links.append({"asset_key": key, "role": role})
        entries.append({"kind": "exercises", "owner_id": exercise["id"], "links": links})
        if name in ISOMETRIC_EXERCISES:
            reason_code = "original_isometric_setup_and_hold"
            ar = "صورتا إعداد وثبات أصليتان لتمرين متساوي القياس؛ لا توجد حركة مفصلية أو مدى حركة بين الصورتين. الرسم تخطيطي وغير مراجع من مدرب."
            en = "Original setup and hold views for an isometric exercise; there is no joint movement or range of motion between them. The schematic has not been coach reviewed."
        else:
            reason_code = "original_vector_movement_guide"
            ar = "تسلسل توضيحي أصلي مبني على تعليمات التمرين المسجلة؛ رسم تخطيطي غير مصوّر ولم يُراجع طبيًا أو تدريبيًا."
            en = "Original schematic sequence based on the catalog instructions; it is an illustration, not a photograph, and has not been medically or coach reviewed."
        notes.append({"kind": "exercises", "owner_id": exercise["id"], "reason_code": reason_code, "reason_text_ar": ar, "reason_text_en": en, "source_query": f"Logic Fit original vector scene: {name}; equipment={exercise.get('equipment')}; movement={exercise.get('movement_pattern')}"})
    for food in foods:
        key = f"logic-fit-original|foods|{food['id']}|cover"
        svg_path = svg_root / f"food-{food['id']}-cover.svg"
        svg_path.write_text(food_art(food), encoding="utf-8")
        asset_path = out / "png" / f"food-{food['id']}-cover.png"
        assets[key] = {"path": str(asset_path), "svg_path": str(svg_path), "name_ar": food["name_ar"], "name_en": food["name_en"], "provenance": provenance}
        cells.append({"key": key, "svg_path": str(svg_path), "asset_path": str(asset_path)})
        entries.append({"kind": "foods", "owner_id": food["id"], "links": [{"asset_key": key, "role": "cover"}]})
        notes.append({"kind": "foods", "owner_id": food["id"], "reason_code": "original_vector_food_illustration", "reason_text_ar": "رسم غذائي أصلي موحد وليس صورة فوتوغرافية؛ يوضح اسم الصنف ولا يمثل علامة تجارية أو وصفة قياسية دقيقة.", "reason_text_en": "Original consistent food illustration, not a photograph; it identifies the catalog item and does not represent a brand or a standardized recipe.", "source_query": f"Logic Fit original vector food scene: {food['name_en']} ({food.get('category')})"})
    out.mkdir(parents=True, exist_ok=True)
    sheet_manifest = {"cell_size": 512, "columns": 4, "rows": 8, "cells_per_sheet": 32, "cells": cells}
    (out / "rasterize-manifest.json").write_text(json.dumps(sheet_manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    manifest = {"assets": assets, "entries": entries, "gaps": notes, "source_kind": "original_project_artwork"}
    (out / "import-manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps({"uncovered_exercises": len(exercises), "exercise_pairs": len(exercises), "isometric_setup_hold_pairs": sum(x["name_en"] in ISOMETRIC_EXERCISES for x in exercises), "uncovered_foods": len(foods), "unique_artworks": len(assets), "sheets": (len(cells)+31)//32, "manifest": str(out / "import-manifest.json")}, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
