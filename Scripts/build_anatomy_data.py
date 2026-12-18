#!/usr/bin/env python3
"""
Builds c:\\gym_app\\docs\\js\\anatomyData.js from MIT-licensed anatomical vector assets
(HichamELBSI/react-native-body-highlighter, Copyright (c) 2022 ELABBASSI Hicham).
Computes exact SVG bounding boxes for tight cropping, splits deltoids into front/side heads,
and separates upper-back from latissimus dorsi for 1:1 human anatomy mapping.
"""
import json
import os
import re
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_PATH = os.path.join(ROOT, "docs", "js", "anatomyData.js")
BASE_URL = "https://raw.githubusercontent.com/HichamELBSI/react-native-body-highlighter/main"


def fetch(rel_path: str) -> str:
    url = f"{BASE_URL}/{rel_path}"
    req = urllib.request.Request(url, headers={"User-Agent": "AtletAnatomyBuilder/1.0"})
    with urllib.request.urlopen(req, timeout=15) as r:
        return r.read().decode("utf-8")


def parse_body_ts(txt: str) -> dict:
    parts = {}
    blocks = re.split(r"\{\s*slug:\s*", txt)[1:]
    for b in blocks:
        slug_m = re.match(r"""["']([^"']+)["']""", b)
        if not slug_m:
            continue
        slug = slug_m.group(1)
        entry = {"common": [], "left": [], "right": []}
        for key in ("common", "left", "right"):
            m = re.search(rf"{key}:\s*\[(.*?)\]", b, re.S)
            if m:
                entry[key] = re.findall(r"""["']([^"']{8,})["']""", m.group(1))
        parts[slug] = entry
    return parts


def approx_path_bbox(d: str) -> tuple[float, float, float, float]:
    """Computes approximate (min_x, min_y, max_x, max_y) by tracking absolute/relative anchors and control points."""
    tokens = re.findall(r"[MmLlHhVvCcSsQqTtAaZz]|-?(?:\d+\.\d+|\d+|\.\d+)(?:[eE][+-]?\d+)?", d)
    i = 0
    cmd = ""
    cx = cy = 0.0
    sx = sy = 0.0
    xs, ys = [], []

    def num():
        nonlocal i
        v = float(tokens[i])
        i += 1
        return v

    def flag():
        nonlocal i
        tok = tokens[i]
        if tok in ("0", "1"):
            i += 1
            return int(tok)
        # Compact SVG arc flags like "01" or "01-1.2" -> split first char '0'/'1'
        if len(tok) >= 2 and tok[0] in ("0", "1"):
            tokens[i] = tok[1:]
            return int(tok[0])
        i += 1
        return 0

    def is_num(idx):
        return idx < len(tokens) and not tokens[idx].isalpha()

    while i < len(tokens):
        t = tokens[i]
        if t.isalpha():
            cmd = t
            i += 1
            if cmd in ("Z", "z"):
                cx, cy = sx, sy
            continue

        c = cmd
        rel = c.islower()
        u = c.upper()
        if u == "M":
            x, y = num(), num()
            cx = cx + x if rel else x
            cy = cy + y if rel else y
            sx, sy = cx, cy
            xs.append(cx)
            ys.append(cy)
            cmd = "l" if rel else "L"
        elif u == "L":
            x, y = num(), num()
            cx = cx + x if rel else x
            cy = cy + y if rel else y
            xs.append(cx)
            ys.append(cy)
        elif u == "H":
            x = num()
            cx = cx + x if rel else x
            xs.append(cx)
            ys.append(cy)
        elif u == "V":
            y = num()
            cy = cy + y if rel else y
            xs.append(cx)
            ys.append(cy)
        elif u == "C":
            x1, y1, x2, y2, x, y = num(), num(), num(), num(), num(), num()
            pts = [
                (cx + x1, cy + y1) if rel else (x1, y1),
                (cx + x2, cy + y2) if rel else (x2, y2),
                (cx + x, cy + y) if rel else (x, y),
            ]
            for px, py in pts:
                xs.append(px)
                ys.append(py)
            cx, cy = pts[-1]
        elif u in ("S", "Q"):
            x1, y1, x, y = num(), num(), num(), num()
            pts = [
                (cx + x1, cy + y1) if rel else (x1, y1),
                (cx + x, cy + y) if rel else (x, y),
            ]
            for px, py in pts:
                xs.append(px)
                ys.append(py)
            cx, cy = pts[-1]
        elif u == "T":
            x, y = num(), num()
            cx = cx + x if rel else x
            cy = cy + y if rel else y
            xs.append(cx)
            ys.append(cy)
        elif u == "A":
            _rx, _ry, _rot = num(), num(), num()
            _laf, _sf = flag(), flag()
            x, y = num(), num()
            cx = cx + x if rel else x
            cy = cy + y if rel else y
            xs.append(cx)
            ys.append(cy)
        else:
            break

        if not is_num(i):
            continue

    if not xs:
        return (0.0, 0.0, 100.0, 100.0)
    return (min(xs), min(ys), max(xs), max(ys))


def union_bbox(paths: list[str], pad: float = 18.0) -> str:
    min_x, min_y = 1e9, 1e9
    max_x, max_y = -1e9, -1e9
    for d in paths:
        if not d:
            continue
        x0, y0, x1, y1 = approx_path_bbox(d)
        min_x = min(min_x, x0)
        min_y = min(min_y, y0)
        max_x = max(max_x, x1)
        max_y = max(max_y, y1)
    vx = round(min_x - pad, 1)
    vy = round(min_y - pad, 1)
    vw = round((max_x - min_x) + pad * 2, 1)
    vh = round((max_y - min_y) + pad * 2, 1)
    return f"{vx} {vy} {vw} {vh}"


def parse_wrapper_outlines(tsx: str, split_x: float = 724.0) -> tuple[str, str]:
    paths = re.findall(r'd="([^"]{30,})"', tsx)
    front_out = ""
    back_out = ""
    for d in paths:
        x0, _, x1, _ = approx_path_bbox(d)
        cx = (x0 + x1) / 2.0
        if cx < split_x:
            if len(d) > len(front_out):
                front_out = d
        else:
            if len(d) > len(back_out):
                back_out = d
    return front_out, back_out


def flatten(entry: dict | None) -> list[str]:
    if not entry:
        return []
    return [*entry.get("common", []), *entry.get("left", []), *entry.get("right", [])]


def build_delt_split_items(delt_paths: list[str], side_role: str) -> list[dict]:
    """
    Splits each single deltoid cap path cleanly into anterior (medial) or lateral (outer) half
    using exact bbox-derived polygonal clip regions along the shoulder acromioclavicular diagonal.
    In front view: left figure side has center at smaller X (viewer-left, x ~ 180-290),
    right figure side at larger X (viewer-right, x ~ 430-540).
    """
    out = []
    if len(delt_paths) >= 2:
        b0 = approx_path_bbox(delt_paths[0])
        b1 = approx_path_bbox(delt_paths[1])
        # Determine which path is viewer-left (smaller cx) and viewer-right (larger cx)
        cx0 = (b0[0] + b0[2]) / 2.0
        cx1 = (b1[0] + b1[2]) / 2.0
        items = [(delt_paths[0], b0, cx0 < cx1), (delt_paths[1], b1, cx1 < cx0)]
    else:
        return [{"d": d} for d in delt_paths]

    for d, (x0, y0, x1, y1), is_viewer_left in items:
        xm = round((x0 + x1) * 0.5, 1)
        x_in = round(x0 + (x1 - x0) * 0.44, 1) if not is_viewer_left else round(x0 + (x1 - x0) * 0.56, 1)
        y_top = round(y0 - 4, 1)
        y_bot = round(y1 + 4, 1)
        if is_viewer_left:
            # Viewer-left shoulder: medial (anterior/frontDelt) is closer to centerline (+X -> right side of bbox)
            front_poly = f"{round(xm - 4, 1)},{y_top} {round(x1 + 4, 1)},{y_top} {round(x1 + 4, 1)},{y_bot} {round(x_in - 8, 1)},{y_bot}"
            side_poly = f"{round(x0 - 4, 1)},{y_top} {round(xm - 4, 1)},{y_top} {round(x_in - 8, 1)},{y_bot} {round(x0 - 4, 1)},{y_bot}"
        else:
            # Viewer-right shoulder: medial (anterior/frontDelt) is closer to centerline (-X -> left side of bbox)
            front_poly = f"{round(x0 - 4, 1)},{y_top} {round(xm + 4, 1)},{y_top} {round(x_in + 8, 1)},{y_bot} {round(x0 - 4, 1)},{y_bot}"
            side_poly = f"{round(xm + 4, 1)},{y_top} {round(x1 + 4, 1)},{y_top} {round(x1 + 4, 1)},{y_bot} {round(x_in + 8, 1)},{y_bot}"

        poly = front_poly if side_role == "frontDelts" else side_poly
        out.append({"d": d, "clipPoly": poly})
    return out


def split_upper_back_and_lats(ub_entry: dict) -> tuple[list[str], list[str]]:
    """
    Separates upper-back paths into scapular (infraspinatus/teres = upperBack) and
    broad lower-mid latissimus dorsi wings (lats) by each path's Y-span & bottom reach.
    """
    upper_scap = []
    lats = []
    for side_key in ("left", "right"):
        plist = ub_entry.get(side_key, [])
        if not plist:
            continue
        # Longest Y-span / deepest y_max per side is the sweeping latissimus dorsi wing
        scored = []
        for idx, d in enumerate(plist):
            _, y0, _, y1 = approx_path_bbox(d)
            scored.append((y1 - y0, y1, d))
        scored.sort(key=lambda t: (t[0] + 0.5 * t[1]), reverse=True)
        lats.append(scored[0][2])
        for _, _, d in scored[1:]:
            upper_scap.append(d)
    for d in ub_entry.get("common", []):
        upper_scap.append(d)
    return upper_scap, lats


def build_view(parts: dict, outline: str, is_back: bool, is_female: bool) -> dict:
    neutral = []

    def add_neutral(slug: str, role: str):
        for d in flatten(parts.get(slug)):
            neutral.append({"d": d, "role": role})

    add_neutral("head", "skin")
    add_neutral("hair", "hair")
    add_neutral("neck", "stabilizer")
    add_neutral("hands", "skin")
    add_neutral("ankles", "tendon")
    add_neutral("feet", "skin")
    add_neutral("adductors", "stabilizer")
    if not is_back:
        add_neutral("knees", "tendon")
        add_neutral("tibialis", "stabilizer")

    muscles = {}
    if not is_back:
        muscles["chest"] = [{"d": d} for d in flatten(parts.get("chest"))]
        muscles["abs"] = [{"d": d} for d in flatten(parts.get("abs"))]
        muscles["core"] = [{"d": d} for d in flatten(parts.get("obliques"))]
        muscles["biceps"] = [{"d": d} for d in flatten(parts.get("biceps"))]
        muscles["triceps"] = [{"d": d} for d in flatten(parts.get("triceps"))]
        muscles["forearms"] = [{"d": d} for d in flatten(parts.get("forearm"))]
        muscles["quads"] = [{"d": d} for d in flatten(parts.get("quadriceps"))]
        muscles["calves"] = [{"d": d} for d in flatten(parts.get("calves"))]
        muscles["upperBack"] = [{"d": d} for d in flatten(parts.get("trapezius"))]

        # Deltoid split: femaleFront already provides 2 paths per side, maleFront provides 1 per side
        delt = parts.get("deltoids", {})
        if is_female and len(delt.get("left", [])) == 2 and len(delt.get("right", [])) == 2:
            # Determine medial vs lateral per side using X center relative to figure X center
            body_mid_x = 320.0
            fd_paths, sd_paths = [], []
            for sk in ("left", "right"):
                p_list = delt.get(sk, [])
                p_sorted = sorted(
                    p_list,
                    key=lambda d: abs(((approx_path_bbox(d)[0] + approx_path_bbox(d)[2]) / 2.0) - body_mid_x),
                )
                fd_paths.append({"d": p_sorted[0]})
                sd_paths.append({"d": p_sorted[1]})
            muscles["frontDelts"] = fd_paths
            muscles["sideDelts"] = sd_paths
        else:
            d_all = [*delt.get("left", []), *delt.get("right", [])]
            muscles["frontDelts"] = build_delt_split_items(d_all, "frontDelts")
            muscles["sideDelts"] = build_delt_split_items(d_all, "sideDelts")
    else:
        muscles["rearDelts"] = [{"d": d} for d in flatten(parts.get("deltoids"))]
        ub_scap, lats = split_upper_back_and_lats(parts.get("upper-back", {}))
        traps = flatten(parts.get("trapezius"))
        muscles["upperBack"] = [{"d": d} for d in [*traps, *ub_scap]]
        muscles["lats"] = [{"d": d} for d in lats]
        muscles["triceps"] = [{"d": d} for d in flatten(parts.get("triceps"))]
        muscles["forearms"] = [{"d": d} for d in flatten(parts.get("forearm"))]
        muscles["core"] = [{"d": d} for d in flatten(parts.get("lower-back"))]
        muscles["glutes"] = [{"d": d} for d in flatten(parts.get("gluteal"))]
        muscles["hamstrings"] = [{"d": d} for d in flatten(parts.get("hamstring"))]
        muscles["calves"] = [{"d": d} for d in flatten(parts.get("calves"))]

    all_paths = [outline] if outline else []
    all_paths += [x["d"] for x in neutral]
    for lst in muscles.values():
        all_paths += [x["d"] for x in lst]

    vb = union_bbox(all_paths, pad=16.0)
    return {
        "viewBox": vb,
        "outline": outline,
        "neutral": neutral,
        "muscles": muscles,
    }


def main():
    male_f = parse_body_ts(fetch("assets/bodyFront.ts"))
    male_b = parse_body_ts(fetch("assets/bodyBack.ts"))
    fem_f = parse_body_ts(fetch("assets/bodyFemaleFront.ts"))
    fem_b = parse_body_ts(fetch("assets/bodyFemaleBack.ts"))

    m_out_f, m_out_b = parse_wrapper_outlines(fetch("components/SvgMaleWrapper.tsx"), split_x=724.0)
    f_out_f, f_out_b = parse_wrapper_outlines(fetch("components/SvgFemaleWrapper.tsx"), split_x=720.0)

    atlas = {
        "male": {
            "front": build_view(male_f, m_out_f, is_back=False, is_female=False),
            "back": build_view(male_b, m_out_b, is_back=True, is_female=False),
        },
        "female": {
            "front": build_view(fem_f, f_out_f, is_back=False, is_female=True),
            "back": build_view(fem_b, f_out_b, is_back=True, is_female=True),
        },
    }

    for g in ("male", "female"):
        for s in ("front", "back"):
            v = atlas[g][s]
            mc = {k: len(val) for k, val in v["muscles"].items()}
            print(f"{g}.{s}: viewBox={v['viewBox']}, outline_len={len(v['outline'])}, neutral={len(v['neutral'])}, muscles={mc}")
            assert v["outline"], f"Missing outline for {g}.{s}"

    header = """// Anatomical SVG vector paths adapted from react-native-body-highlighter (MIT License).
// Copyright (c) 2022 ELABBASSI Hicham (https://github.com/HichamELBSI/react-native-body-highlighter)
// Used under the terms of the MIT License.
/* eslint-disable */
export const ANATOMY_ATLAS = """
    js = header + json.dumps(atlas, ensure_ascii=False, separators=(",", ":")) + ";\n"
    with open(OUT_PATH, "w", encoding="utf-8") as f:
        f.write(js)
    print(f"Wrote {OUT_PATH} ({os.path.getsize(OUT_PATH) / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
